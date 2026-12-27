import AppKit
import Observation
import SwiftUI
import XCTest
@testable import TouchBarSupport

@MainActor
@Observable
private final class TestIconState {
    var gameName: String?
    var iconURL: URL?

    init(gameName: String?, iconURL: URL?) {
        self.gameName = gameName
        self.iconURL = iconURL
    }
}

@MainActor
final class GameIconRefreshTests: XCTestCase {
    private var temporaryDirectory: URL!

    override func setUp() async throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("TouchBarSupportTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: temporaryDirectory)
    }

    private func makeConfiguration(state: TestIconState) -> TouchBarSupportConfiguration {
        TouchBarSupportConfiguration(
            currentPlayerName: { "Player" },
            playerAvatarView: { nil },
            currentGameName: { state.gameName },
            gameIconURL: { state.iconURL },
            isRunning: { false },
            isLaunching: { false },
            canExportModPack: { true },
            onPlayStop: {},
            onOpenSettings: {},
            onExportModPack: {},
            onShowInFinder: {},
            onDeleteInstance: {}
        )
    }

    private func writeIcon(
        at url: URL,
        color: NSColor,
        pixelSize: Int
    ) throws {
        guard let context = CGContext(
            data: nil,
            width: pixelSize,
            height: pixelSize,
            bitsPerComponent: 8,
            bytesPerRow: pixelSize * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "Test", code: 1)
        }
        context.setFillColor(color.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: max(1, pixelSize / 4), height: 1))
        guard let cgImage = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
            throw NSError(domain: "Test", code: 2)
        }
        try png.write(to: url, options: .atomic)
    }

    private func selectedImageView(of controller: TouchBarController) -> NSImageView {
        let item = controller.itemOrMake(for: TouchBarController.Identifier.selectedGame)
        guard let item = item as? NSCustomTouchBarItem,
              let stack = item.view as? NSStackView,
              let imageView = stack.arrangedSubviews.first as? NSImageView else {
            fatalError("selectedGame item was not created")
        }
        return imageView
    }

    private func finishLoading(on controller: TouchBarController) async {
        for _ in 0..<50 {
            if let task = controller.gameIconLoadTask {
                await task.value
                if controller.gameIconLoadTask == nil { return }
            } else {
                return
            }
        }
    }

    private func redBlueRatio(of image: NSImage?) -> Double? {
        guard let image,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        guard pixel[3] > 200 else { return nil }
        let red = Double(pixel[0])
        let blue = Double(pixel[2])
        return red - blue
    }

    func testSwitchingGamesSwitchesIconAndSwitchingBackUsesCache() async throws {
        let urlA = temporaryDirectory.appendingPathComponent("a.png")
        let urlB = temporaryDirectory.appendingPathComponent("b.png")
        try writeIcon(at: urlA, color: .red, pixelSize: 16)
        try writeIcon(at: urlB, color: .blue, pixelSize: 24)

        let state = TestIconState(gameName: "GameA", iconURL: urlA)
        let controller = TouchBarController()
        controller.update(with: makeConfiguration(state: state))
        let imageView = selectedImageView(of: controller)

        await finishLoading(on: controller)
        XCTAssertEqual(redBlueRatio(of: imageView.image).map { $0 > 200 }, true)

        state.gameName = "GameB"
        state.iconURL = urlB
        controller.update(with: makeConfiguration(state: state))
        await finishLoading(on: controller)
        XCTAssertEqual(redBlueRatio(of: imageView.image).map { $0 < -200 }, true)

        // Switching back to a cached icon applies immediately without a task.
        state.gameName = "GameA"
        state.iconURL = urlA
        controller.update(with: makeConfiguration(state: state))
        XCTAssertNil(controller.gameIconLoadTask)
        XCTAssertEqual(redBlueRatio(of: imageView.image).map { $0 > 200 }, true)
    }

    func testIconURLChangeWithoutGameNameChangeRefreshesViaObservation() async throws {
        let urlA = temporaryDirectory.appendingPathComponent("obs-a.png")
        let urlB = temporaryDirectory.appendingPathComponent("obs-b.png")
        try writeIcon(at: urlA, color: .red, pixelSize: 16)
        try writeIcon(at: urlB, color: .blue, pixelSize: 24)

        let state = TestIconState(gameName: "SameName", iconURL: urlA)
        let controller = TouchBarController()
        controller.update(with: makeConfiguration(state: state))
        let imageView = selectedImageView(of: controller)
        await finishLoading(on: controller)
        XCTAssertEqual(redBlueRatio(of: imageView.image).map { $0 > 200 }, true)

        // Change only the icon URL observable without calling update(with:).
        state.iconURL = urlB
        for _ in 0..<100 where controller.gameIconLoadTask == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        await finishLoading(on: controller)
        XCTAssertEqual(redBlueRatio(of: imageView.image).map { $0 < -200 }, true)
    }

    func testOverwritingFileAtSameURLReloadsNewContent() async throws {
        let url = temporaryDirectory.appendingPathComponent("same.png")
        try writeIcon(at: url, color: .red, pixelSize: 16)

        let state = TestIconState(gameName: "GameA", iconURL: url)
        let controller = TouchBarController()
        controller.update(with: makeConfiguration(state: state))
        let imageView = selectedImageView(of: controller)
        await finishLoading(on: controller)
        XCTAssertEqual(redBlueRatio(of: imageView.image).map { $0 > 200 }, true)

        try writeIcon(at: url, color: .blue, pixelSize: 24)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: 10)],
            ofItemAtPath: url.path
        )
        controller.update(with: makeConfiguration(state: state))
        await finishLoading(on: controller)
        XCTAssertEqual(redBlueRatio(of: imageView.image).map { $0 < -200 }, true)
    }

    func testSelectingFirstGameAfterNilSelectionLoadsIcon() async throws {
        let urlA = temporaryDirectory.appendingPathComponent("first.png")
        try writeIcon(at: urlA, color: .red, pixelSize: 16)

        let state = TestIconState(gameName: nil, iconURL: nil)
        let controller = TouchBarController()
        controller.update(with: makeConfiguration(state: state))

        // Simulate game selection arriving before the item is created.
        state.gameName = "FirstGame"
        state.iconURL = urlA
        controller.update(with: makeConfiguration(state: state))
        let imageView = selectedImageView(of: controller)
        await finishLoading(on: controller)
        XCTAssertEqual(redBlueRatio(of: imageView.image).map { $0 > 200 }, true)

        // Nil URL falls back to placeholder (symbol, alpha-blended edges).
        state.iconURL = nil
        controller.update(with: makeConfiguration(state: state))
        await finishLoading(on: controller)
        XCTAssertNotNil(imageView.image)
        XCTAssertEqual(imageView.image?.isTemplate, true)
        XCTAssertNil(redBlueRatio(of: imageView.image))
    }
}
