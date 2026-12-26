import SwiftUI
import CoreText

@main
struct FlowlineApp: App {
    @StateObject private var store = FlowStore()

    init() { AppFonts.registerBundledFonts() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .frame(minWidth: 980, minHeight: 700)
                .preferredColorScheme(.light)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1024, height: 768)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("补录专注时间") { store.manualRecordDate = store.selectedDate }
                    .keyboardShortcut("n", modifiers: .command)
                Button("新提醒事项") {
                    store.openReminderComposer(date: store.selectedDate, bucket: .unscheduled)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                Button("开始计时") { store.openTimerComposer() }
                    .keyboardShortcut("t", modifiers: [.command, .shift])
            }
            CommandGroup(after: .toolbar) {
                Button("今天") { store.tab = .today }.keyboardShortcut("1", modifiers: .command)
                Button("清单") { store.tab = .todo }.keyboardShortcut("2", modifiers: .command)
                Button("计时") { store.tab = .timer }.keyboardShortcut("3", modifiers: .command)
                Button("统计") { store.tab = .insight }.keyboardShortcut("4", modifiers: .command)
            }
        }
    }
}
