# TouchBarSupport

A standalone Swift Package that brings a configurable, app-agnostic Touch Bar to macOS apps. This package is used by [Swift Craft Launcher](https://github.com/suhang12332/Swift-Craft-Launcher).

## Features

- Current-player label with the app-provided avatar view
- Selected-instance icon and label
- Play/stop, instance-settings, export-mod-pack, show-in-Finder, and delete-instance buttons
- Observation-driven updates with fingerprinting to avoid redundant rebuilds
- No application state: all data and actions are injected through closures

## Entry Points

- `TouchBarSupportConfiguration`: data sources and actions the app provides
- `View.touchBarSupport(_:)`: attaches the Touch Bar to the hosting window
- `TouchBarController`: owns the Touch Bar and keeps its items in sync

## Requirements

- macOS 14
- Swift 5.9
