import SwiftUI
import PropositiCore

private enum Preset: String, CaseIterable {
    case daily = "Every day", everyOtherDay = "Every other day"
    case weekdays = "Weekdays", weekends = "Weekends", twice = "Twice a week", custom = "Custom days"
    var days: Set<Int> {
        switch self {
        case .daily, .everyOtherDay: return Set(0..<7)
        case .weekdays: return Set(0..<5)
        case .weekends: return [5,6]
        case .twice: return [1,3]
        case .custom: return []
        }
    }
    static func infer(_ schedule: Schedule) -> Self {
        if schedule.everyOtherDay { return .everyOtherDay }
        let days = schedule.days
        if days == Self.daily.days { return .daily }
        if days == Self.weekdays.days { return .weekdays }
        if days == Self.weekends.days { return .weekends }
        return days.count == 2 ? .twice : .custom
    }
}
struct HabitEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let route: EditorRoute
    let today: Day
    let onSave: (() -> Void)?
    let onCancel: (() -> Void)?
    @State private var name: String
    @State private var skill: String
    @State private var part: Daypart
    @State private var preset: Preset
    @State private var days: Set<Int>
    @State private var interval: Int
    @State private var start: Date
    @State private var end: Date
    @State private var hasEnd: Bool
    @FocusState private var nameFocused: Bool

    init(route: EditorRoute, today: Day, onSave: (() -> Void)? = nil, onCancel: (() -> Void)? = nil) {
        self.route = route; self.today = today; self.onSave = onSave; self.onCancel = onCancel
        let rule = route.habit?.latest
        let schedule = rule?.schedule ?? Schedule(start:today)
        _name = State(initialValue:rule?.name ?? ""); _skill = State(initialValue:rule?.skill ?? "")
        _part = State(initialValue:rule?.part ?? .morning); _preset = State(initialValue:Preset.infer(schedule))
        _days = State(initialValue:schedule.days); _interval = State(initialValue:schedule.interval)
        _start = State(initialValue:schedule.start.date()); _end = State(initialValue:(schedule.end ?? max(schedule.start,today).adding(30)).date())
        _hasEnd = State(initialValue:schedule.end != nil)
    }
    var schedule: Schedule {
        let last = hasEnd ? Day(end) : nil
        if preset == .everyOtherDay {
            return Schedule(start:Day(start), end:last, everyOtherDay:true)
        }
        return Schedule(start:Day(start), end:last, days:days, interval:interval)
    }
    var nextDates: [Day] {
        let first = max(Day(start),today), s = schedule
        return (0..<(12*7*3)).lazy.map { first.adding($0) }.filter { s.includes($0) }.prefix(3).map { $0 }
    }
    var selectionValid: Bool { !days.isEmpty && (preset != .twice || days.count == 2) }
    var possible: Bool {
        let rule = schedule
        guard rule.end != nil else { return true }
        let first = route.habit == nil ? rule.start : max(rule.start,today)
        return (0..<(rule.interval * 7)).contains { rule.includes(first.adding($0)) }
    }
    var canSave: Bool { !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && selectionValid && possible && store.available }
    var body: some View {
        VStack(alignment:.leading,spacing:15) {
            Text(route.habit == nil ? "New habit" : "Edit habit").font(.title2.bold())
            field("Habit name") { TextField("e.g. Read 10 pages",text:$name).focused($nameFocused) }
            HStack(alignment:.top,spacing:14) {
                field("Time of day") { Picker("Time of day",selection:$part) { ForEach(Daypart.allCases) { Text($0.rawValue).tag($0) } }.labelsHidden() }
                field("Skill") { TextField("e.g. Learning",text:$skill) }
            }
            Divider()
            HStack {
                Text("Schedule").font(.headline)
                Spacer()
                Picker("Frequency",selection:$preset) {
                    ForEach(Preset.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().fixedSize()
                .onChange(of:preset) { _, value in if value != .custom { days = value.days } }
            }
            if preset == .custom || preset == .twice {
                HStack(spacing:5) { ForEach(0..<7,id:\.self) { index in
                    Button(Day.labels[index]) { if days.contains(index) { days.remove(index) } else { days.insert(index) } }
                        .buttonStyle(.plain).frame(maxWidth:.infinity).padding(.vertical,7)
                        .foregroundStyle(days.contains(index) ? Color.white : Ink.text)
                        .background(days.contains(index) ? Ink.blue : Ink.inset,in:RoundedRectangle(cornerRadius:5))
                        .accessibilityValue(days.contains(index) ? "Selected" : "Unselected")
                } }
                if !selectionValid {
                    Text(preset == .twice ? "Select exactly two days." : "Select at least one day.").font(.caption).foregroundStyle(Ink.muted)
                }
            }
            if preset != .everyOtherDay {
                Stepper(value:$interval,in:1...12) { Text(interval == 1 ? "Repeat every week" : "Repeat every \(interval) weeks") }
            }
            HStack {
                DatePicker("Starts",selection:$start,in:Day(-25567).date()...Day(109572).date(),displayedComponents:.date)
                Spacer()
                Toggle("End date",isOn:$hasEnd)
                if hasEnd { DatePicker("Ends",selection:$end,in:start...Day(109572).date(),displayedComponents:.date).labelsHidden() }
            }.onChange(of:start) { _,new in if end < new { end = new } }
            VStack(alignment:.leading,spacing:4) {
                Text("UPCOMING").trackedLabel()
                Text(!selectionValid ? "Choose your days above." : nextDates.isEmpty ? "No upcoming dates." :
                        nextDates.map { $0.date().formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) }.joined(separator:"    ·    "))
                    .font(.callout)
                if route.habit != nil { Text("Edits take effect today and preserve earlier weeks.").font(.caption).foregroundStyle(Ink.muted) }
            }.frame(maxWidth:.infinity,alignment:.leading).padding(10).background(Ink.subtle,in:RoundedRectangle(cornerRadius:6))
            if let error = store.error { Text(error).font(.caption).foregroundStyle(Ink.red) }
            HStack {
                Spacer()
                Button("Cancel") { if let onCancel { onCancel() } else { dismiss() } }.keyboardShortcut(.cancelAction)
                Button(route.habit == nil ? "Add habit" : "Save changes", action:save)
                    .buttonStyle(ActionStyle(primary:true)).keyboardShortcut(.defaultAction).disabled(!canSave).opacity(canSave ? 1 : 0.5)
            }
        }.padding(22).frame(width:465).background(Ink.canvas).foregroundStyle(Ink.text)
        .preferredColorScheme(.light).onAppear { nameFocused = true }
    }
    func field<V: View>(_ title: String, @ViewBuilder content: () -> V) -> some View {
        VStack(alignment:.leading,spacing:5) { Text(title).font(.caption.weight(.semibold)); content().textFieldStyle(.roundedBorder) }
        .frame(maxWidth:.infinity,alignment:.leading)
    }
    func save() {
        guard canSave else { return }
        let effective = route.habit == nil ? Day(start) : today
        let category = skill.trimmingCharacters(in:.whitespacesAndNewlines)
        let rule = Rule(effective:effective,name:name.trimmingCharacters(in:.whitespacesAndNewlines),skill:category.isEmpty ? "General" : category,part:part,schedule:schedule)
        if store.apply(rule,to:route.habit?.id) { if let onSave { onSave() } else { dismiss() } }
    }
}
