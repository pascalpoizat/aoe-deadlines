import WidgetKit
import SwiftUI

struct Entry: TimelineEntry {
    let date: Date
    let deadlines: [Deadline]
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        let cal = Calendar(identifier: .gregorian)
        let c = cal.dateComponents([.year, .month, .day], from: .now.addingTimeInterval(10 * 86400))
        return Entry(date: .now, deadlines: [Deadline(title: "Submission", year: c.year!, month: c.month!, day: c.day!)])
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let list = DeadlineStore.load()
        completion(list.isEmpty ? placeholder(in: context) : Entry(date: .now, deadlines: list))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let list = DeadlineStore.load()
        let now = Date()
        // One entry per minute for the next hour, then ask again.
        let entries = (0..<60).map { i in
            Entry(date: now.addingTimeInterval(Double(i) * 60), deadlines: list)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct DeadlineRow: View {
    let deadline: Deadline
    let now: Date
    let compact: Bool

    var color: Color {
        let s = deadline.instant.timeIntervalSince(now)
        if s <= 0 { return .secondary }
        if s < 86400 { return .red }
        if s < 7 * 86400 { return .orange }
        return .primary
    }

    var body: some View {
        if compact {
            VStack(alignment: .leading, spacing: 4) {
                Text(deadline.title).font(.headline).lineLimit(2)
                Spacer(minLength: 0)
                Text(Remaining.text(until: deadline.instant, from: now))
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .minimumScaleFactor(0.5).lineLimit(1)
                Text(deadline.localShort).font(.caption.weight(.medium)).lineLimit(1)
                Text(deadline.aoeLabel).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(deadline.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(deadline.aoeLabel).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Remaining.text(until: deadline.instant, from: now))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(color)
                        .lineLimit(1)
                    Text(deadline.localShort).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}

/// Dense row for the small widget: title, then remaining time + local time.
struct SmallRow: View {
    let deadline: Deadline
    let now: Date

    var body: some View {
        let row = DeadlineRow(deadline: deadline, now: now, compact: false)
        VStack(alignment: .leading, spacing: 0) {
            Text(deadline.title).font(.caption.weight(.semibold)).lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Remaining.text(until: deadline.instant, from: now))
                    .font(.system(.callout, design: .rounded).weight(.bold))
                    .foregroundStyle(row.color)
                    .lineLimit(1)
                Text(deadline.localShort)
                    .font(.system(size: 9)).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
    }
}

struct AoEWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var upcoming: [Deadline] {
        // Only deadlines that are not over yet.
        entry.deadlines.filter { $0.instant > entry.date }
    }

    var maxRows: Int {
        switch family {
        case .systemLarge: return 7
        case .systemMedium: return 3
        default: return 3
        }
    }

    var body: some View {
        Group {
            if upcoming.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "globe")
                        .font(.title)
                    Text("No upcoming deadline").font(.headline)
                    Text("Add some in the AoE Deadlines app").font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            } else if family == .systemSmall && upcoming.count == 1 {
                DeadlineRow(deadline: upcoming[0], now: entry.date, compact: true)
            } else if family == .systemSmall {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(upcoming.prefix(3)) { d in
                        SmallRow(deadline: d, now: entry.date)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Anywhere on Earth", systemImage: "globe")
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(upcoming.prefix(maxRows)) { d in
                        DeadlineRow(deadline: d, now: entry.date, compact: false)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

@main
struct AoEWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AoEWidget", provider: Provider()) { entry in
            AoEWidgetView(entry: entry)
        }
        .configurationDisplayName("AoE Deadlines")
        .description("Time left before your Anywhere on Earth (UTC−12) deadlines.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
