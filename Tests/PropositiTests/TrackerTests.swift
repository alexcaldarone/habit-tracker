import Foundation
import Testing
@testable import PropositiCore

private let monday = Day(20794).monday
private func habit(_ schedule: Schedule, name: String = "Practice piano", skill: String = "Music", part: Daypart = .evening) -> Habit {
    Habit(rule:Rule(effective:schedule.start,name:name,skill:skill,part:part,schedule:schedule))
}
private func makeModel(_ habits: [Habit]) -> Tracker { var model = Tracker(); model.habits = habits; return model }

@Test func dailyWeekdaysAndWeekends() {
    for mask in [Set(0..<7),Set(0..<5),Set([5,6])] {
        let rule = Schedule(start:monday,days:mask)
        for delta in 0..<21 { #expect(rule.includes(monday.adding(delta)) == mask.contains(delta%7)) }
        #expect(!rule.includes(monday.adding(-1)))
    }
}
@Test func twiceWeeklyAlternatingFromMidweekWithInclusiveEnd() {
    let s = Schedule(start:monday.adding(2),end:monday.adding(17),days:[1,3],interval:2)
    let due = (0..<28).filter { s.includes(monday.adding($0)) }
    #expect(due == [3,15,17])
}
@Test func civilDateSurvivesDSTAndYearRollover() {
    let zone = TimeZone(identifier:"Europe/Zurich")!
    let iso = ISO8601DateFormatter()
    let march = Day(iso.date(from:"2026-03-28T12:00:00Z")!,zone:zone)
    let after = march.adding(1)
    #expect(after.date(zone:zone).timeIntervalSince(march.date(zone:zone)) == 23*3600)
    #expect(Day(after.date(zone:zone),zone:zone) == after)
    let dec = Day(iso.date(from:"2026-12-31T23:30:00Z")!,zone:zone)
    #expect(dec.parts.year == 2027)
    #expect(dec.monday.parts.year == 2026)
}
@Test func inProgressDayAndOffDaysPreserveStreak() {
    let h = habit(Schedule(start:monday,days:[1,3])), tue = monday.adding(1), thu = monday.adding(3)
    var model = makeModel([h]); model.checks.insert(Check(h.id,tue))
    #expect(model.streak(through:thu).current == 1)
    #expect(model.streak(through:thu.adding(1)).current == 0)
    model.checks.insert(Check(h.id,thu))
    #expect(model.streak(through:monday.adding(7)).current == 2)
    #expect(model.streak(through:monday.adding(7)).best == 2)
}
@Test func skillAndOverallRequireAllDue() {
    let a = habit(Schedule(start:monday)), b = habit(Schedule(start:monday),name:"Scales")
    let c = habit(Schedule(start:monday),name:"Walk",skill:"Movement")
    var model = makeModel([a,b,c]); model.checks = [Check(a.id,monday),Check(c.id,monday)]
    #expect(model.streak(through:monday,habit:a.id).current == 1)
    #expect(model.streak(through:monday,skill:"Music").current == 0)
    #expect(model.streak(through:monday,skill:"Movement").current == 1)
    #expect(model.streak(through:monday).current == 0)
    model.checks.insert(Check(b.id,monday))
    #expect(model.score(on:monday).level == 4)
    #expect(model.streak(through:monday).current == 1)
}
@Test func effectiveEditsAndArchivePreserveHistory() throws {
    var h = habit(Schedule(start:monday))
    var rule = h.latest; rule.effective = monday.adding(2); rule.skill = "Listening"; rule.schedule.days = [2,4]
    h.revise(rule); h.archivedFrom = monday.adding(5)
    var model = makeModel([h]); model.checks = [Check(h.id,monday),Check(h.id,monday.adding(2))]
    try model.validate()
    #expect(model.score(on:monday,skill:"Music").done == 1)
    #expect(model.score(on:monday.adding(2),skill:"Listening").done == 1)
    #expect(h.due(on:monday.adding(3)) == nil)
    #expect(h.due(on:monday.adding(9)) == nil)
}
@Test func databaseRoundTripConflictAndBackupValidation() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at:dir) }
    let url = dir.appendingPathComponent("tracker.sqlite")
    let a = try Database(url:url), b = try Database(url:url)
    let old = try a.load(), stale = try b.load()
    let h = habit(Schedule(start:monday,days:[0,3],interval:3))
    var new = makeModel([h]); new.checks.insert(Check(h.id,monday)); new.reminders[2].enabled = true
    try a.save(new,replacing:old)
    #expect(throws:StorageError.self) { try b.save(Tracker(),replacing:stale) }
    let disk = try Database(url:url).load()
    #expect(disk == new)
    let copied = try JSONDecoder().decode(Tracker.self,from:JSONEncoder().encode(disk))
    try copied.validate(); #expect(copied == new)
    var invalid = copied; invalid.checks.insert(Check(UUID(),monday))
    #expect(throws:TrackerError.self) { try a.save(invalid,replacing:new) }
    #expect(try a.load() == new)
    var restored = Tracker()
    restored.habits = [habit(Schedule(start:monday.adding(1)))]
    try b.save(restored,replacing:b.load()); #expect(try a.load() == restored)
}
@Test func endBeforeStartAndInvalidDaysRejected() {
    for s in [Schedule(start:monday,end:monday.adding(-1)),Schedule(start:monday,days:[]),
              Schedule(start:monday,days:[7]),Schedule(start:monday,interval:0)] {
        #expect(throws:TrackerError.self) { try makeModel([habit(s)]).validate() }
    }
}
@Test func remindersRespectScheduleCompletionAndLocalClock() {
    let zone = TimeZone(identifier:"Europe/Zurich")!
    let now = ISO8601DateFormatter().date(from:"2026-03-26T08:00:00Z")!, today = Day(now,zone:zone)
    let h = habit(Schedule(start:today,days:[3,6]))
    var model = makeModel([h]); model.reminders[2] = Reminder(.evening,minute:18*60+15,enabled:true)
    model.checks.insert(Check(h.id,today))
    let requests = ReminderPlan.pending(model:model,now:now,zone:zone)
    #expect(requests.count == 5)
    #expect(requests.allSatisfy { Day($0.date,zone:zone) > today })
    var cal = Calendar(identifier:.gregorian); cal.timeZone = zone
    #expect(requests.allSatisfy { cal.component(.hour,from:$0.date) == 18 && cal.component(.minute,from:$0.date) == 15 })
    #expect(Day(requests[0].date,zone:zone).weekday == 6)
    model.reminders[2].enabled = false
    #expect(ReminderPlan.pending(model:model,now:now,zone:zone).isEmpty)
}
@Test func reminderPlanFitsThreeDaypartsAndCombinesNames() {
    let now = ISO8601DateFormatter().date(from:"2026-12-08T01:00:00Z")!, zone = TimeZone.gmt
    let day = Day(now,zone:zone), s = Schedule(start:day)
    let habits = Daypart.allCases.map { habit(s,name:$0.rawValue,part:$0) } + [habit(s,name:"Read",part:.evening)]
    var model = makeModel(habits); model.reminders = Daypart.allCases.map { Reminder($0,enabled:true) }
    let plan = ReminderPlan.pending(model:model,now:now,zone:zone)
    #expect(plan.count == 63)
    #expect(Set(plan.map(\.id)).count == 63)
    #expect(plan.first { $0.part == .evening }?.names == ["Evening","Read"])
}
