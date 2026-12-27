//
//  TouchBarController+Actions.swift
//  TouchBarSupport
//
//  © 2025-2026 Swift Craft Launcher Team. All rights reserved.
//

import AppKit
import ImageIO
import SwiftUI

/// An image view that upscales its image with nearest-neighbor interpolation,
/// so small (e.g. 16×16 pixel-art) game icons stay crisp when enlarged.
final class TouchBarGameIconView: NSImageView {
    override func draw(_ dirtyRect: NSRect) {
        let context = NSGraphicsContext.current
        let previousInterpolation = context?.imageInterpolation
        context?.imageInterpolation = .none
        super.draw(dirtyRect)
        if let previousInterpolation {
            context?.imageInterpolation = previousInterpolation
        }
    }
}

/// Identifies a game icon load so unchanged requests are skipped and in-flight
/// tasks from stale requests are ignored when they finish.
struct GameIconRequestKey: Equatable {
    let url: URL?
    let modificationDate: Date?
    let fileSize: Int?
}

extension TouchBarController {
    func symbolImage(_ name: String, accessibilityDescription: String? = nil) -> NSImage {
        NSImage(systemSymbolName: name, accessibilityDescription: accessibilityDescription) ?? NSImage()
    }

    /// Keeps the read-only current-player label in sync with the active player.
    func updatePlayerLabelItem(currentPlayer: String?) {
        guard let item = cachedItems[Identifier.playerLabel.rawValue] as? NSCustomTouchBarItem,
              let container = item.view as? NSStackView,
              let label = container.arrangedSubviews.last as? NSTextField,
              let hosting = container.arrangedSubviews.first as? NSHostingView<AnyView> else { return }

        label.stringValue = currentPlayer ?? ""
        let hasGame = configuration?.currentGameName() != nil
        label.lineBreakMode = hasGame ? .byTruncatingTail : .byClipping
        playerLabelWidthConstraint?.isActive = hasGame
        if let avatarView = configuration?.playerAvatarView() {
            hosting.rootView = avatarView
        }
    }

    /// Keeps the read-only selected-instance label and its icon in sync with the selection.
    func updateSelectedGameItem(currentGameName: String?) {
        guard let item = cachedItems[Identifier.selectedGame.rawValue] as? NSCustomTouchBarItem,
              let container = item.view as? NSStackView,
              let imageView = container.arrangedSubviews.first as? NSImageView,
              let label = container.arrangedSubviews.last as? NSTextField else { return }

        label.stringValue = currentGameName ?? ""
        label.toolTip = currentGameName
        refreshGameIcon(into: imageView)
    }

    func updatePlayStopItem(hasCurrentPlayer: Bool) {
        let isRunning = configuration?.isRunning() ?? false
        let isLaunching = configuration?.isLaunching() ?? false

        guard let button = itemOrMake(for: Identifier.playStop) as? NSButtonTouchBarItem else { return }
        button.image = symbolImage(isRunning ? "stop.fill" : "play.fill", accessibilityDescription: isRunning ? "Stop" : "Play")
        button.isEnabled = hasCurrentPlayer && !isLaunching
    }

    func makeMainItem(for identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        switch identifier {
        case Identifier.playerLabel:
            let hosting = NSHostingView(rootView: configuration?.playerAvatarView() ?? AnyView(EmptyView()))
            hosting.sizingOptions = [.intrinsicContentSize]
            hosting.setContentHuggingPriority(.defaultHigh, for: .horizontal)

            let label = NSTextField(labelWithString: configuration?.currentPlayerName() ?? "")
            label.font = NSFont.systemFont(ofSize: 15, weight: .medium)
            label.alignment = .center
            label.lineBreakMode = .byTruncatingTail
            label.setContentHuggingPriority(.defaultLow, for: .horizontal)
            label.translatesAutoresizingMaskIntoConstraints = false
            let widthConstraint = label.widthAnchor.constraint(lessThanOrEqualToConstant: 90)
            widthConstraint.isActive = true
            playerLabelWidthConstraint = widthConstraint

            let stack = NSStackView(views: [hosting, label])
            stack.orientation = .horizontal
            stack.spacing = 4
            stack.alignment = .centerY

            let item = NSCustomTouchBarItem(identifier: identifier)
            item.view = stack
            return item
        case Identifier.playStop:
            let button = NSButtonTouchBarItem(identifier: identifier, title: "", target: self, action: #selector(toggleSelectedGame))
            button.image = symbolImage("play.fill", accessibilityDescription: "Play")
            return button
        case Identifier.selectedGame:
            let imageView = TouchBarGameIconView()
            refreshGameIcon(into: imageView, forceReload: true)
            imageView.imageScaling = .scaleProportionallyUpOrDown
            imageView.setContentHuggingPriority(.defaultHigh, for: .horizontal)
            imageView.wantsLayer = true
            imageView.layer?.cornerRadius = 6
            imageView.layer?.masksToBounds = true
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.widthAnchor.constraint(equalToConstant: 28).isActive = true
            imageView.heightAnchor.constraint(equalToConstant: 28).isActive = true

            let label = NSTextField(labelWithString: configuration?.currentGameName() ?? "")
            label.font = NSFont.systemFont(ofSize: 15, weight: .medium)
            label.alignment = .center
            label.lineBreakMode = .byTruncatingTail
            label.setContentHuggingPriority(.defaultLow, for: .horizontal)
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            label.translatesAutoresizingMaskIntoConstraints = false
            label.widthAnchor.constraint(lessThanOrEqualToConstant: 100).isActive = true

            let stack = NSStackView(views: [imageView, label])
            stack.orientation = .horizontal
            stack.spacing = 4
            stack.alignment = .centerY

            let item = NSCustomTouchBarItem(identifier: identifier)
            item.view = stack
            return item
        case Identifier.openSettings:
            let button = NSButtonTouchBarItem(identifier: identifier, title: "", target: self, action: #selector(openInstanceSettingsFromTouchBar))
            button.image = symbolImage("gearshape", accessibilityDescription: "Settings")
            return button
        case Identifier.exportModPack:
            let button = NSButtonTouchBarItem(identifier: identifier, title: "", target: self, action: #selector(exportModPackFromTouchBar))
            button.image = symbolImage("square.and.arrow.up", accessibilityDescription: "Export Mod Pack")
            return button
        case Identifier.showInFinder:
            let button = NSButtonTouchBarItem(identifier: identifier, title: "", target: self, action: #selector(showInFinderFromTouchBar))
            button.image = symbolImage("folder", accessibilityDescription: "Show in Finder")
            return button
        case Identifier.deleteInstance:
            let button = NSButtonTouchBarItem(identifier: identifier, title: "", target: self, action: #selector(deleteInstanceFromTouchBar))
            button.image = symbolImage("trash", accessibilityDescription: "Delete Instance")
            button.bezelColor = NSColor.systemRed
            return button
        default:
            return nil
        }
    }

    /// Refreshes the selected instance's icon from the app-provided file URL.
    func refreshSelectedGameIcon() {
        guard let imageView = selectedGameImageView() else { return }
        refreshGameIcon(into: imageView)
    }

    /// Forces an icon reload even when the URL and file metadata are unchanged.
    func reloadSelectedGameIcon() {
        guard let imageView = selectedGameImageView() else { return }
        refreshGameIcon(into: imageView, forceReload: true)
    }

    private func selectedGameImageView() -> NSImageView? {
        guard let item = cachedItems[Identifier.selectedGame.rawValue] as? NSCustomTouchBarItem,
              let container = item.view as? NSStackView,
              let imageView = container.arrangedSubviews.first as? NSImageView else { return nil }
        return imageView
    }

    private func gameIconPlaceholder() -> NSImage {
        symbolImage("gamecontroller.fill", accessibilityDescription: configuration?.currentGameName())
    }

    private func makeGameIconRequestKey(for url: URL?) -> GameIconRequestKey {
        guard let url else {
            return GameIconRequestKey(url: nil, modificationDate: nil, fileSize: nil)
        }
        var isDirectory: ObjCBool = false
        guard url.isFileURL,
              FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              !isDirectory.boolValue,
              let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return GameIconRequestKey(url: url, modificationDate: nil, fileSize: nil)
        }
        return GameIconRequestKey(
            url: url,
            modificationDate: attributes[.modificationDate] as? Date,
            fileSize: (attributes[.size] as? NSNumber)?.intValue
        )
    }

    private func cacheKey(for key: GameIconRequestKey) -> NSString? {
        guard let url = key.url else { return nil }
        if url.isFileURL, key.modificationDate == nil { return nil }
        let timestamp = key.modificationDate?.timeIntervalSince1970 ?? 0
        return "\(url.absoluteString)|\(timestamp)|\(key.fileSize ?? -1)" as NSString
    }

    private func refreshGameIcon(into imageView: NSImageView) {
        refreshGameIcon(into: imageView, forceReload: false)
    }

    private func refreshGameIcon(into imageView: NSImageView, forceReload: Bool) {
        let key = makeGameIconRequestKey(for: configuration?.gameIconURL())
        guard forceReload || key != requestedGameIconKey else { return }

        requestedGameIconKey = key
        gameIconLoadTask?.cancel()
        gameIconLoadTask = nil

        let url = key.url
        let cacheKey = cacheKey(for: key)
        if let cacheKey, let cached = gameIconCache.object(forKey: cacheKey) {
            imageView.image = cached
            return
        }

        imageView.image = gameIconPlaceholder()

        // Skip disk work when there is no loadable file (e.g. nil or directory URL).
        guard let url, key.modificationDate != nil || !url.isFileURL else { return }

        gameIconLoadTask = Task { [weak self, weak imageView] in
            let cgImage = await Self.loadGameIcon(at: url)
            guard !Task.isCancelled, let self, self.requestedGameIconKey == key else { return }
            let image = cgImage.map { NSImage(cgImage: $0, size: .zero) }
            if let image, let cacheKey {
                self.gameIconCache.setObject(image, forKey: cacheKey)
            }
            imageView?.image = image ?? self.gameIconPlaceholder()
            self.gameIconLoadTask = nil
        }
    }

    nonisolated private static func loadGameIcon(at url: URL) async -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 112
        ]
        // Decode and downsample off the main thread; small icons (e.g. 16×16)
        // are returned at their original size so nearest-neighbor stays crisp.
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            ?? CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    @objc func toggleSelectedGame() {
        guard let configuration,
              configuration.currentGameName() != nil,
              configuration.currentPlayerName() != nil else {
            return
        }
        configuration.onPlayStop()
    }

    /// Opens the settings via the app-provided action.
    @objc func openInstanceSettingsFromTouchBar() {
        configuration?.onOpenSettings()
    }

    /// Requests a mod-pack export for the selected instance.
    @objc func exportModPackFromTouchBar() {
        configuration?.onExportModPack()
    }

    /// Reveals the selected instance's directory in Finder.
    @objc func showInFinderFromTouchBar() {
        configuration?.onShowInFinder()
    }

    /// Requests deletion of the selected instance via the app-provided action.
    @objc func deleteInstanceFromTouchBar() {
        configuration?.onDeleteInstance()
    }
}
