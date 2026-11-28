import SwiftUI
import WidgetKit

// Phase 0 placeholder: proves the widget extension builds, signs and ships.
// Real data comes from the app's plan via an App Group later.

struct TonightEntry: TimelineEntry {
    let date: Date
    let dinner: String
    let minutes: Int
}

struct TonightProvider: TimelineProvider {
    private let sample = TonightEntry(date: .now, dinner: "Egg Fried Rice", minutes: 15)

    func placeholder(in context: Context) -> TonightEntry { sample }

    func getSnapshot(in context: Context, completion: @escaping (TonightEntry) -> Void) {
        completion(sample)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TonightEntry>) -> Void) {
        completion(Timeline(entries: [sample], policy: .never))
    }
}

struct TonightWidgetView: View {
    let entry: TonightEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("TONIGHT")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
            Text(entry.dinner)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .lineLimit(2)
            Spacer(minLength: 0)
            Label("\(entry.minutes) min", systemImage: "timer")
                .font(.system(size: 13, weight: .bold, design: .rounded))
        }
        .foregroundStyle(Color(red: 0x1E / 255, green: 0x24 / 255, blue: 0x33 / 255))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(Color(red: 1, green: 0xC8 / 255, blue: 0x45 / 255), for: .widget)
    }
}

@main
struct TonightWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RascalTonight", provider: TonightProvider()) { entry in
            TonightWidgetView(entry: entry)
        }
        .configurationDisplayName("Tonight's dinner")
        .description("What Rascal planned for tonight.")
        .supportedFamilies([.systemSmall])
    }
}
