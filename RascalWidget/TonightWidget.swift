import SwiftUI
import WidgetKit

// "Tonight's dinner": the next dinner you haven't cooked, from the shared App Group snapshot the app writes.

struct TonightEntry: TimelineEntry {
    let date: Date
    let snapshot: TonightSnapshot
}

struct TonightProvider: TimelineProvider {
    private static let sample = TonightSnapshot(
        planned: true, title: "Egg Fried Rice", day: "TUE", minutes: 15, cost: 3.9,
        cooked: 1, total: 5, allDone: false, updated: .now)

    func placeholder(in context: Context) -> TonightEntry {
        TonightEntry(date: .now, snapshot: Self.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (TonightEntry) -> Void) {
        completion(TonightEntry(date: .now, snapshot: context.isPreview ? Self.sample : (TonightSnapshot.read() ?? .empty)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TonightEntry>) -> Void) {
        let entry = TonightEntry(date: .now, snapshot: TonightSnapshot.read() ?? .empty)
        // The app reloads this whenever the week changes; the refresh below is only a safety net.
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(3 * 3600))))
    }
}

private let ink = Color(red: 0x1E / 255, green: 0x24 / 255, blue: 0x33 / 255)
private let inkSoft = Color(red: 0x4A / 255, green: 0x51 / 255, blue: 0x63 / 255)
private let sunshine = Color(red: 1, green: 0xC8 / 255, blue: 0x45 / 255)
private let mint = Color(red: 0x26 / 255, green: 0xA0 / 255, blue: 0x79 / 255)

struct TonightWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TonightEntry

    private var s: TonightSnapshot { entry.snapshot }

    var body: some View {
        Group {
            if family == .systemMedium { medium } else { small }
        }
        .foregroundStyle(ink)
        .containerBackground(sunshine, for: .widget)
    }

    // MARK: Small

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !s.planned {
                label("RASCAL")
                Text("Plan your week")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                Spacer(minLength: 0)
                Text("Open the app to start")
                    .font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(inkSoft)
            } else if s.allDone {
                label("THIS WEEK")
                Text("Week pulled off!")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                Spacer(minLength: 0)
                Text("\(s.cooked) of \(s.total) cooked")
                    .font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(inkSoft)
            } else {
                label("UP NEXT · \(s.day)")
                Text(s.title)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                Text("\(s.minutes) min · $\(String(format: "%.2f", s.cost))")
                    .font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(inkSoft)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: Medium

    private var medium: some View {
        HStack(spacing: 12) {
            Image("RascalMaster")
                .resizable()
                .scaledToFit()
                .frame(width: 92)
            VStack(alignment: .leading, spacing: 5) {
                if !s.planned {
                    label("RASCAL")
                    Text("Plan your week")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                    Text("Open the app and I'll plan cheap dinners.")
                        .font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(inkSoft)
                } else if s.allDone {
                    label("THIS WEEK")
                    Text("Week pulled off!")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                    progress
                } else {
                    label("UP NEXT · \(s.day)")
                    Text(s.title)
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .lineLimit(2)
                    Text("\(s.minutes) min · $\(String(format: "%.2f", s.cost))")
                        .font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(inkSoft)
                    Spacer(minLength: 0)
                    progress
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                ForEach(0..<max(s.total, 1), id: \.self) { i in
                    Capsule().fill(i < s.cooked ? mint : Color.white.opacity(0.55)).frame(height: 7)
                }
            }
            Text("\(s.cooked) of \(s.total) dinners pulled off")
                .font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(inkSoft)
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(Color(red: 0x7A / 255, green: 0x5A / 255, blue: 0))
    }
}

@main
struct TonightWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RascalTonight", provider: TonightProvider()) { entry in
            TonightWidgetView(entry: entry)
        }
        .configurationDisplayName("Tonight's dinner")
        .description("The next dinner Rascal planned for you.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
