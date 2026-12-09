import SwiftUI
import UserNotifications
import AppKit
import PropositiCore

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    var openToday: (() -> Void)?
    var pendingOpen = false
    func applicationWillFinishLaunching(_ notification: Notification) {
        // Native controls should use the same light appearance as the app's fixed palette.
        NSApp.appearance = NSAppearance(named: .aqua)
        UNUserNotificationCenter.current().delegate = self
    }
    func applicationDidFinishLaunching(_ notification: Notification) { NSApp.setActivationPolicy(.regular) }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner,.sound])
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        DispatchQueue.main.async { if let open = self.openToday { open() } else { self.pendingOpen = true }; completionHandler() }
    }
}
@main struct PropositiApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = Store()
    var body: some Scene {
        Window("Propositi",id:"tracker") {
            MainWindow(delegate:delegate).environmentObject(store).preferredColorScheme(.light)
        }.defaultSize(width:850,height:650)
        .commands {
            CommandGroup(replacing:.newItem) { NewHabitCommand(store:store) }
        }
        MenuBarExtra("Propositi",systemImage:"square.grid.2x2.fill") {
            MenuPanel().environmentObject(store).preferredColorScheme(.light)
        }.menuBarExtraStyle(.window)
        Settings { SettingsView().environmentObject(store) }
    }
}
struct NewHabitCommand: View {
    @ObservedObject var store: Store
    @Environment(\.openWindow) var openWindow
    var body: some View {
        Button("New Habit…") {
            openWindow(id:"tracker"); NSApp.activate(ignoringOtherApps:true); store.editor = EditorRoute()
        }.keyboardShortcut("n").disabled(!store.available)
    }
}
struct MainWindow: View {
    @EnvironmentObject var store: Store
    @Environment(\.openWindow) var openWindow
    let delegate: AppDelegate
    @FocusState private var focusedCheck: Check?
    @State private var manage = false
    @State private var editAfterManage: Habit?
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Brand(); Spacer()
                SettingsLink { Image(systemName:"bell").frame(width:22,height:22) }.help("Reminders and backups").accessibilityLabel("Reminders and backups")
                Button { manage = true } label: { Image(systemName:"list.bullet").frame(width:22,height:22) }.help("Manage habits").accessibilityLabel("Manage habits")
            }.buttonStyle(.plain).padding(.horizontal,20).padding(.vertical,8).background(Ink.subtle)
            Divider()
            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment:.leading,spacing:19) {
                        HStack {
                            HStack(spacing:0) { tab("Week",false); Divider().frame(height:26); tab("Stats",true) }.background(Ink.subtle).panelFrame()
                            Spacer()
                            Button { store.editor = EditorRoute() } label: { Label("New habit",systemImage:"plus") }
                                .buttonStyle(ActionStyle(primary:true)).disabled(!store.available)
                        }
                        if store.showStats { Statistics() }
                        else { WeekView(focus:$focusedCheck).environment(\.gridColumnWidth,max(45,min(100,(geometry.size.width - 54)*0.091))) }
                    }.padding(22).frame(maxWidth:.infinity,alignment:.topLeading)
                }
            }
        }.frame(minWidth:660,minHeight:400).background(Ink.canvas).foregroundStyle(Ink.text).tint(Ink.blue)
        .contentShape(Rectangle())
        .onTapGesture { focusedCheck = nil }
        .onAppear {
            delegate.openToday = { store.openWeek(store.today); openWindow(id:"tracker"); NSApp.activate(ignoringOtherApps:true) }
            if delegate.pendingOpen { delegate.pendingOpen = false; delegate.openToday?() }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didWakeNotification)) { _ in store.refreshDay(force:true) }
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in store.refreshDay(force:true) }
        .sheet(item:$store.editor) { route in HabitEditor(route:route,today:store.today).environmentObject(store) }
        .sheet(isPresented:$manage,onDismiss:{
            if let habit = editAfterManage { editAfterManage = nil; store.editor = EditorRoute(habit:habit) }
        }) { ManageHabits { habit in editAfterManage = habit; manage = false }.environmentObject(store) }
        .alert("Propositi",isPresented:Binding(get:{store.error != nil && store.editor == nil},set:{if !$0 { store.error = nil }})) {
            Button("OK") { store.error = nil }
        } message: { Text(store.error ?? "") }
    }
    func tab(_ title: String,_ stats: Bool) -> some View {
        Button { store.showStats = stats } label: {
            Text(title).fontWeight(store.showStats == stats ? .semibold : .regular).padding(.horizontal,16).padding(.vertical,6)
                .background(store.showStats == stats ? Ink.canvas : Ink.subtle)
                .overlay(alignment:.bottom) { if store.showStats == stats { Rectangle().fill(Ink.blue).frame(height:2) } }
        }.buttonStyle(.plain).accessibilityValue(store.showStats == stats ? "Selected" : "")
    }
}
struct MenuPanel: View {
    @EnvironmentObject var store: Store
    @Environment(\.openWindow) var openWindow
    @State private var adding = false
    var body: some View {
        Group {
            if adding {
                HabitEditor(route:EditorRoute(),today:store.today,onSave:{adding = false},onCancel:{adding = false})
            } else {
                VStack(alignment:.leading,spacing:10) {
                    HStack {
                        VStack(alignment:.leading,spacing:4) {
                            Text("TODAY · " + displayDate(store.today).uppercased()).trackedLabel()
                            Text("\(store.model.streak(through:store.today).current)-day streak").font(.title3.bold())
                            let score = store.model.score(on:store.today)
                            Text("\(score.done) of \(score.due) complete").font(.caption).foregroundStyle(Ink.muted)
                        }
                        Spacer()
                        ActivityCalendar(compact:true,picked:open)
                    }
                    Divider()
                    let due = store.model.habits.filter { $0.due(on:store.today) != nil }
                    if due.isEmpty { Text("No habits scheduled today.").foregroundStyle(Ink.muted) }
                    else {
                        ScrollView {
                            VStack(alignment:.leading,spacing:7) {
                                ForEach(Daypart.allCases) { part in
                                    ForEach(due.filter { $0.due(on:store.today)?.part == part }) { habit in
                                        Toggle(habit.due(on:store.today)!.name,isOn:Binding(get:{
                                            store.model.checks.contains(Check(habit.id,store.today))
                                        },set:{ _ in store.toggle(habit,store.today) })).toggleStyle(.checkbox).tint(Ink.green)
                                    }
                                }
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }.frame(height:min(CGFloat(due.count)*26,280))
                    }
                    HStack {
                        Button { adding = true } label: { Label("New habit",systemImage:"plus") }.buttonStyle(ActionStyle(primary:true))
                        Spacer()
                        Button("Open week ↗") { open(store.today) }.buttonStyle(.link)
                    }
                    if let message = store.error { Text(message).font(.caption).foregroundStyle(Ink.red) }
                }.padding(15).frame(width:315)
            }
        }.background(Ink.canvas).foregroundStyle(Ink.text).tint(Ink.blue).environmentObject(store)
        .onAppear { store.refreshDay(force:true) }
    }
    func open(_ day: Day) {
        store.openWeek(day); openWindow(id:"tracker"); NSApp.activate(ignoringOtherApps:true)
    }
}
