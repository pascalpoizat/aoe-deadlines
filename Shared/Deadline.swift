import Foundation

/// A deadline expressed "Anywhere on Earth" (UTC-12): it is over once the
/// given day has ended everywhere on the planet.
struct Deadline: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var year: Int
    var month: Int
    var day: Int
    var hour: Int = 23
    var minute: Int = 59

    static let aoe = TimeZone(secondsFromGMT: -12 * 3600)!

    /// Absolute instant of the deadline (end of the given minute, AoE).
    var instant: Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = Deadline.aoe
        let comps = DateComponents(year: year, month: month, day: day,
                                   hour: hour, minute: minute, second: 59)
        return cal.date(from: comps) ?? .distantPast
    }

    var aoeLabel: String {
        String(format: "%04d-%02d-%02d %02d:%02d AoE", year, month, day, hour, minute)
    }

    /// Short local-time equivalent, e.g. "Fri, Nov 27, 12:59" (machine's time zone).
    var localShort: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.timeZone = .current
        f.setLocalizedDateFormatFromTemplate("EEEdMMMHHmm")
        return f.string(from: instant)
    }

    /// Very short local time for the widget: "Fri 12:59" within the coming week,
    /// "Dec 3 12:59" further away (machine's time zone).
    func localCompact(from now: Date = .now) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.timeZone = .current
        let soon = instant.timeIntervalSince(now) < 6 * 86400
        f.setLocalizedDateFormatFromTemplate(soon ? "EEEHHmm" : "MMMdHHmm")
        return f.string(from: instant).replacingOccurrences(of: ",", with: "")
    }

    var localLabel: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: instant)
    }
}

enum DeadlineStore {
    /// Real home directory (not the sandbox container one).
    static var realHome: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir))
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    static var directory: URL {
        realHome.appendingPathComponent("Library/Application Support/AoEDeadlines", isDirectory: true)
    }

    static var fileURL: URL { directory.appendingPathComponent("deadlines.json") }

    static func load() -> [Deadline] {
        guard let data = try? Data(contentsOf: fileURL),
              let list = try? JSONDecoder().decode([Deadline].self, from: data) else { return [] }
        return list.sorted { $0.instant < $1.instant }
    }

    static func save(_ list: [Deadline]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(list).write(to: fileURL, options: .atomic)
    }
}

enum Remaining {
    /// Compact countdown, e.g. "12d 4h", "3h 07m", "Over".
    static func text(until target: Date, from now: Date = .now) -> String {
        let s = Int(target.timeIntervalSince(now))
        if s <= 0 { return "Over" }
        let d = s / 86400, h = (s % 86400) / 3600, m = (s % 3600) / 60
        if d > 0 { return "\(d)d \(h)h" }
        if h > 0 { return String(format: "%dh %02dm", h, m) }
        return "\(max(m, 1))m"
    }
}
