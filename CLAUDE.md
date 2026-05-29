# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Sub2API Monitor — a native macOS SwiftUI app with WidgetKit extension for monitoring AI token usage from a [sub2api](https://github.com/Wei-Shaw/sub2api) backend. Written in Swift 5.9+, targets macOS 14 (Sonoma)+.

## Build Commands

The project uses **XcodeGen** — the `.xcodeproj` is not in git and must be generated:

```bash
# Generate Xcode project from project.yml
xcodegen generate

# Build main app (includes embedded widget)
xcodebuild -project Sub2APIMonitor.xcodeproj -scheme Sub2APIMonitor -configuration Debug build

# Build widget extension only
xcodebuild -project Sub2APIMonitor.xcodeproj -scheme UsageWidget -configuration Debug build
```

Run from Xcode using the `Sub2APIMonitor` scheme (⌘R). The widget extension cannot be launched directly.

No test target exists — verify changes by building both schemes and manually testing login, dashboard refresh, and all three widget sizes.

## Architecture

**Two-target design**: `Sub2APIMonitor` (main app) and `UsageWidget` (widget extension). Both compile the `Shared/` directory.

```
Main App ←→ sub2api HTTP API
         ↓
   SharedStore (App Groups UserDefaults)
         ↓
   Widget Extension (reads cached data)
```

**Shared layer** (`Shared/`):
- `AppConfig` — global constants (App Group ID, keychain service, preference keys, refresh intervals)
- `Services/APIClient` — HTTP client with unified error handling
- `Services/AuthService` — login, token refresh, dashboard data fetching
- `Services/KeychainHelper` — secure credential storage
- `Services/SharedStore` — App Groups UserDefaults bridge for data sharing
- `Models/` — `APIResponse`, `DashboardStats`, `LoginResponse`

**Main app** (`Sub2APIMonitor/`):
- `Sub2APIMonitorApp.swift` — `@main` entry point, `UserSession` (`@StateObject`) as global state injected via `.environmentObject()`
- `RootView` — routes between LoginView and HomeView based on `isLoggedIn`
- `HomeView` — dashboard with auto-refresh (30s interval while foregrounded)
- `SettingsView` — server URL and account configuration

**Widget** (`UsageWidget/`):
- `UsageWidgetBundle` — widget bundle entry
- `UsageProvider` — WidgetKit timeline provider (15-min suggested interval, system-controlled)
- `SmallWidgetView`, `MediumWidgetView`, `LargeWidgetView` — three widget sizes
- `RefreshIntent` — AppIntent for manual widget refresh button (macOS 14+)

## Key Conventions

- 4-space indentation, `UpperCamelCase` types, `lowerCamelCase` properties/methods
- Shared code goes in `Shared/` — never duplicate API, storage, or formatting logic in target-specific folders
- All `Shared/` files must have Target Membership for both `Sub2APIMonitor` and `UsageWidget`
- Changing bundle IDs requires updating `AppConfig.swift`, both `.entitlements` files, and `project.yml` in sync

## API Integration

The app calls four sub2api endpoints (see `docs/API.md`):
- `POST /api/v1/auth/login` — email/password login
- `POST /api/v1/auth/refresh` — token renewal
- `GET /api/v1/usage/dashboard/stats` — primary data source for all widget sizes
- `GET /api/v1/usage/dashboard/trend?granularity=day` — 7-day trend for large widget

Auth flow: access token stored in Keychain → auto-refreshes when within 5 min of expiry → falls back to password re-login on failure. On 401, `AuthService` attempts refresh then retry.
