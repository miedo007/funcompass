import WidgetKit
import SwiftUI

struct CompassData {
    let heading: Double
    let direction: String
    let skinId: String
    let backgroundColor: Color
    let letterColor: Color

    static let placeholder = CompassData(
        heading: 0,
        direction: "N",
        skinId: "default",
        backgroundColor: Color(red: 0.09, green: 0.10, blue: 0.13),
        letterColor: Color(red: 0.91, green: 0.87, blue: 0.82)
    )

    static func fromUserDefaults() -> CompassData {
        let defaults = UserDefaults(suiteName: "group.com.thescript.funcompass")

        let heading = defaults?.double(forKey: "compass_heading") ?? 0
        let direction = defaults?.string(forKey: "compass_direction") ?? "N"
        let skinId = defaults?.string(forKey: "compass_skin_id") ?? "default"

        // Get colors from stored values or use defaults
        let bgRed = defaults?.double(forKey: "skin_bg_red") ?? 0.09
        let bgGreen = defaults?.double(forKey: "skin_bg_green") ?? 0.10
        let bgBlue = defaults?.double(forKey: "skin_bg_blue") ?? 0.13

        let letterRed = defaults?.double(forKey: "skin_letter_red") ?? 0.91
        let letterGreen = defaults?.double(forKey: "skin_letter_green") ?? 0.87
        let letterBlue = defaults?.double(forKey: "skin_letter_blue") ?? 0.82

        return CompassData(
            heading: heading,
            direction: direction,
            skinId: skinId,
            backgroundColor: Color(red: bgRed, green: bgGreen, blue: bgBlue),
            letterColor: Color(red: letterRed, green: letterGreen, blue: letterBlue)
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

struct funCompassWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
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
