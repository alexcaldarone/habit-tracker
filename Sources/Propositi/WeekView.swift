import SwiftUI
import PropositiCore

struct WeekView: View {
    @EnvironmentObject private var store: Store
    @FocusState private var focus: Check?
    @State private var archiveTarget: Habit?
    var days: [Day] { (0..<7).map { store.week.adding($0) } }
    func visibleRule(_ habit: Habit) -> Rule? {
        days.reversed().compactMap { habit.due(on:$0) }.first
    }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(alignment:.center) {
                VStack(alignment:.leading,spacing:4) {
                    Text("WEEKLY PLANNER · " + String(store.week.adding(3).parts.year!)).trackedLabel()
                    Text(rangeTitle(store.week)).font(.system(size:28,weight:.semibold))
                }
                Spacer()
                HStack(spacing:4) {
                    Button { store.week = store.week.adding(-7) } label: { Image(systemName:"chevron.left") }.accessibilityLabel("Previous week")
                    Button("This week") { store.openWeek(store.today) }
                    Button { store.week = store.week.adding(7) } label: { Image(systemName:"chevron.right") }.accessibilityLabel("Next week")
                }.buttonStyle(ActionStyle())
            }
            grid
            footer
            Spacer(minLength:0)
        }
        .confirmationDialog("Archive this habit?",isPresented:Binding(get:{archiveTarget != nil},set:{if !$0 { archiveTarget = nil }}),
                            presenting:archiveTarget) { habit in
            Button("Archive habit",role:.destructive) { store.archive(habit.id) }
        } message: { habit in Text("Earlier check-ins for “\(habit.latest.name)” will stay in your history.") }
    }
    var grid: some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                Text("Habit").font(.caption.weight(.semibold)).padding(.leading,12).frame(maxWidth:.infinity,alignment:.leading)
                ForEach(days) { day in
                    VStack(spacing:1) {
                        Text(Day.labels[day.weekday]).font(.caption)
                        Text(String(day.parts.day!)).font(.headline)
                    }.foregroundStyle(day == store.today ? Ink.blue : Ink.text)
                    .frame(width:column,height:43)
                    .overlay(alignment:.bottom) { if day == store.today { Rectangle().fill(Ink.blue).frame(height:2) } }
                }
            }.background(Ink.subtle)
            if !store.model.habits.contains(where:{ visibleRule($0) != nil }) {
                VStack(spacing:9) {
                    Image(systemName:"square.grid.3x3").font(.title2).foregroundStyle(Ink.muted)
                    Text(store.model.habits.isEmpty ? "Create your first habit" : "No habits scheduled this week").font(.headline)
                    if store.model.habits.isEmpty { Text("Choose the days you want to see a checkbox.").foregroundStyle(Ink.muted) }
                    Button("New habit") { store.editor = EditorRoute() }.buttonStyle(ActionStyle(primary:true))
                }.padding(24)
            }
            ForEach(Daypart.allCases) { part in
                let habits = store.model.habits.filter { visibleRule($0)?.part == part }
                if !habits.isEmpty {
                    Text(part.rawValue.uppercased()).trackedLabel().frame(maxWidth:.infinity,alignment:.leading)
                        .padding(.horizontal,12).padding(.vertical,5).background(Ink.subtle)
                        .overlay(alignment:.top) { Divider() }
                    ForEach(habits) { habit in
                        HStack(spacing:0) {
                            HStack(spacing:6) {
                                Text(visibleRule(habit)?.name ?? habit.latest.name).lineLimit(2)
                                Spacer(minLength:2)
                                Menu {
                                    Button("Edit habit…") { store.editor = EditorRoute(habit:habit) }.disabled(habit.archivedFrom != nil)
                                    Button("Move up") { store.move(habit.id,by:-1,neighbors:habits) }.disabled(habits.first?.id == habit.id)
                                    Button("Move down") { store.move(habit.id,by:1,neighbors:habits) }.disabled(habits.last?.id == habit.id)
                                    Divider()
                                    Button("Archive…",role:.destructive) { archiveTarget = habit }.disabled(habit.archivedFrom != nil)
                                } label: { Image(systemName:"ellipsis") }
                                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("Options for \(habit.latest.name)")
                            }.padding(.horizontal,12).frame(maxWidth:.infinity,alignment:.leading)
                            ForEach(days) { day in cell(habit,day).frame(width:column,height:36).background(day == store.today ? Ink.subtle : Ink.canvas) }
                        }.overlay(alignment:.top) { Divider() }
                    }
                }
            }
        }.panelFrame()
    }
    @Environment(\.gridColumnWidth) private var column
    @ViewBuilder func cell(_ habit: Habit,_ day: Day) -> some View {
        if let rule = habit.due(on:day) {
            let key = Check(habit.id,day), checked = store.model.checks.contains(key)
            Button { store.toggle(habit,day) } label: {
                Image(systemName:checked ? "checkmark.square.fill" : "square")
                    .font(.system(size:17)).foregroundStyle(checked ? Ink.green : day > store.today ? Ink.border : Ink.muted)
                    .frame(maxWidth:.infinity,maxHeight:.infinity).contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(day > store.today).focusable(day <= store.today)
                .focused($focus,equals:key).onMoveCommand { moveFocus($0,from:key) }
                .accessibilityLabel("\(rule.name), \(displayDate(day))").accessibilityValue(checked ? "Checked" : "Unchecked")
                .help("\(rule.name) · \(rule.schedule.summary)")
        } else { Text("—").foregroundStyle(Ink.muted).accessibilityLabel("Unscheduled") }
    }
    func moveFocus(_ direction: MoveCommandDirection,from key: Check) {
        let rows = Daypart.allCases.flatMap { part in store.model.habits.filter { visibleRule($0)?.part == part } }
        guard var row = rows.firstIndex(where:{$0.id == key.habit}) else { return }
        var col = key.day.weekday
        while true {
            switch direction { case .up: row -= 1; case .down: row += 1; case .left: col -= 1; case .right: col += 1; default: return }
            guard rows.indices.contains(row), days.indices.contains(col) else { return }
            if rows[row].due(on:days[col]) != nil && days[col] <= store.today { focus = Check(rows[row].id,days[col]); return }
        }
    }
    var footer: some View {
        let scores = days.filter { $0 <= store.today }.map { store.model.score(on:$0) }
        let n = scores.reduce(0){$0+$1.due}, c = scores.reduce(0){$0+$1.done}
        return HStack {
            ProgressView(value:Double(c),total:Double(max(1,n))).tint(Ink.green).frame(width:75)
            Text(n == 0 ? "No checks due yet" : "\(c) / \(n) checks " + (store.week == store.today.monday ? "through today" : "this week"))
            Spacer(); Text("Today · " + displayDate(store.today))
        }.font(.caption).foregroundStyle(Ink.muted)
    }
}
private struct ColumnWidth: EnvironmentKey { static let defaultValue: CGFloat = 53 }
extension EnvironmentValues {
    var gridColumnWidth: CGFloat { get { self[ColumnWidth.self] } set { self[ColumnWidth.self] = newValue } }
}
