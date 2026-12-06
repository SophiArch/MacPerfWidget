import WidgetKit
import SwiftUI
import os

private let log = Logger(subsystem: "com.sophiarch.macperf.widget", category: "timeline")

struct StatsEntry: TimelineEntry {
    let date: Date
    let snapshot: StatsSnapshot
}

struct StatsProvider: TimelineProvider {
    func placeholder(in context: Context) -> StatsEntry {
        StatsEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (StatsEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task {
            let s = await SystemStats.snapshot()
            completion(StatsEntry(date: s.date, snapshot: s))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StatsEntry>) -> Void) {
        log.notice("getTimeline requested (family: \(String(describing: context.family), privacy: .public))")
        Task {
            let s = await SystemStats.snapshot()
            let entry = StatsEntry(date: s.date, snapshot: s)
            // Ask for a refresh in 5 minutes. macOS may stretch this to save power.
            let next = Calendar.current.date(byAdding: .minute, value: 5, to: s.date) ?? s.date.addingTimeInterval(300)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

struct MacPerfWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StatsEntry

    var body: some View {
        StatsView(snapshot: entry.snapshot, layout: layout)
            .containerBackground(Dracula.background, for: .widget)
    }

    private var layout: StatsLayout {
        switch family {
        case .systemSmall: return .small
        case .systemMedium: return .medium
        default: return .large
        }
    }
}

@main
struct MacPerfWidget: Widget {
    let kind = "MacPerfWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StatsProvider()) { entry in
            MacPerfWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Mac Performance")
        .description("CPU, GPU, memory and disk usage, including USB drives.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
