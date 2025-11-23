import WidgetKit
import SwiftUI

struct CompassData {
    let heading: Double
    let direction: String
    let skinId: String
    let backgroundColor: Color
    let letterColor: Color
    let ringColor: Color
    let isPremium: Bool

    static let placeholder = CompassData(
        heading: 0,
        direction: "N",
        skinId: "default",
        backgroundColor: Color(red: 0.09, green: 0.10, blue: 0.13),
        letterColor: Color(red: 0.91, green: 0.87, blue: 0.82),
        ringColor: Color(red: 0.91, green: 0.87, blue: 0.82),
        isPremium: true
    )

    static func fromUserDefaults() -> CompassData {
        let defaults = UserDefaults(suiteName: "group.com.thescript.funcompass")

        let heading = defaults?.double(forKey: "compass_heading") ?? 0
        let direction = defaults?.string(forKey: "compass_direction") ?? "N"
        let skinId = defaults?.string(forKey: "compass_skin_id") ?? "default"
        let isPremium = defaults?.bool(forKey: "is_premium") ?? false

        // Get colors from stored values or use defaults
        let bgRed = defaults?.double(forKey: "skin_bg_red") ?? 0.09
        let bgGreen = defaults?.double(forKey: "skin_bg_green") ?? 0.10
        let bgBlue = defaults?.double(forKey: "skin_bg_blue") ?? 0.13

        let letterRed = defaults?.double(forKey: "skin_letter_red") ?? 0.91
        let letterGreen = defaults?.double(forKey: "skin_letter_green") ?? 0.87
        let letterBlue = defaults?.double(forKey: "skin_letter_blue") ?? 0.82

        let ringRed = defaults?.double(forKey: "skin_ring_red") ?? 0.91
        let ringGreen = defaults?.double(forKey: "skin_ring_green") ?? 0.87
        let ringBlue = defaults?.double(forKey: "skin_ring_blue") ?? 0.82

        return CompassData(
            heading: heading,
            direction: direction,
            skinId: skinId,
            backgroundColor: Color(red: bgRed, green: bgGreen, blue: bgBlue),
            letterColor: Color(red: letterRed, green: letterGreen, blue: letterBlue),
            ringColor: Color(red: ringRed, green: ringGreen, blue: ringBlue),
            isPremium: isPremium
        )
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> CompassEntry {
        CompassEntry(date: Date(), data: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (CompassEntry) -> ()) {
        let entry = CompassEntry(date: Date(), data: CompassData.fromUserDefaults())
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let currentDate = Date()
        let entry = CompassEntry(date: currentDate, data: CompassData.fromUserDefaults())

        // Refresh every 15 minutes
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: currentDate)!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
}

struct CompassEntry: TimelineEntry {
    let date: Date
    let data: CompassData
}

// Ring configuration for static display
struct RingConfig {
    let radiusFactor: Double
    let opacity: Double
    let strokeWidth: Double
    let startAngle: Double
    let sweepAngle: Double
}

struct RingsView: View {
    let ringColor: Color
    let size: CGFloat

    // Static ring configurations matching the Flutter app
    let rings: [RingConfig] = [
        RingConfig(radiusFactor: 0.54, opacity: 0.24, strokeWidth: 0.82, startAngle: 0, sweepAngle: 180),
        RingConfig(radiusFactor: 0.72, opacity: 0.24, strokeWidth: 0.74, startAngle: 45, sweepAngle: 160),
        RingConfig(radiusFactor: 1.02, opacity: 0.20, strokeWidth: 0.70, startAngle: 90, sweepAngle: 150),
        RingConfig(radiusFactor: 1.30, opacity: 0.16, strokeWidth: 0.62, startAngle: 135, sweepAngle: 140),
        RingConfig(radiusFactor: 1.70, opacity: 0.14, strokeWidth: 0.58, startAngle: 180, sweepAngle: 130),
    ]

    var body: some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let baseRadius = min(canvasSize.width, canvasSize.height) / 2

            for ring in rings {
                let radius = baseRadius * ring.radiusFactor
                let path = Path { p in
                    p.addArc(
                        center: center,
                        radius: radius,
                        startAngle: .degrees(ring.startAngle),
                        endAngle: .degrees(ring.startAngle + ring.sweepAngle),
                        clockwise: false
                    )
                }
                context.stroke(
                    path,
                    with: .color(ringColor.opacity(ring.opacity)),
                    style: StrokeStyle(lineWidth: ring.strokeWidth, lineCap: .round)
                )
            }
        }
    }
}

struct funCompassWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if entry.data.isPremium {
                    // Rings
                    RingsView(ringColor: entry.data.ringColor, size: geo.size.width)

                    // Center content
                    VStack(spacing: 4) {
                        // Direction letter
                        Text(entry.data.direction)
                            .font(.system(size: family == .systemSmall ? 48 : 64, weight: .bold, design: .default))
                            .foregroundColor(entry.data.letterColor)
                            .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)

                        // Degrees
                        Text("\(Int(entry.data.heading))°")
                            .font(.system(size: family == .systemSmall ? 16 : 20, weight: .medium, design: .monospaced))
                            .foregroundColor(entry.data.letterColor.opacity(0.7))
                    }

                    // (fun) label with red dot at bottom
                    VStack {
                        Spacer()
                        HStack(spacing: 4) {
                            Text("(fun)")
                                .font(.system(size: 10, weight: .medium, design: .default))
                                .foregroundColor(entry.data.letterColor.opacity(0.4))
                            Circle()
                                .fill(Color.red)
                                .frame(width: 5, height: 5)
                        }
                        .padding(.bottom, 4)
                    }
                } else {
                    // Locked state - show tap to unlock
                    VStack(spacing: 12) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 32))
                            .foregroundColor(entry.data.letterColor.opacity(0.6))

                        Text("Tap to Unlock")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(entry.data.letterColor.opacity(0.8))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .widgetURL(entry.data.isPremium ? nil : URL(string: "funcompass://subscription"))
        .containerBackground(for: .widget) {
            entry.data.backgroundColor
                .ignoresSafeArea()
        }
    }
}

@main
struct funCompassWidget: Widget {
    let kind: String = "funCompassWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            funCompassWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("(fun) Compass")
        .description("Shows your current compass direction.")
        .supportedFamilies([.systemSmall])
    }
}

#Preview(as: .systemSmall) {
    funCompassWidget()
} timeline: {
    CompassEntry(date: .now, data: .placeholder)
}
