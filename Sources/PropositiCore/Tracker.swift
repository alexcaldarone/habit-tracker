import Foundation

/// An integer civil date, independent of the length and time zone of a local day.
public struct Day: Hashable, Comparable, Codable, Identifiable {
    public let raw: Int
    public var id: Int { raw }
    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()
    public init(_ raw: Int) { self.raw = raw }
    public init(_ date: Date, zone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        raw = Int(floor(Self.utc.date(from: parts)!.timeIntervalSince1970 / 86400))
    }
    public var parts: DateComponents {
        Self.utc.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(raw) * 86400))
    }
    public func date(zone: TimeZone = .current) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var components = parts
        components.hour = 12
        return calendar.date(from: components)!
    }
    public var weekday: Int { ((raw + 3) % 7 + 7) % 7 } // Monday = 0
    public var monday: Day { adding(-weekday) }
    public func adding(_ days: Int) -> Day { Day(raw + days) }
    public static func < (lhs: Day, rhs: Day) -> Bool { lhs.raw < rhs.raw }
    public static let labels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
}

public enum Daypart: String, Codable, CaseIterable, Identifiable {
    case morning = "Morning", afternoon = "Afternoon", evening = "Evening"
    public var id: Self { self }
    public var symbol: String {
        switch self { case .morning: return "sunrise"; case .afternoon: return "sun.max"; case .evening: return "moon" }
    }
    public var defaultMinute: Int {
        switch self { case .morning: return 8*60; case .afternoon: return 14*60; case .evening: return 20*60 }
    }
}

public struct Schedule: Codable, Equatable {
    public var start: Day
    public var end: Day?
    public var days: Set<Int>
    public var interval: Int
    public var everyOtherDay: Bool
    public init(start: Day, end: Day? = nil, days: Set<Int> = Set(0..<7), interval: Int = 1, everyOtherDay: Bool = false) {
        self.start = start; self.end = end; self.days = days; self.interval = interval
        self.everyOtherDay = everyOtherDay
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        start = try values.decode(Day.self, forKey: .start)
        end = try values.decodeIfPresent(Day.self, forKey: .end)
        days = try values.decode(Set<Int>.self, forKey: .days)
        interval = try values.decode(Int.self, forKey: .interval)
        // Existing SQLite records and backups only used weekly schedules.
        everyOtherDay = try values.decodeIfPresent(Bool.self, forKey: .everyOtherDay) ?? false
    }
    public func includes(_ day: Day) -> Bool {
        guard day >= start, end.map({ day <= $0 }) ?? true else { return false }
        if everyOtherDay { return (day.raw - start.raw).isMultiple(of: 2) }
        guard days.contains(day.weekday), interval > 0 else { return false }
        return ((day.monday.raw - start.monday.raw) / 7).isMultiple(of: interval)
    }
    public var summary: String {
        if everyOtherDay { return "Every other day" }
        let labels = days.sorted().map { Day.labels[$0] }.joined(separator: ", ")
        if interval > 1 { return "\(labels) · every \(interval) weeks" }
        if days.count == 7 { return "Every day" }
        if days == Set(0..<5) { return "Weekdays" }
        if days == [5, 6] { return "Weekends" }
        return labels
    }
}

public struct Rule: Codable, Equatable {
    public var effective: Day
    public var name: String
    public var skill: String
    public var part: Daypart
    public var schedule: Schedule
    public init(effective: Day, name: String, skill: String, part: Daypart, schedule: Schedule) {
        self.effective = effective; self.name = name; self.skill = skill; self.part = part; self.schedule = schedule
    }
}
public struct Habit: Identifiable, Equatable, Codable {
    public var id: UUID
    public var rules: [Rule]
    public var archivedFrom: Day?
    public init(id: UUID = UUID(), rule: Rule) { self.id = id; rules = [rule] }
    public var latest: Rule { rules[rules.count-1] }
    public func rule(on day: Day) -> Rule? {
        guard archivedFrom.map({ day < $0 }) ?? true else { return nil }
        return rules.last { $0.effective <= day }
    }
    public func due(on day: Day) -> Rule? {
        guard let rule = rule(on: day), rule.schedule.includes(day) else { return nil }
        return rule
    }
    public mutating func revise(_ rule: Rule) {
        rules.removeAll { $0.effective >= rule.effective }
        rules.append(rule)
    }
}
public struct Check: Hashable, Codable {
    public let habit: UUID
    public let day: Day
    public init(_ habit: UUID, _ day: Day) { self.habit = habit; self.day = day }
}
public struct Reminder: Codable, Equatable {
    public var part: Daypart
    public var minute: Int
    public var enabled: Bool
    public init(_ part: Daypart, minute: Int? = nil, enabled: Bool = false) {
        self.part = part; self.minute = minute ?? part.defaultMinute; self.enabled = enabled
    }
}
public struct Score: Equatable {
    public var done = 0, due = 0
    public var full: Bool { due > 0 && done == due }
    public var level: Int { full ? 4 : (due == 0 ? 0 : Int(ceil(3 * Double(done) / Double(due)))) }
}
public struct Streak: Equatable { public var current = 0, best = 0 }

public struct Tracker: Codable, Equatable {
    public var version = 1
    public var habits: [Habit] = []
    public var checks: Set<Check> = []
    public var reminders = Daypart.allCases.map { Reminder($0) }
    public init() {}
    public func score(on day: Day, habit id: UUID? = nil, skill: String? = nil) -> Score {
        var result = Score()
        for habit in habits where id == nil || habit.id == id {
            guard let rule = habit.due(on: day), skill == nil || rule.skill == skill else { continue }
            result.due += 1
            if checks.contains(Check(habit.id, day)) { result.done += 1 }
        }
        return result
    }
    public func streak(through today: Day, habit id: UUID? = nil, skill: String? = nil) -> Streak {
        var result = Streak()
        guard let start = habits.compactMap({ $0.rules.first?.effective.raw }).min(), start <= today.raw else { return result }
        for raw in start...today.raw {
            let score = score(on: Day(raw), habit: id, skill: skill)
            if score.full { result.current += 1; result.best = max(result.best, result.current) }
            else if score.due > 0 && raw < today.raw { result.current = 0 }
        }
        return result
    }
    public func validate() throws {
        let ids = Set(habits.map(\.id))
        func valid(_ day: Day) -> Bool { (-25567...109572).contains(day.raw) } // 1900–2269
        guard version == 1, ids.count == habits.count, Set(reminders.map(\.part)) == Set(Daypart.allCases),
              reminders.count == Daypart.allCases.count, reminders.allSatisfy({ (0..<1440).contains($0.minute) }) else { throw TrackerError.invalidBackup }
        for habit in habits {
            guard !habit.rules.isEmpty, habit.archivedFrom.map(valid) ?? true else { throw TrackerError.invalidBackup }
            var previous: Day?
            for rule in habit.rules {
                let s = rule.schedule
                guard valid(rule.effective), valid(s.start), s.end.map({ valid($0) && $0 >= s.start }) ?? true,
                      !s.days.isEmpty, s.days.isSubset(of: Set(0..<7)), (1...12).contains(s.interval),
                      !s.everyOtherDay || (s.days.count == 7 && s.interval == 1),
                      !rule.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      previous.map({ $0 < rule.effective }) ?? true else { throw TrackerError.invalidBackup }
                previous = rule.effective
            }
        }
        let byID = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })
        guard checks.allSatisfy({ valid($0.day) && byID[$0.habit]?.due(on: $0.day) != nil }) else { throw TrackerError.invalidBackup }
    }
}
public enum TrackerError: LocalizedError {
    case invalidBackup
    public var errorDescription: String? { "The tracker data contains an unsupported version or an invalid habit, schedule, or check-in." }
}
