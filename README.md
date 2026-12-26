<div align="center">

# 🎛️ TouchBarSupport

**A standalone Swift Package that brings a configurable, app-agnostic Touch Bar to macOS apps (macOS 14+).**

[![TouchBarSupport](https://img.shields.io/badge/TouchBarSupport-TBS-orange.svg)](https://github.com/functy23/TouchBarSupport)
[![Swift](https://img.shields.io/badge/Swift-5.9%2B-red.svg?logo=swift&logoColor=white)](https://swift.org/)
[![Top Language](https://img.shields.io/github/languages/top/functy23/TouchBarSupport?style=flat)](https://github.com/functy23/TouchBarSupport)
[![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-lightgrey.svg?logo=apple&logoColor=white)](https://github.com/functy23/TouchBarSupport)

[![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-blue.svg?logo=opensourceinitiative&logoColor=white)](https://opensource.org/licenses/AGPL-3.0)

[![Stars](https://img.shields.io/github/stars/functy23/TouchBarSupport?style=flat&logo=github)](https://github.com/functy23/TouchBarSupport/stargazers)
[![Repo Size](https://img.shields.io/github/repo-size/functy23/TouchBarSupport?style=flat&logo=github)](https://github.com/functy23/TouchBarSupport)
[![Contributors](https://img.shields.io/github/contributors/functy23/TouchBarSupport?color=ee8449&logo=githubsponsors)](https://github.com/functy23/TouchBarSupport/graphs/contributors)

[Issues](https://github.com/functy23/TouchBarSupport/issues)

**English** | [简体中文](doc/README_zh-CN.md)
</div>

---

A standalone Swift Package that brings a configurable, app-agnostic Touch Bar
to macOS apps (macOS 14+). Originally extracted from
[Swift Craft Launcher](https://github.com/suhang12332/Swift-Craft-Launcher).

## Features

- Current-player label (read-only, no player switching)
- Selected-instance icon + label (read-only; the selection is made in the app)
- Play/stop button
- Instance-settings button
- Export-mod-pack button (hidden for instances that cannot export, e.g. vanilla)
- Show-in-Finder button
- Delete-instance button (the app owns the confirmation/deletion flow)

The package owns zero application state: everything is injected through
closures, so the Touch Bar stays in sync with any `Observation`-backed state
your app reads inside them.

## Usage

```swift
import SwiftUI
import TouchBarSupport

var body: some View {
    content
        .touchBarSupport(configuration)
}

let configuration = TouchBarSupportConfiguration(
    currentPlayerName: { playerStore.currentPlayer?.name },
    playerAvatarView: { playerStore.currentPlayer?.avatarView },
    currentGameName: { playerStore.selectedGame?.name },
    gameIconImage: { playerStore.selectedGame?.icon },
    isRunning: { playerStore.isSelectedRunning },
    isLaunching: { playerStore.isSelectedLaunching },
    canExportModPack: { playerStore.selectedGame?.hasModLoader ?? false },
    onPlayStop: { playerStore.togglePlayStop() },
    onOpenSettings: { openSettings() },
    onExportModPack: { exportSelectedModPack() },
    onShowInFinder: { revealSelectedInFinder() },
    onDeleteInstance: { confirmDeleteSelected() }
)
```

## License

See [LICENSE](LICENSE) — AGPL-3.0, matching Swift Craft Launcher.
