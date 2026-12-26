import Foundation
import SwiftUI
import AppKit
import FlowCore

@MainActor
final class FlowStore: ObservableObject {
    @Published var tab: MainTab = .today
    @Published var selectedDate = FlowStore.statsDay(containing: Date())
    @Published var route: FullScreenRoute?
    @Published var drawerIsOpen = false
    @Published var composer: ComposerContext?
    @Published var manualRecordDate: Date?
    @Published var insightSection: InsightSection = .time
    @Published var insightPeriod: InsightPeriod = .day
    @Published var insightDate = FlowStore.statsDay(containing: Date())
    @Published var activityFilter = "日历"
    @Published var goalFilter: GoalCadence?
    @Published var includeFuture = false
    @Published var weekStartsMonday: Bool = UserDefaults.standard.object(forKey: "weekStartsMonday") as? Bool ?? true {
        didSet { UserDefaults.standard.set(weekStartsMonday, forKey: "weekStartsMonday") }
    }

    @Published private(set) var groups: [CalendarGroup]
    @Published private(set) var todoGroups: [TodoGroup]
    @Published private(set) var records: [FocusRecord]
    @Published private(set) var reminders: [ReminderItem]
    @Published private(set) var studyTodos: [StudyTodo]
    @Published private(set) var goals: [GoalBoard]
    @Published private(set) var quotes: [InspirationQuote]
    @Published private(set) var timer: FocusTimerEngine?
    @Published private(set) var persistenceWarning: String?

    private let dataURL: URL
    private let backupURL: URL
    private var writesAreBlocked: Bool

    init(dataDirectory: URL? = nil) {
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        let folderName = bundleID.hasSuffix(".qa") ? "Flowline-Subjects-QA" : "Flowline"
        let support = dataDirectory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        dataURL = support.appendingPathComponent("data.json")
        backupURL = support.appendingPathComponent("data.backup.json")

        let loaded: PersistedData
        let primaryExists = FileManager.default.fileExists(atPath: dataURL.path)
        let backupExists = FileManager.default.fileExists(atPath: backupURL.path)
        if let data = try? Data(contentsOf: dataURL),
           let decoded = try? JSONDecoder().decode(PersistedData.self, from: data) {
            loaded = decoded
            writesAreBlocked = false
            persistenceWarning = nil
        } else if let data = try? Data(contentsOf: backupURL),
                  let decoded = try? JSONDecoder().decode(PersistedData.self, from: data) {
            loaded = decoded
            writesAreBlocked = false
            persistenceWarning = "主数据文件读取失败，已从安全备份恢复。"
        } else {
            loaded = .empty
            writesAreBlocked = primaryExists || backupExists
            persistenceWarning = writesAreBlocked ? "数据文件暂时无法读取，为防止覆盖，保存已暂停。" : nil
        }
        let initialGroups = loaded.groups.isEmpty ? CalendarGroup.defaults : loaded.groups
        let referencedTodoGroupIDs = Set(loaded.studyTodos.map(\.groupID))
        let migratedTodoGroups = initialGroups
            .filter { referencedTodoGroupIDs.contains($0.id) }
            .map { TodoGroup(id: $0.id, name: $0.name, colorHex: $0.colorHex) }
        let initialTodoGroups = loaded.todoGroups.isEmpty
            ? (migratedTodoGroups.isEmpty ? TodoGroup.defaults : migratedTodoGroups)
            : loaded.todoGroups
        let validTodoGroupIDs = Set(initialTodoGroups.map(\.id))
        let fallbackTodoGroupID = initialTodoGroups[0].id

        groups = initialGroups
        todoGroups = initialTodoGroups
        records = loaded.records
        reminders = loaded.reminders
        studyTodos = loaded.studyTodos.map { todo in
            var copy = todo
            if !validTodoGroupIDs.contains(copy.groupID) { copy.groupID = fallbackTodoGroupID }
            return copy
        }
        goals = loaded.goals
        quotes = loaded.quotes
        timer = loaded.timer

        switch UserDefaults.standard.string(forKey: "launchTab") {
        case MainTab.todo.rawValue:
            tab = .todo
        case MainTab.timer.rawValue:
            tab = .timer
        case MainTab.insight.rawValue, "洞察":
            tab = .insight
        case "即将":
            route = .upcoming
        default:
            tab = .today
        }

        // 计时基于墙钟差值：运行中待机继续累计专注，手动暂停后待机累计暂停。
        // 入睡前只负责落盘，唤醒后保持原状态并刷新界面，不自动暂停或结束。
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.save() }
        }
        workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.objectWillChange.send() }
        }
    }

    var hasTimer: Bool { timer != nil }
    var visibleGroupIDs: Set<UUID> { Set(groups.filter(\.isVisible).map(\.id)) }

    func group(for id: UUID) -> CalendarGroup {
        groups.first(where: { $0.id == id }) ?? groups[0]
    }

    func todoGroup(for id: UUID) -> TodoGroup {
        todoGroups.first(where: { $0.id == id }) ?? todoGroups[0]
    }

    // MARK: - 统计口径
    // 统计日从凌晨 1:00 开始:1 点前的专注计入前一天(用户常在午夜后学习)
    static let statsDayOffset = FocusCalendar.statsDayOffset

    static func statsDay(containing date: Date) -> Date {
        FocusCalendar.statsDay(containing: date)
    }

    func statsDay(containing date: Date) -> Date { Self.statsDay(containing: date) }

    var statsToday: Date { Self.statsDay(containing: Date()) }

    var statsCalendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = weekStartsMonday ? 2 : 1
        return calendar
    }

    // 某统计日覆盖的真实时间区间:[当天 1:00, 次日 1:00)
    func statsDayInterval(for day: Date) -> DateInterval {
        DateInterval(start: day.dayStart.addingTimeInterval(Self.statsDayOffset), duration: 86_400)
    }

    // 周期覆盖的真实时间区间(周/月/年边界同样整体后移 1 小时)
    func statsInterval(_ period: InsightPeriod, containing day: Date) -> DateInterval {
        let base: DateInterval
        switch period {
        case .day:
            base = DateInterval(start: day.dayStart, duration: 86_400)
        case .week:
            base = statsCalendar.dateInterval(of: .weekOfYear, for: day) ?? DateInterval(start: day.dayStart, duration: 7 * 86_400)
        case .month:
            base = Calendar.current.dateInterval(of: .month, for: day) ?? DateInterval(start: day.dayStart, duration: 30 * 86_400)
        case .year:
            base = Calendar.current.dateInterval(of: .year, for: day) ?? DateInterval(start: day.dayStart, duration: 365 * 86_400)
        }
        return DateInterval(
            start: base.start.addingTimeInterval(Self.statsDayOffset),
            end: base.end.addingTimeInterval(Self.statsDayOffset)
        )
    }

    // 周期内的统计日列表(以自然午夜作为日键)
    func statsDays(_ period: InsightPeriod, containing day: Date) -> [Date] {
        let interval = statsInterval(period, containing: day)
        let first = interval.start.addingTimeInterval(-Self.statsDayOffset)
        let count = Int((interval.duration / 86_400).rounded())
        return (0..<count).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: first) }
    }

    // 新记录保存了每段暂停的起止时刻，可精确扣除；旧记录没有区间数据时保持按比例兼容。
    nonisolated static func focusedSeconds(of record: FocusRecord, within interval: DateInterval) -> TimeInterval {
        let start = max(record.startedAt, interval.start)
        let end = min(record.endedAt, interval.end)
        guard end > start else { return 0 }

        if let pauseIntervals = record.pauseIntervals {
            return FocusTimeline.focusedSeconds(
                startedAt: record.startedAt,
                endedAt: record.endedAt,
                pauseIntervals: pauseIntervals,
                within: interval
            )
        }

        let wall = record.endedAt.timeIntervalSince(record.startedAt)
        guard wall > 0 else { return 0 }
        return record.focusedSeconds * end.timeIntervalSince(start) / wall
    }

    func focusedSeconds(of record: FocusRecord, within interval: DateInterval) -> TimeInterval {
        Self.focusedSeconds(of: record, within: interval)
    }

    func pausedSeconds(of record: FocusRecord, within interval: DateInterval) -> TimeInterval {
        let start = max(record.startedAt, interval.start)
        let end = min(record.endedAt, interval.end)
        guard end > start else { return 0 }

        if let pauseIntervals = record.pauseIntervals {
            let clipped = DateInterval(start: start, end: end)
            return pauseIntervals.reduce(0) { $0 + $1.overlap(with: clipped) }
        }

        let wall = record.endedAt.timeIntervalSince(record.startedAt)
        guard wall > 0 else { return 0 }
        return record.pausedSeconds * end.timeIntervalSince(start) / wall
    }

    func visibleRecords(overlapping interval: DateInterval) -> [FocusRecord] {
        records.filter {
            visibleGroupIDs.contains($0.groupID) && $0.endedAt > interval.start && $0.startedAt < interval.end
        }
    }

    func focusedSeconds(in interval: DateInterval, groupID: UUID? = nil) -> TimeInterval {
        visibleRecords(overlapping: interval)
            .filter { groupID == nil || $0.groupID == groupID }
            .reduce(0) { $0 + focusedSeconds(of: $1, within: interval) }
    }

    // 一次遍历得到「统计日 → 专注秒数」,供全年热力图等大批量查询使用
    func focusedSecondsByStatsDay() -> [Date: TimeInterval] {
        var result: [Date: TimeInterval] = [:]
        for record in records where visibleGroupIDs.contains(record.groupID) {
            var day = statsDay(containing: record.startedAt)
            while true {
                let interval = statsDayInterval(for: day)
                let portion = Self.focusedSeconds(of: record, within: interval)
                if portion > 0 { result[day, default: 0] += portion }
                if record.endedAt <= interval.end { break }
                day = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
            }
        }
        return result
    }

    // 列表按开始时刻所属统计日归属(整条记录展示在开始那天)
    func records(on date: Date) -> [FocusRecord] {
        let day = date.dayStart
        return records.filter {
            statsDay(containing: $0.startedAt) == day && visibleGroupIDs.contains($0.groupID)
        }.sorted { $0.startedAt < $1.startedAt }
    }

    func reminders(on date: Date?, bucket: DayBucket? = nil) -> [ReminderItem] {
        reminders.filter { item in
            let dateMatches: Bool
            if let date {
                dateMatches = item.date.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false
            } else {
                dateMatches = item.date == nil
            }
            return dateMatches && (bucket == nil || item.bucket == bucket) && visibleGroupIDs.contains(item.groupID)
        }.sorted { $0.createdAt < $1.createdAt }
    }

    // 数字口径与统计页一致:按记录实际跨越时段摊入该统计日
    func focusedSeconds(on date: Date) -> TimeInterval {
        focusedSeconds(in: statsDayInterval(for: date.dayStart))
    }

    func openTimerComposer() {
        route = nil
        tab = .timer
    }

    func openReminderComposer(date: Date?, bucket: DayBucket) {
        composer = .init(mode: .reminder, date: date, bucket: bucket)
    }

    func addReminder(title: String, note: String, groupID: UUID, date: Date?, bucket: DayBucket) {
        reminders.append(.init(
            id: UUID(), title: normalizedTitle(title), note: note, groupID: groupID,
            date: date?.dayStart, bucket: bucket, isCompleted: false, createdAt: Date()
        ))
        composer = nil
        save()
    }

    func updateReminder(_ reminder: ReminderItem) {
        guard let index = reminders.firstIndex(where: { $0.id == reminder.id }) else { return }
        reminders[index] = reminder
        save()
    }

    func toggleReminder(_ reminder: ReminderItem) {
        guard let index = reminders.firstIndex(where: { $0.id == reminder.id }) else { return }
        reminders[index].isCompleted.toggle()
        save()
    }

    func moveReminderToToday(_ reminder: ReminderItem) {
        guard let index = reminders.firstIndex(where: { $0.id == reminder.id }) else { return }
        reminders[index].date = statsToday
        reminders[index].bucket = .unscheduled
        save()
    }

    func deleteReminder(_ reminder: ReminderItem) {
        reminders.removeAll { $0.id == reminder.id }
        save()
    }

    // MARK: - 独立学习清单

    func addStudyTodo(title: String, note: String, groupID: UUID, date: Date?) {
        studyTodos.append(.init(
            id: UUID(),
            title: normalizedTitle(title),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            groupID: groupID,
            date: date?.dayStart,
            isCompleted: false,
            createdAt: Date(),
            completedAt: nil
        ))
        save()
    }

    func updateStudyTodo(_ todo: StudyTodo) {
        guard let index = studyTodos.firstIndex(where: { $0.id == todo.id }) else { return }
        var updated = todo
        updated.title = normalizedTitle(updated.title)
        updated.note = updated.note.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.date = updated.date?.dayStart
        studyTodos[index] = updated
        save()
    }

    func toggleStudyTodo(_ todo: StudyTodo) {
        guard let index = studyTodos.firstIndex(where: { $0.id == todo.id }) else { return }
        studyTodos[index].isCompleted.toggle()
        studyTodos[index].completedAt = studyTodos[index].isCompleted ? Date() : nil
        save()
    }

    func deleteStudyTodo(_ todo: StudyTodo) {
        studyTodos.removeAll { $0.id == todo.id }
        save()
    }

    func addTodoGroup(name: String, colorHex: String) {
        todoGroups.append(.init(id: UUID(), name: normalizedTitle(name), colorHex: colorHex))
        save()
    }

    func updateTodoGroup(_ group: TodoGroup) {
        guard let index = todoGroups.firstIndex(where: { $0.id == group.id }) else { return }
        var updated = group
        updated.name = normalizedTitle(updated.name)
        todoGroups[index] = updated
        save()
    }

    func deleteTodoGroup(_ group: TodoGroup) {
        guard todoGroups.count > 1 else { return }
        let fallback = todoGroups.first(where: { $0.id != group.id })!.id
        studyTodos = studyTodos.map { todo in
            var copy = todo
            if copy.groupID == group.id { copy.groupID = fallback }
            return copy
        }
        todoGroups.removeAll { $0.id == group.id }
        save()
    }

    func startTimer(title: String, note: String = "", groupID: UUID) {
        // 避免从其他页面误触“开始”时静默结束当前专注。
        guard !hasTimer else {
            route = nil
            tab = .timer
            return
        }
        let now = Date()
        timer = .init(
            title: normalizedTitle(title), note: note, groupID: groupID,
            wallStartedAt: now, runningSince: now,
            accumulatedFocusedSeconds: 0, accumulatedPausedSeconds: 0, pausedSince: nil
        )
        composer = nil
        route = nil
        tab = .timer
        save()
    }

    func startTimer(from reminder: ReminderItem) {
        startTimer(title: reminder.title, note: reminder.note, groupID: reminder.groupID)
    }

    func pauseTimer(at date: Date = Date()) {
        timer?.pause(at: date)
        save()
    }

    func resumeTimer(at date: Date = Date()) {
        timer?.resume(at: date)
        save()
    }

    func setTimerNote(_ note: String) {
        timer?.note = note
        save()
    }

    func setTimerTitle(_ title: String) {
        timer?.title = normalizedTitle(title)
        save()
    }

    func setTimerGroup(_ groupID: UUID) {
        guard groups.contains(where: { $0.id == groupID }) else { return }
        timer?.groupID = groupID
        save()
    }

    func finishTimer(at date: Date = Date()) {
        guard let timer else { return }
        records.append(.init(
            id: UUID(), title: timer.title, note: timer.note, groupID: timer.groupID,
            startedAt: timer.wallStartedAt, endedAt: date,
            focusedSeconds: timer.focusedElapsed(at: date),
            pausedSeconds: timer.pausedElapsed(at: date),
            pauseIntervals: timer.precisePauseIntervals(at: date)
        ))
        self.timer = nil
        route = nil
        tab = .today
        selectedDate = statsToday
        save()
    }

    func updateRecord(_ record: FocusRecord) {
        guard let index = records.firstIndex(where: { $0.id == record.id }) else { return }
        var updated = record
        updated.title = normalizedTitle(updated.title)
        if updated.endedAt < updated.startedAt { updated.endedAt = updated.startedAt }
        // 编辑起止时间后裁剪已知暂停区间；旧记录没有区间明细时继续使用暂停总时长。
        let duration = updated.endedAt.timeIntervalSince(updated.startedAt)
        if let pauseIntervals = updated.pauseIntervals {
            updated.pauseIntervals = pauseIntervals.compactMap { pause in
                let start = max(pause.start, updated.startedAt)
                let end = min(pause.end, updated.endedAt)
                return end > start ? FocusPauseInterval(start: start, end: end) : nil
            }
            updated.pausedSeconds = updated.pauseIntervals?.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } ?? 0
        } else {
            updated.pausedSeconds = min(max(0, updated.pausedSeconds), duration)
        }
        updated.focusedSeconds = max(0, duration - updated.pausedSeconds)
        records[index] = updated
        save()
    }

    func deleteRecord(_ record: FocusRecord) {
        records.removeAll { $0.id == record.id }
        save()
    }

    func manualRecordError(groupID: UUID, start: Date, end: Date, now: Date = Date()) -> String? {
        guard groups.contains(where: { $0.id == groupID }) else { return "请选择一个有效科目。" }
        guard end > start else { return "结束时间需要晚于开始时间。" }
        guard end <= now else { return "只能补录已经结束的专注，结束时间不能晚于现在。" }
        if records.contains(where: { $0.startedAt < end && $0.endedAt > start }) {
            return "这个时段与已有专注记录重叠，请调整起止时间，避免重复统计。"
        }
        if let timer, timer.wallStartedAt < end && now > start {
            return "这个时段与当前计时重叠，请调整时间或先完成当前计时。"
        }
        return nil
    }

    @discardableResult
    func addManualRecord(title: String, note: String, groupID: UUID, start: Date, end: Date) -> String? {
        if let error = manualRecordError(groupID: groupID, start: start, end: end) { return error }
        guard !writesAreBlocked else { return persistenceWarning ?? "数据暂时无法保存。" }
        let record = FocusRecord(
            id: UUID(), title: normalizedTitle(title), note: note, groupID: groupID,
            startedAt: start, endedAt: end, focusedSeconds: end.timeIntervalSince(start),
            pausedSeconds: 0, pauseIntervals: []
        )
        records.append(record)
        guard save() else {
            records.removeAll { $0.id == record.id }
            return persistenceWarning ?? "保存失败，请重试。"
        }
        selectedDate = statsDay(containing: start)
        return nil
    }

    func toggleGroup(_ group: CalendarGroup) {
        guard let index = groups.firstIndex(where: { $0.id == group.id }) else { return }
        groups[index].isVisible.toggle()
        save()
    }

    func setAllGroupsVisible(_ visible: Bool) {
        for index in groups.indices { groups[index].isVisible = visible }
        save()
    }

    @discardableResult
    func addGroup(name: String, colorHex: String) -> String? {
        guard !writesAreBlocked else { return persistenceWarning ?? "数据暂时无法保存。" }
        let group = CalendarGroup(id: UUID(), name: normalizedTitle(name), colorHex: colorHex, isVisible: true)
        groups.append(group)
        guard save() else {
            groups.removeAll { $0.id == group.id }
            return persistenceWarning
        }
        return nil
    }

    @discardableResult
    func updateGroup(_ group: CalendarGroup) -> String? {
        guard !writesAreBlocked else { return persistenceWarning ?? "数据暂时无法保存。" }
        guard let index = groups.firstIndex(where: { $0.id == group.id }) else { return "这个科目已不存在。" }
        let previous = groups[index]
        // 编辑名称和颜色保留科目 ID、筛选状态及所有记录的关联。
        groups[index].name = normalizedTitle(group.name)
        groups[index].colorHex = group.colorHex
        guard save() else {
            groups[index] = previous
            return persistenceWarning
        }
        return nil
    }

    func deleteGroup(_ group: CalendarGroup) {
        guard groups.count > 1 else { return }
        let fallback = groups.first(where: { $0.id != group.id })!.id
        records = records.map { record in
            var copy = record
            if copy.groupID == group.id { copy.groupID = fallback }
            return copy
        }
        reminders = reminders.map { item in
            var copy = item
            if copy.groupID == group.id { copy.groupID = fallback }
            return copy
        }
        goals = goals.map { goal in
            var copy = goal
            if copy.groupID == group.id { copy.groupID = fallback }
            return copy
        }
        if timer?.groupID == group.id { timer?.groupID = fallback }
        groups.removeAll { $0.id == group.id }
        save()
    }

    func addGoal(title: String, groupID: UUID, cadence: GoalCadence, targetMinutes: Int) {
        goals.append(.init(id: UUID(), title: normalizedTitle(title), groupID: groupID, cadence: cadence, targetMinutes: targetMinutes))
        save()
    }

    func deleteGoal(_ goal: GoalBoard) {
        goals.removeAll { $0.id == goal.id }
        save()
    }

    func addQuote(text: String, source: String) {
        let normalizedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedText.isEmpty else { return }
        quotes.insert(.init(
            id: UUID(),
            text: normalizedText,
            source: source.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: Date()
        ), at: 0)
        save()
    }

    func updateQuote(_ quote: InspirationQuote) {
        guard let index = quotes.firstIndex(where: { $0.id == quote.id }) else { return }
        var updated = quote
        updated.text = updated.text.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.source = updated.source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !updated.text.isEmpty else { return }
        quotes[index] = updated
        save()
    }

    func deleteQuote(_ quote: InspirationQuote) {
        quotes.removeAll { $0.id == quote.id }
        save()
    }

    func exportData(to url: URL) throws {
        try encodedData().write(to: url, options: .atomic)
    }

    private func normalizedTitle(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名" : trimmed
    }

    private func encodedData() throws -> Data {
        let payload = PersistedData(
            groups: groups,
            todoGroups: todoGroups,
            records: records,
            reminders: reminders,
            studyTodos: studyTodos,
            goals: goals,
            quotes: quotes,
            timer: timer
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(payload)
    }

    @discardableResult
    private func save() -> Bool {
        guard !writesAreBlocked else { return false }
        do {
            let data = try encodedData()
            if let current = try? Data(contentsOf: dataURL),
               (try? JSONDecoder().decode(PersistedData.self, from: current)) != nil {
                try current.write(to: backupURL, options: .atomic)
            }
            try data.write(to: dataURL, options: .atomic)
            persistenceWarning = nil
            return true
        } catch {
            persistenceWarning = "保存失败：\(error.localizedDescription)"
            return false
        }
    }
}
