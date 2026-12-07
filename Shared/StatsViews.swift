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
    /// Width of the dial in points (its height is half that). Fixed, so the dials never get
    /// squeezed by the disk list however many drives are plugged in.
    var size: CGFloat = 72
    /// Show the label (and detail) under the dial. Off when the caller puts them beside it.
    var showsLabel = true

    /// Green at the left end of the dial, red at the right: the colour at the tip shows the load.
    static let gradientColors: [Color] = [Dracula.green, Dracula.green, Dracula.yellow, Dracula.orange, Dracula.red]

    var body: some View {
        VStack(spacing: compact ? 1 : 2) {
            GeometryReader { geo in
                // Everything scales with the dial's width so the % always fits inside the arc.
                let w = size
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
                        if w >= 90 {   // big dials only: on smaller ones the needle would hit the %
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
            .frame(width: size, height: size / 2)

            if showsLabel {
                Text(label)
                    .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .lineLimit(1)
            }
            if showsLabel, let detail {
                Text(detail).font(.caption2).monospacedDigit()
                    .foregroundStyle(Dracula.comment).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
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

/// One compact line per disk: "Macintosh HD  ████░░  105 GB free".
/// With `stacked`, the name and detail sit above the bar (used in the narrow disk column).
struct UsageBar: View {
    let label: String
    let fraction: Double?
    let detail: String
    var compact = false
    var stacked = false
    /// Room for the disk name; long names are shortened in the middle.
    var labelWidth: CGFloat = 110
    /// Room for "186.72 GB free", so the bars of all rows line up.
    var detailWidth: CGFloat = 80

    var body: some View {
        if stacked {
            VStack(alignment: .leading, spacing: compact ? 2 : 3) {
                HStack(spacing: 4) {
                    Text(label).font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                        .lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 4)
                    Text(detail).font(.caption2).monospacedDigit().foregroundStyle(Dracula.comment)
                        .lineLimit(1).fixedSize()
                }
                bar.frame(height: compact ? 4 : 5)
            }
        } else {
            HStack(spacing: 6) {
                Text(label)
                    .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .lineLimit(1).truncationMode(.middle)
                    .frame(width: labelWidth, alignment: .leading)
                bar.frame(height: compact ? 4 : 6).frame(minWidth: 24)
                Text(detail)
                    .font(.caption2).monospacedDigit()
                    .foregroundStyle(Dracula.comment).lineLimit(1).minimumScaleFactor(0.8)
                    .frame(width: detailWidth, alignment: .trailing)
            }
            .frame(height: compact ? 13 : 15)
        }
    }

    private var bar: some View {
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

    // Small: CPU, GPU, Memory, and the internal drive only
    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            systemDials(dialSize: 36, compact: true)
            Spacer(minLength: 0)
            if let disk = snapshot.disks.first {
                UsageBar(label: disk.name, fraction: disk.usedFraction,
                         detail: Fmt.percent(disk.usedFraction), compact: true, stacked: true)
            }
            if snapshot.disks.count > 1 {
                Text("+\(snapshot.disks.count - 1) external").font(.caption2).foregroundStyle(Dracula.comment)
            }
            updated
        }
    }

    // Medium: dial rows (small dial + name) on the left, up to 3 disks on the right
    private var medium: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    dialRow("CPU", snapshot.cpuUsage)
                    dialRow("GPU", snapshot.gpuUsage)
                    dialRow("Mem", snapshot.memoryFraction, detail: memoryDetail)
                }
                .frame(width: 104, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                columnDivider
                VStack(alignment: .leading, spacing: 5) {
                    diskRows(limit: 3, compact: true)
                    Spacer(minLength: 0)
                }
            }
            HStack {
                updated
                Spacer()
                moreDisks(limit: 3)
            }
        }
    }

    // Large: CPU, GPU, Memory dials stacked on the left, up to 6 disks on the right
    private var large: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .center, spacing: 10) {
                    section("System")
                    UsageDial(label: "CPU", fraction: snapshot.cpuUsage, size: 80)
                    UsageDial(label: "GPU", fraction: snapshot.gpuUsage, size: 80)
                    UsageDial(label: "Memory", fraction: snapshot.memoryFraction, detail: memoryDetail, size: 80)
                    if let p = snapshot.memoryPressure, p != "Normal" {   // only shown when memory is tight
                        Text("Pressure: \(p)").font(.caption2).foregroundStyle(pressureColor(p))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .frame(width: 92)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                columnDivider
                VStack(alignment: .leading, spacing: 10) {
                    section("Disks")
                    diskRows(limit: 6, compact: false)
                    Spacer(minLength: 0)
                }
            }
            HStack {
                updated
                Spacer()
                moreDisks(limit: 6)
            }
        }
    }

    private var memoryDetail: String {
        "\(Fmt.memoryShort(snapshot.memoryUsedBytes)) / \(Fmt.memoryShort(snapshot.memoryTotalBytes)) GB"
    }

    private var columnDivider: some View {
        Rectangle().fill(Dracula.currentLine).frame(width: 1)
    }

    /// Medium widget: a small dial (with its % inside) and the name beside it.
    private func dialRow(_ label: String, _ fraction: Double?, detail: String? = nil) -> some View {
        HStack(spacing: 6) {
            UsageDial(label: label, fraction: fraction, compact: true, size: 46, showsLabel: false)
            VStack(alignment: .leading, spacing: 0) {
                Text(label).font(.caption2.weight(.semibold)).lineLimit(1)
                if let detail {
                    Text(detail).font(.system(size: 9)).monospacedDigit()
                        .foregroundStyle(Dracula.comment).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        }
    }

    /// CPU, GPU and Memory dials at a fixed size. They keep their space first;
    /// the disk list gets whatever is left.
    private func systemDials(dialSize: CGFloat, compact: Bool) -> some View {
        HStack(alignment: .top, spacing: 0) {
            UsageDial(label: "CPU", fraction: snapshot.cpuUsage, compact: compact, size: dialSize)
                .frame(maxWidth: .infinity)
            UsageDial(label: "GPU", fraction: snapshot.gpuUsage, compact: compact, size: dialSize)
                .frame(maxWidth: .infinity)
            UsageDial(label: compact ? "Mem" : "Memory", fraction: snapshot.memoryFraction,
                      detail: dialSize < 50 ? nil
                          : "\(Fmt.memoryShort(snapshot.memoryUsedBytes)) / \(Fmt.memoryShort(snapshot.memoryTotalBytes)) GB",
                      compact: compact, size: dialSize)
                .frame(maxWidth: .infinity)
        }
        .fixedSize(horizontal: false, vertical: true)
        .layoutPriority(1)
    }

    @ViewBuilder private func diskRows(limit: Int, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 9) {
            if snapshot.disks.isEmpty {
                Text("No disks found").font(.caption).foregroundStyle(Dracula.comment)
            }
            ForEach(snapshot.disks.prefix(limit)) { disk in
                UsageBar(label: (disk.isInternal ? "" : "⏏ ") + disk.name,
                         fraction: disk.usedFraction,
                         detail: "\(Fmt.bytes(disk.freeBytes)) free",
                         compact: compact, stacked: true)
            }
        }
    }

    @ViewBuilder private func moreDisks(limit: Int) -> some View {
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
