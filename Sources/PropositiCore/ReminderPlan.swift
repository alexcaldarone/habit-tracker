import Foundation

public struct PlannedReminder: Equatable {
    public let id: String
    public let date: Date
    public let part: Daypart
    public let names: [String]
    public var title: String { "\(part.rawValue) habits" }
    public var body: String { names.joined(separator: " · ") }
}
public enum ReminderPlan {
    /// Up to 63 grouped notifications. Advance the window at launch, wake, midnight and after edits.
    public static func pending(model: Tracker, now: Date, zone: TimeZone = .current) -> [PlannedReminder] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let today = Day(now, zone: zone)
        var result: [PlannedReminder] = []
        for offset in 0..<21 {
            let day = today.adding(offset)
            for reminder in model.reminders where reminder.enabled {
                let names = model.habits.compactMap { habit -> String? in
                    guard let rule = habit.due(on: day), rule.part == reminder.part,
                          !model.checks.contains(Check(habit.id,day)) else { return nil }
                    return rule.name
                }
                guard !names.isEmpty, let fire = calendar.date(bySettingHour: reminder.minute/60, minute: reminder.minute%60,
                    second: 0, of: day.date(zone: zone), matchingPolicy: .nextTime, repeatedTimePolicy: .first),
                    Day(fire, zone: zone) == day, fire > now else { continue }
                result.append(PlannedReminder(id:"propositi.\(day.raw).\(reminder.part.rawValue)", date:fire, part:reminder.part, names:names))
            }
        }
        return result.sorted { $0.date < $1.date }
    }
}
