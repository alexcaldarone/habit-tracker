import SwiftUI
import AppKit
import UserNotifications
import UniformTypeIdentifiers
import PropositiCore

@MainActor final class Store: ObservableObject {
    @Published private(set) var model = Tracker()
    @Published private(set) var today = Day(Date())
    @Published var week = Day(Date()).monday
    @Published var showStats = false
    @Published var editor: EditorRoute?
    @Published var error: String?
    @Published var notificationStatus: UNAuthorizationStatus = .notDetermined
    @Published var notificationError: String?
    private var db: Database?
    private var timer: Timer?
    private var planning = false
    private var needsPlan = false
    private var zone = TimeZone.current.identifier
    private var restored: Tracker?
    @Published var confirmingRestore = false
    var available: Bool { db != nil }

    init() {
        do {
            let directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                        appropriateFor: nil, create: true)
            let db = try Database(url: directory.appendingPathComponent("Propositi/tracker.sqlite"))
            model = try db.load(); self.db = db
        } catch { self.error = error.localizedDescription }
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshDay() }
        }
        queueReminders()
    }
    func refreshDay(force: Bool = false) {
        let now = Day(Date()), newZone = TimeZone.current.identifier
        if force || now != today || newZone != zone {
            if week == today.monday { week = now.monday }
            today = now; zone = newZone; queueReminders()
        }
    }
    @discardableResult func update(_ change: (inout Tracker) -> Void) -> Bool {
        guard let db else { error = "The local database is unavailable."; return false }
        var next = model
        change(&next)
        guard next != model else { return true }
        do {
            try db.save(next, replacing: model)
            model = next; queueReminders()
            return true
        } catch {
            self.error = error.localizedDescription
            if let latest = try? db.load() { model = latest; queueReminders() }
            return false
        }
    }
    func toggle(_ habit: Habit, _ day: Day) {
        guard day <= today, habit.due(on: day) != nil else { return }
        let key = Check(habit.id,day)
        update { model in
            if model.checks.contains(key) { model.checks.remove(key) } else { model.checks.insert(key) }
        }
    }
    func apply(_ rule: Rule, to id: UUID?) -> Bool {
        update { model in
            if let id, let index = model.habits.firstIndex(where: { $0.id == id }) {
                model.habits[index].revise(rule)
                let habit = model.habits[index]
                model.checks = model.checks.filter { $0.habit != id || habit.due(on: $0.day) != nil }
            } else { model.habits.append(Habit(rule:rule)) }
        }
    }
    func archive(_ id: UUID) {
        update { model in
            if let i = model.habits.firstIndex(where: { $0.id == id }) {
                // A recorded completion remains part of the day on which it happened.
                model.habits[i].archivedFrom = model.checks.contains(Check(id,today)) ? today.adding(1) : today
            }
        }
    }
    func move(_ id: UUID, by offset: Int, neighbors: [Habit]) {
        guard let start = neighbors.firstIndex(where: { $0.id == id }), neighbors.indices.contains(start + offset) else { return }
        let other = neighbors[start + offset].id
        update { model in
            if let a = model.habits.firstIndex(where: { $0.id == id }), let b = model.habits.firstIndex(where: { $0.id == other }) {
                model.habits.swapAt(a,b)
            }
        }
    }
    func openWeek(_ day: Day) { week = day.monday; showStats = false }
    func exportBackup() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]; panel.nameFieldStringValue = "Propositi-backup.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
            try encoder.encode(model).write(to:url, options:.atomic)
        } catch { self.error = error.localizedDescription }
    }
    func chooseBackup() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.json]; panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let value = try JSONDecoder().decode(Tracker.self, from:Data(contentsOf:url))
            try value.validate(); restored = value; confirmingRestore = true
        } catch { self.error = error.localizedDescription }
    }
    func restoreBackup() { if let restored { update { $0 = restored } }; restored = nil }

    func setReminder(_ value: Reminder) async {
        if value.enabled {
            do {
                let center = UNUserNotificationCenter.current()
                let allowed = try await center.requestAuthorization(options:[.alert,.sound])
                notificationStatus = await center.notificationSettings().authorizationStatus
                guard allowed else { notificationError = "Allow Propositi in System Settings → Notifications to enable reminders."; return }
            } catch { notificationError = error.localizedDescription; return }
        }
        update { model in if let i = model.reminders.firstIndex(where: { $0.part == value.part }) { model.reminders[i] = value } }
    }
    func queueReminders() {
        guard db != nil else { return }
        needsPlan = true
        guard !planning else { return }
        planning = true
        Task {
            let center = UNUserNotificationCenter.current()
            repeat {
                needsPlan = false
                notificationStatus = await center.notificationSettings().authorizationStatus
                let enabled = notificationStatus == .authorized || notificationStatus == .provisional
                let planned = enabled ? ReminderPlan.pending(model:model,now:Date()) : []
                let requests = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix("propositi.") }
                let want = Set(planned.map(\.id))
                center.removePendingNotificationRequests(withIdentifiers: requests.map(\.identifier).filter { !want.contains($0) })
                let existing = Dictionary(uniqueKeysWithValues: requests.map { ($0.identifier,$0) })
                var failure: String?
                for item in planned {
                    let trigger = existing[item.id]?.trigger as? UNCalendarNotificationTrigger
                    if trigger?.nextTriggerDate() == item.date && existing[item.id]?.content.body == item.body { continue }
                    let content = UNMutableNotificationContent()
                    content.title = item.title; content.body = item.body; content.sound = .default
                    let components = Calendar.current.dateComponents(in: TimeZone.current, from:item.date)
                    var match = DateComponents()
                    match.calendar = components.calendar; match.timeZone = components.timeZone
                    match.year = components.year; match.month = components.month; match.day = components.day
                    match.hour = components.hour; match.minute = components.minute
                    let request = UNNotificationRequest(identifier:item.id,content:content,trigger:UNCalendarNotificationTrigger(dateMatching:match,repeats:false))
                    do { try await center.add(request) } catch { failure = error.localizedDescription; break }
                }
                notificationError = failure
            } while needsPlan
            planning = false
        }
    }
}
struct EditorRoute: Identifiable {
    let id = UUID()
    var habit: Habit?
}
