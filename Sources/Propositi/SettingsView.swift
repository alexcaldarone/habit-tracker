import SwiftUI
import UserNotifications
import PropositiCore

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var busy = false
    var body: some View {
        VStack(alignment:.leading,spacing:15) {
            Label("Reminders",systemImage:"bell").font(.title2.bold())
            Text("Get a notification when habits in a time of day are still open. Times follow your Mac’s time zone.")
                .foregroundStyle(Ink.muted).fixedSize(horizontal:false,vertical:true)
            ForEach(store.model.reminders,id:\.part) { reminder in
                HStack {
                    Toggle(reminder.part.rawValue,isOn:Binding(get:{reminder.enabled},set:{ flag in
                        var value = reminder; value.enabled = flag; save(value)
                    })).toggleStyle(.switch)
                    Spacer()
                    DatePicker("Time",selection:Binding(get:{
                        Calendar.current.date(bySettingHour:reminder.minute/60,minute:reminder.minute%60,second:0,of:Date()) ?? Date()
                    },set:{ date in
                        let parts = Calendar.current.dateComponents([.hour,.minute],from:date)
                        var value = reminder; value.minute = parts.hour!*60 + parts.minute!; save(value)
                    }),displayedComponents:.hourAndMinute).labelsHidden()
                }.disabled(busy)
            }
            if store.notificationStatus == .denied {
                Text("Notifications are turned off for Propositi.").foregroundStyle(Ink.red)
                Button("Open Notification Settings") {
                    if let url = URL(string:"x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
                }
            }
            if let message = store.notificationError { Text(message).font(.caption).foregroundStyle(Ink.red) }
            Divider()
            Text("Backup").font(.headline)
            Text("Export or restore your habits, schedules, check-ins, and reminder times.").foregroundStyle(Ink.muted)
            HStack {
                Button("Export backup…") { store.exportBackup() }
                Button("Restore backup…") { store.chooseBackup() }
            }.buttonStyle(ActionStyle()).disabled(!store.available)
        }.padding(22).frame(width:445).background(Ink.canvas).foregroundStyle(Ink.text).preferredColorScheme(.light)
        .onAppear { store.refreshDay(force:true) }
        .confirmationDialog("Replace your tracker with this backup?",isPresented:$store.confirmingRestore) {
            Button("Restore backup",role:.destructive) { store.restoreBackup() }
            Button("Cancel",role:.cancel) {}
        } message: { Text("This replaces all habits, check-ins and reminder settings on this Mac.") }
        .alert("Propositi",isPresented:Binding(get:{store.error != nil},set:{if !$0 { store.error = nil }})) {
            Button("OK") { store.error = nil }
        } message: { Text(store.error ?? "") }
    }
    func save(_ value: Reminder) {
        busy = true
        Task { await store.setReminder(value); busy = false }
    }
}

struct ManageHabits: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let edit: (Habit) -> Void
    @State private var archive: Habit?
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Manage habits").font(.title2.bold())
            List(store.model.habits) { habit in
                HStack {
                    VStack(alignment:.leading) {
                        Text(habit.latest.name)
                        Text(habit.archivedFrom != nil ? "Archived" : habit.latest.schedule.summary + " · from " + displayDate(habit.latest.schedule.start)).font(.caption).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    if habit.archivedFrom == nil {
                        Button("Edit") { edit(habit) }
                        Button("Archive") { archive = habit }
                    }
                }
            }
            HStack { Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) }
        }.padding().frame(width:460,height:330).preferredColorScheme(.light)
        .confirmationDialog("Archive this habit?",isPresented:Binding(get:{archive != nil},set:{if !$0 { archive = nil }}),presenting:archive) { habit in
            Button("Archive habit",role:.destructive) { store.archive(habit.id) }
        } message: { habit in Text("Earlier check-ins for “\(habit.latest.name)” will stay in your history.") }
    }
}
