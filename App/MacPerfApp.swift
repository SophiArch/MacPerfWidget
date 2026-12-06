import SwiftUI
import WidgetKit
import os

private let log = Logger(subsystem: "com.sophiarch.macperf", category: "refresh")

@main
struct MacPerfApp: App {
    var body: some Scene {
        WindowGroup("Mac Performance") {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}

/// The host app. macOS needs it to install the widget; it also shows the same stats live
/// and nudges the widget to refresh while it's open.
struct ContentView: View {
    @State private var snapshot: StatsSnapshot?
    @State private var refreshStatus: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let snapshot {
                StatsView(snapshot: snapshot, layout: .large)
            } else {
                ProgressView("Reading stats…")
            }
            Rectangle().fill(Dracula.currentLine).frame(height: 1)
            Text("To add the widget: right-click the desktop › Edit Widgets › search “Mac Performance”.")
                .font(.caption).foregroundStyle(Dracula.comment)
            HStack(spacing: 10) {
                Button("Refresh desktop widget now") { refreshWidget() }
                if let refreshStatus {
                    Text(refreshStatus).font(.caption).foregroundStyle(Dracula.comment)
                }
            }
        }
        .padding(20)
        .frame(width: 360)
        // Size the window to the content's natural height, so a smaller saved window size
        // from an older version can't squash the dials.
        .fixedSize(horizontal: false, vertical: true)
        .background(Dracula.background)
        .tint(Dracula.purple)
        .preferredColorScheme(.dark)
        .task {
            while !Task.isCancelled {
                snapshot = await SystemStats.snapshot(cpuSampleInterval: 1.0)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    /// Asks WidgetKit to re-run the widget's timeline, and says what happened.
    private func refreshWidget() {
        WidgetCenter.shared.getCurrentConfigurations { result in
            let count = (try? result.get())?.filter { $0.kind == "MacPerfWidget" }.count ?? 0
            log.notice("Refresh requested; \(count) widget(s) on the desktop")
            WidgetCenter.shared.reloadTimelines(ofKind: "MacPerfWidget")
            let time = Date().formatted(date: .omitted, time: .standard)
            DispatchQueue.main.async {
                refreshStatus = count == 0
                    ? "No Mac Performance widget on the desktop"
                    : "Refresh sent at \(time)"
            }
        }
    }
}
