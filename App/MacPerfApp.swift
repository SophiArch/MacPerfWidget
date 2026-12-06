import SwiftUI
import WidgetKit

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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let snapshot {
                StatsView(snapshot: snapshot, layout: .large)
            } else {
                ProgressView("Reading stats…")
            }
            Divider()
            Text("To add the widget: right-click the desktop › Edit Widgets › search “Mac Performance”.")
                .font(.caption).foregroundStyle(.secondary)
            Button("Refresh desktop widget now") {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
        .padding(20)
        .frame(width: 360)
        .task {
            while !Task.isCancelled {
                snapshot = await SystemStats.snapshot(cpuSampleInterval: 1.0)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }
}
