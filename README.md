# Mac Performance widget

A macOS desktop widget (small / medium / large) showing CPU, GPU, memory and disk usage,
including any USB drives that are plugged in. Requires macOS 14 or later.

## Layout
- `Shared/SystemStats.swift` – reads the numbers (CPU, GPU, memory, disks)
- `Shared/StatsViews.swift` – the bars and layouts used by both app and widget
- `Widget/` – the WidgetKit extension
- `App/` – the host app (needed to install the widget; also shows live stats)
- `project.yml` – XcodeGen spec that generates `MacPerf.xcodeproj`

## Build
    brew install xcodegen
    xcodegen generate
    open MacPerf.xcodeproj
In Xcode pick your Apple ID team under Signing & Capabilities for both targets, then Run.

## Add to desktop
Right-click the desktop › Edit Widgets › search "Mac Performance".
macOS refreshes widgets roughly every 5–15 minutes. Open the app for live numbers.
