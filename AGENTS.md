# Repository Guidelines

## Project Structure & Module Organization

This is a macOS SwiftUI app with a WidgetKit extension. `Sub2APIMonitor/` contains the main app views and app entry point. `UsageWidget/` contains the widget bundle, timeline provider, refresh intent, and small/medium/large widget views. `Shared/` holds code compiled into both targets, including `Models/`, `Services/`, `Formatting.swift`, and `AppConfig.swift`. `docs/` contains setup and API notes. `project.yml` defines the XcodeGen project, while `Sub2APIMonitor.xcodeproj/` is the generated/opened Xcode project.

## Build, Test, and Development Commands

- `xcodegen generate`: regenerate `Sub2APIMonitor.xcodeproj` from `project.yml` after target or setting changes.
- `xcodebuild -list -project Sub2APIMonitor.xcodeproj`: confirm available targets and schemes.
- `xcodebuild -project Sub2APIMonitor.xcodeproj -scheme Sub2APIMonitor -configuration Debug build`: build the main app and embedded widget.
- `xcodebuild -project Sub2APIMonitor.xcodeproj -scheme UsageWidget -configuration Debug build`: build only the widget extension.

Run locally from Xcode with the `Sub2APIMonitor` scheme; the widget extension is not launched directly.

## Coding Style & Naming Conventions

Use Swift 5.9+ and SwiftUI conventions already present in the repo. Keep 4-space indentation, `UpperCamelCase` for types, and `lowerCamelCase` for properties, methods, and local values. Name SwiftUI views by screen or widget role, for example `SettingsView`, `MediumWidgetView`, and `UsageProvider`. Keep shared app/widget logic in `Shared/`; avoid duplicating API, storage, or formatting code in target-specific folders.

## Testing Guidelines

No test target is currently configured. For behavior changes, at minimum build both schemes and manually verify login, settings persistence, dashboard refresh, and all widget sizes. If adding tests, create a dedicated XCTest target and use names like `APIClientTests` with methods such as `testFetchDashboardStatsParsesResponse()`.

## Commit & Pull Request Guidelines

This checkout has no Git history, so use clear conventional-style commit messages such as `feat: add widget refresh intent` or `fix: handle expired auth token`. Pull requests should include a short description, testing performed, linked issue if applicable, and screenshots for changes to app or widget UI.

## Security & Configuration Tips

Do not commit credentials, tokens, `.env` files, or local Xcode user data. Keep App Group and Keychain identifiers synchronized across `Shared/AppConfig.swift`, both entitlements files, and Xcode Signing & Capabilities. If changing bundle identifiers, update `project.yml` and regenerate the project.
