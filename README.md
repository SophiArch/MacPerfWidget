# Mac Performance widget

A macOS desktop widget that shows how hard your Mac is working:

- **CPU** usage (all cores combined)
- **GPU** usage
- **Memory** used out of total (memory pressure appears only when it's Warning or Critical)
- **Disks**: free and used space for the internal drive and any external or USB drive that's plugged in

Bars are **green** up to 70%, **orange** above 70% up to 85%, and **red** above 85%.

It comes in small, medium and large sizes. The companion app shows the same numbers live, updating every second.

Requires macOS 14 (Sonoma) or later. Works on Apple Silicon and Intel Macs.

## Build it

You need Xcode and an Apple ID. A free account is enough to run it on your own Mac.

1. Clone the repo and open `MacPerf.xcodeproj` in Xcode.
2. Sign in under **Xcode > Settings > Accounts** if you haven't already.
3. For each target (**MacPerf** and **MacPerfWidgetExtension**), open **Signing & Capabilities** and choose your team.
   If you build with your own team, also change the bundle IDs (`com.sophiarch.macperf…`) to something unique to you.
4. Press **Run** (⌘R). The Mac Performance window opens with live stats.

For a permanent install, use **Product > Archive** or copy the built `MacPerf.app` into `~/Applications`, then open it once so macOS registers the widget.

### Regenerating the Xcode project (optional)

`project.yml` is the source of truth for the project settings. After editing it:

```sh
brew install xcodegen
xcodegen generate
```

## Add it to your desktop

1. Right-click an empty spot on the desktop and choose **Edit Widgets**.
2. Search for **Mac Performance**.
3. Pick small, medium or large, and drag it onto the desktop.

macOS decides when widgets refresh, usually every 5 to 15 minutes, so the widget isn't a live meter. For live numbers, open the app. Its **Refresh desktop widget now** button forces the widget to update.

## Project layout

| Path | What it is |
| --- | --- |
| `Shared/SystemStats.swift` | Reads CPU, GPU, memory and disk stats |
| `Shared/StatsViews.swift` | The bars and the small/medium/large layouts |
| `Widget/` | The WidgetKit extension |
| `App/` | The host app, which macOS needs to install the widget and which shows live stats |
| `project.yml` | XcodeGen spec for `MacPerf.xcodeproj` |

## License

MIT. See [LICENSE](LICENSE).
