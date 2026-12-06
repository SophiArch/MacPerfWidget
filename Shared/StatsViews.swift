import SwiftUI
import WidgetKit

/// Dracula palette (https://draculatheme.com).
enum Dracula {
    static let background  = Color(red: 0x28/255, green: 0x2a/255, blue: 0x36/255)
    static let currentLine = Color(red: 0x44/255, green: 0x47/255, blue: 0x5a/255)
    static let foreground  = Color(red: 0xf8/255, green: 0xf8/255, blue: 0xf2/255)
    static let comment     = Color(red: 0x62/255, green: 0x72/255, blue: 0xa4/255)
    static let cyan        = Color(red: 0x8b/255, green: 0xe9/255, blue: 0xfd/255)
    static let green       = Color(red: 0x50/255, green: 0xfa/255, blue: 0x7b/255)
    static let orange      = Color(red: 0xff/255, green: 0xb8/255, blue: 0x6c/255)
    static let pink        = Color(red: 0xff/255, green: 0x79/255, blue: 0xc6/255)
    static let purple      = Color(red: 0xbd/255, green: 0x93/255, blue: 0xf9/255)
    static let red         = Color(red: 0xff/255, green: 0x55/255, blue: 0x55/255)
    static let yellow      = Color(red: 0xf1/255, green: 0xfa/255, blue: 0x8c/255)
}

/// Speedometer-style half-circle dial, e.g. for CPU / GPU / Memory.
struct UsageDial: View {
    let label: String
    let fraction: Double?
    var detail: String? = nil
    var compact = false

    /// Green at the left end of the dial, red at the right: the colour at the tip shows the load.
    static let gradientColors: [Color] = [Dracula.green, Dracula.green, Dracula.yellow, Dracula.orange, Dracula.red]

    var body: some View {
        VStack(spacing: compact ? 1 : 2) {
            GeometryReader { geo in
                // Everything scales with the dial's width so the % always fits inside the arc.
                let w = geo.size.width
                let lineWidth = max(4, w * 0.075)
                let inset = lineWidth / 2
                // Centre the arc on the bottom edge (less the stroke half-width) of a 2:1 box.
                let center = UnitPoint(x: 0.5, y: geo.size.height > 0 ? (geo.size.height - inset) / geo.size.height : 1)
                let gradient = AngularGradient(colors: Self.gradientColors, center: center,
                                               startAngle: .degrees(180), endAngle: .degrees(360))
                let stroke = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                ZStack {
                    DialArc(fraction: 1, inset: inset).stroke(Dracula.currentLine, style: stroke)
                    if let f = fraction, f > 0.005 {
                        DialArc(fraction: f, inset: inset).stroke(gradient, style: stroke)
                            .widgetAccentable()
                        if w >= 80 {
                            DialNeedle(fraction: f, inset: inset, lineWidth: lineWidth)
                                .stroke(Dracula.foreground.opacity(0.8), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        }
                    }
                    VStack {
                        Spacer(minLength: 0)
                        Text(Fmt.percent(fraction))
                            .font(.system(size: max(9, w * 0.17), weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(fraction == nil ? Dracula.comment : Dracula.foreground)
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: w * 0.58)
                    }
                }
            }
            .aspectRatio(2, contentMode: .fit)

            Text(label)
                .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                .lineLimit(1)
            if let detail {
                Text(detail).font(.caption2).monospacedDigit()
                    .foregroundStyle(Dracula.comment).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: fraction)
    }
}

/// The upper half of a circle, drawn from the left end clockwise to `fraction` of the way across.
private struct DialArc: Shape {
    var fraction: Double
    var inset: CGFloat

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.maxY - inset)
        let radius = max(0, min(rect.width / 2, rect.height) - inset)
        var p = Path()
        p.addArc(center: center, radius: radius,
                 startAngle: .degrees(180), endAngle: .degrees(180 + 180 * min(max(fraction, 0), 1)),
                 clockwise: false)
        return p
    }
}

/// A short pointer just inside the arc, marking the current value.
private struct DialNeedle: Shape {
    var fraction: Double
    var inset: CGFloat
    var lineWidth: CGFloat

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.maxY - inset)
        let radius = max(0, min(rect.width / 2, rect.height) - inset)
        let angle = Angle.degrees(180 + 180 * min(max(fraction, 0), 1)).radians
        let dir = CGPoint(x: cos(angle), y: sin(angle))
        let outer = radius - lineWidth / 2 - 2
        let inner = radius * 0.62
        var p = Path()
        p.move(to: CGPoint(x: center.x + dir.x * inner, y: center.y + dir.y * inner))
        p.addLine(to: CGPoint(x: center.x + dir.x * outer, y: center.y + dir.y * outer))
        return p
    }
}

/// A labelled horizontal bar, used for disks: "Macintosh HD  ████░░  210 GB free".
struct UsageBar: View {
    let label: String
    let fraction: Double?
    let detail: String
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 2 : 4) {
            HStack(spacing: 4) {
                Text(label).font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(detail).font(compact ? .caption2 : .caption).monospacedDigit()
                    .foregroundStyle(Dracula.comment).lineLimit(1)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Dracula.currentLine)
                    Capsule()
                        .fill(LinearGradient(colors: [color.opacity(0.65), color],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, geo.size.width * CGFloat(fraction ?? 0)))
                        .widgetAccentable()
                }
            }
            .frame(height: compact ? 5 : 8)
        }
    }

    /// Green up to 70%, orange to 85%, red above.
    private var color: Color {
        guard let f = fraction else { return Dracula.comment }
        let pct = (f * 100).rounded()   // match the % shown in the label
        if pct > 85 { return Dracula.red }
        if pct > 70 { return Dracula.orange }
        return Dracula.green
    }
}

enum StatsLayout { case small, medium, large }

struct StatsView: View {
    let snapshot: StatsSnapshot
    let layout: StatsLayout

    var body: some View {
        Group {
            switch layout {
            case .small: small
            case .medium: medium
            case .large: large
            }
        }
        .foregroundStyle(Dracula.foreground)
        .environment(\.colorScheme, .dark)
    }

    // Small: CPU, GPU, Memory, main disk
    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            systemDials(compact: true)
            Spacer(minLength: 0)
            if let disk = snapshot.disks.first {
                UsageBar(label: disk.name, fraction: disk.usedFraction, detail: Fmt.percent(disk.usedFraction), compact: true)
            }
            if snapshot.disks.count > 1 {
                Text("+\(snapshot.disks.count - 1) external").font(.caption2).foregroundStyle(Dracula.comment)
            }
            updated
        }
    }

    // Medium: dials across the top, disks underneath
    private var medium: some View {
        VStack(alignment: .leading, spacing: 8) {
            systemDials(compact: false)
            Spacer(minLength: 0)
            HStack(alignment: .top, spacing: 14) {
                ForEach(snapshot.disks.prefix(2)) { disk in
                    UsageBar(label: (disk.isInternal ? "" : "⏏ ") + disk.name,
                             fraction: disk.usedFraction,
                             detail: "\(Fmt.bytes(disk.freeBytes)) free", compact: true)
                }
            }
            HStack {
                updated
                Spacer()
                if snapshot.disks.count > 2 {
                    Text("+\(snapshot.disks.count - 2) more").font(.caption2).foregroundStyle(Dracula.comment)
                }
            }
        }
    }

    // Large: everything with detail
    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("System")
            systemDials(compact: false)
            if let p = snapshot.memoryPressure, p != "Normal" {   // only shown when memory is tight
                Text("Memory pressure: \(p)").font(.caption2).foregroundStyle(pressureColor(p))
            }
            Rectangle().fill(Dracula.currentLine).frame(height: 1)
            section("Disks")
            diskBars(limit: 6)
            Spacer(minLength: 0)
            updated
        }
    }

    private func systemDials(compact: Bool) -> some View {
        HStack(alignment: .top, spacing: compact ? 6 : 14) {
            UsageDial(label: "CPU", fraction: snapshot.cpuUsage, compact: compact)
                .frame(maxWidth: .infinity)
            UsageDial(label: "GPU", fraction: snapshot.gpuUsage, compact: compact)
                .frame(maxWidth: .infinity)
            UsageDial(label: compact ? "Mem" : "Memory", fraction: snapshot.memoryFraction,
                      detail: compact ? nil
                          : "\(Fmt.memory(snapshot.memoryUsedBytes)) / \(Fmt.memory(snapshot.memoryTotalBytes))",
                      compact: compact)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private func diskBars(limit: Int) -> some View {
        if snapshot.disks.isEmpty {
            Text("No disks found").font(.caption).foregroundStyle(Dracula.comment)
        }
        ForEach(snapshot.disks.prefix(limit)) { disk in
            UsageBar(label: (disk.isInternal ? "" : "⏏ ") + disk.name,
                     fraction: disk.usedFraction,
                     detail: "\(Fmt.bytes(disk.freeBytes)) free")
        }
        if snapshot.disks.count > limit {
            Text("+\(snapshot.disks.count - limit) more").font(.caption2).foregroundStyle(Dracula.comment)
        }
    }

    private func section(_ title: String) -> some View {
        Text(title.uppercased()).font(.caption2.weight(.bold)).foregroundStyle(Dracula.purple)
    }

    private var updated: some View {
        Text("Updated \(snapshot.date, style: .time)").font(.caption2).foregroundStyle(Dracula.comment.opacity(0.75))
    }

    private func pressureColor(_ p: String) -> Color {
        switch p { case "Critical": return Dracula.red; case "Warning": return Dracula.orange; default: return Dracula.comment }
    }
}
