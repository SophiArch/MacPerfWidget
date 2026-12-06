import SwiftUI

/// A labelled horizontal bar, e.g. "CPU  ███░░░  23%".
struct UsageBar: View {
    let label: String
    let fraction: Double?
    let detail: String
    var tint: Color = .accentColor
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 2 : 3) {
            HStack(spacing: 4) {
                Text(label).font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(detail).font(compact ? .caption2 : .caption).monospacedDigit()
                    .foregroundStyle(.secondary).lineLimit(1)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(color)
                        .frame(width: max(0, geo.size.width * CGFloat(fraction ?? 0)))
                }
            }
            .frame(height: compact ? 4 : 6)
        }
    }

    private var color: Color {
        guard let f = fraction else { return .gray }
        let pct = (f * 100).rounded()   // match the % shown in the label
        if pct > 85 { return .red }
        if pct > 70 { return .orange }
        return .green
    }
}

enum StatsLayout { case small, medium, large }

struct StatsView: View {
    let snapshot: StatsSnapshot
    let layout: StatsLayout

    var body: some View {
        switch layout {
        case .small: small
        case .medium: medium
        case .large: large
        }
    }

    // Small: CPU, GPU, Memory, main disk
    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            UsageBar(label: "CPU", fraction: snapshot.cpuUsage, detail: Fmt.percent(snapshot.cpuUsage), tint: .blue, compact: true)
            UsageBar(label: "GPU", fraction: snapshot.gpuUsage, detail: Fmt.percent(snapshot.gpuUsage), tint: .purple, compact: true)
            UsageBar(label: "Memory", fraction: snapshot.memoryFraction, detail: Fmt.percent(snapshot.memoryFraction), tint: .green, compact: true)
            if let disk = snapshot.disks.first {
                UsageBar(label: disk.name, fraction: disk.usedFraction, detail: Fmt.percent(disk.usedFraction), tint: .teal, compact: true)
            }
            if snapshot.disks.count > 1 {
                Text("+\(snapshot.disks.count - 1) external").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            updated
        }
    }

    // Medium: system on the left, disks on the right
    private var medium: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                systemBars
                Spacer(minLength: 0)
                updated
            }
            VStack(alignment: .leading, spacing: 8) {
                diskBars(limit: 3)
                Spacer(minLength: 0)
            }
        }
    }

    // Large: everything with detail
    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("System")
            systemBars
            if let p = snapshot.memoryPressure, p != "Normal" {   // only shown when memory is tight
                Text("Memory pressure: \(p)").font(.caption2).foregroundStyle(pressureColor(p))
            }
            Divider()
            section("Disks")
            diskBars(limit: 6)
            Spacer(minLength: 0)
            updated
        }
    }

    @ViewBuilder private var systemBars: some View {
        UsageBar(label: "CPU", fraction: snapshot.cpuUsage, detail: Fmt.percent(snapshot.cpuUsage), tint: .blue)
        UsageBar(label: "GPU", fraction: snapshot.gpuUsage, detail: Fmt.percent(snapshot.gpuUsage), tint: .purple)
        UsageBar(label: "Memory", fraction: snapshot.memoryFraction,
                 detail: "\(Fmt.memory(snapshot.memoryUsedBytes)) / \(Fmt.memory(snapshot.memoryTotalBytes))", tint: .green)
    }

    @ViewBuilder private func diskBars(limit: Int) -> some View {
        if snapshot.disks.isEmpty {
            Text("No disks found").font(.caption).foregroundStyle(.secondary)
        }
        ForEach(snapshot.disks.prefix(limit)) { disk in
            UsageBar(label: (disk.isInternal ? "" : "⏏ ") + disk.name,
                     fraction: disk.usedFraction,
                     detail: "\(Fmt.bytes(disk.freeBytes)) free",
                     tint: .teal)
        }
        if snapshot.disks.count > limit {
            Text("+\(snapshot.disks.count - limit) more").font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func section(_ title: String) -> some View {
        Text(title.uppercased()).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
    }

    private var updated: some View {
        Text("Updated \(snapshot.date, style: .time)").font(.caption2).foregroundStyle(.tertiary)
    }

    private func pressureColor(_ p: String) -> Color {
        switch p { case "Critical": return .red; case "Warning": return .orange; default: return .secondary }
    }
}
