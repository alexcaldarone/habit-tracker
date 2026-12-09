import SwiftUI
import PropositiCore

private func completionSummary(for day: Day, score: Score) -> String {
    let count = score.done == 1 ? "1 habit completed" : "\(score.done) habits completed"
    let schedule = score.due == 0 ? "nothing scheduled" : "\(score.due) scheduled"
    return "\(displayDate(day)) · \(count) · \(schedule)"
}

struct ActivityCalendar: View {
    @EnvironmentObject var store: Store
    var compact = false
    var hoveredDay: Binding<Day?> = .constant(nil)
    var picked: (Day) -> Void
    var body: some View {
        let start = compact ? store.today.monday.adding(-21) : store.today.adding(-364).monday
        let columns = (store.today.monday.raw - start.raw) / 7 + 1
        let side: CGFloat = compact ? 8 : 10
        let gap: CGFloat = compact ? 2 : 3
        HStack(alignment:.bottom,spacing:5) {
            if !compact {
                VStack(spacing:gap) {
                    ForEach(0..<7,id:\.self) { i in Text([0,2,4].contains(i) ? Day.labels[i] : "").font(.system(size:9)).frame(height:side) }
                }.foregroundStyle(Ink.muted)
            }
            HStack(alignment:.bottom,spacing:gap) {
                ForEach(0..<columns,id:\.self) { index in
                    let monday = start.adding(index*7)
                    VStack(alignment:.leading,spacing:gap) {
                        if !compact {
                            Color.clear.frame(width:side,height:13).overlay(alignment:.leading) {
                                if monday.parts.day! <= 7 && index < columns-2 {
                                    Text(monday.date().formatted(.dateTime.month(.abbreviated))).font(.system(size:9)).foregroundStyle(Ink.muted).fixedSize()
                                }
                            }
                        }
                        ForEach(0..<7,id:\.self) { weekday in
                            let day = monday.adding(weekday), score = store.model.score(on:day)
                            let active = day <= store.today && (compact || day >= store.today.adding(-364))
                            let label = active ? completionSummary(for:day,score:score) : displayDate(day)
                            Button { picked(day) } label: {
                                RoundedRectangle(cornerRadius:2).fill(active ? Ink.levels[score.level] : Ink.canvas)
                                    .overlay { if !active { RoundedRectangle(cornerRadius:2).strokeBorder(Ink.line,style:StrokeStyle(lineWidth:1,dash:[1,1])) } }
                                    .frame(width:side,height:side)
                            }.buttonStyle(.plain).disabled(!active).help(label).accessibilityLabel(label)
                            .onHover { inside in
                                if inside && active { hoveredDay.wrappedValue = day }
                                else if hoveredDay.wrappedValue == day { hoveredDay.wrappedValue = nil }
                            }
                        }
                    }
                }
            }
        }
    }
}
struct Statistics: View {
    @EnvironmentObject var store: Store
    @State private var expanded = false
    @State private var hoveredDay: Day?
    var body: some View {
        let today = store.today, model = store.model
        let days = (today.monday.raw...today.raw).map { Day($0) }
        let s = model.streak(through:today)
        let totals = days.map { model.score(on:$0) }
        let due = totals.reduce(0){$0+$1.due}, done = totals.reduce(0){$0+$1.done}
        let eligible = model.habits.filter { habit in days.contains { habit.due(on:$0) != nil } }
        let kept = eligible.filter { habit in days.allSatisfy { habit.due(on:$0) == nil || model.checks.contains(Check(habit.id,$0)) } }
        let skills = Set(model.habits.flatMap { $0.rules.filter { $0.effective <= today }.map(\.skill) }).sorted()
        return VStack(alignment:.leading,spacing:17) {
            VStack(alignment:.leading,spacing:4) {
                Text("THROUGH " + displayDate(today).uppercased()).trackedLabel()
                Text("Your progress").font(.system(size:28,weight:.semibold))
            }
            HStack(alignment:.top) {
                metric("\(s.current) days","Overall streak · best \(s.best)")
                metric("\(kept.count) / \(eligible.count)","Habits fully kept this week")
                metric(due == 0 ? "—" : "\(Int((100*Double(done)/Double(due)).rounded()))%","\(done) of \(due) checks this week")
            }.padding(14).background(Ink.subtle).panelFrame()
            HStack { Text("Daily completion").font(.headline); Spacer(); Text("Past 365 days").foregroundStyle(Ink.muted) }
            ScrollView(.horizontal) { ActivityCalendar(hoveredDay:$hoveredDay,picked:{ store.openWeek($0) }).padding(.vertical,2) }
            HStack(spacing:4) {
                if let day = hoveredDay {
                    Text(completionSummary(for:day,score:model.score(on:day)))
                        .foregroundStyle(Ink.text)
                }
                Spacer(); Text("Fewer")
                ForEach(0..<5,id:\.self) { i in RoundedRectangle(cornerRadius:2).fill(Ink.levels[i]).frame(width:10,height:10) }
                Text("All")
            }.font(.caption).foregroundStyle(Ink.muted)
            HStack { Text("Skill streaks").font(.headline); Spacer(); Text("Scheduled days").font(.caption).foregroundStyle(Ink.muted) }
            if skills.isEmpty { Text("Add a habit with a skill to start tracking a streak.").foregroundStyle(Ink.muted) }
            VStack(spacing:0) { ForEach(skills,id:\.self) { skill in streakRow(skill,model.streak(through:today,skill:skill)) } }
            DisclosureGroup("Habit streaks",isExpanded:$expanded) {
                VStack(spacing:0) { ForEach(model.habits) { habit in streakRow(habit.latest.name,model.streak(through:today,habit:habit.id)) } }
            }.font(.headline)
        }
    }
    func metric(_ value: String,_ title: String) -> some View {
        VStack(alignment:.leading,spacing:3) { Text(value).font(.system(size:25,weight:.semibold)); Text(title).font(.caption).foregroundStyle(Ink.muted) }
            .frame(maxWidth:.infinity,alignment:.leading)
    }
    func streakRow(_ name: String,_ streak: Streak) -> some View {
        VStack(spacing:0) {
            HStack { Text(name); Spacer(); Text("\(streak.current) current · \(streak.best) best").foregroundStyle(Ink.muted) }.padding(.vertical,7)
            Divider()
        }.font(.body)
    }
}
