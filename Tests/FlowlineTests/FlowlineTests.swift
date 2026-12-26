import SwiftUI
import AppKit
import CoreText
import FlowCore
@testable import Flowline

final class FlowlineTests {
    @MainActor
    private func fixture() throws -> (FlowStore, URL) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("FlowlineTests-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return (FlowStore(dataDirectory: directory), directory)
    }

    @MainActor
    func testManualEntryPersistsAndRejectsInvalidOrOverlappingRanges() async throws {
        let (store, directory) = try fixture()
        let group = store.groups[0].id
        let start = Date().addingTimeInterval(-7200)
        let end = start.addingTimeInterval(1800)
        XCTAssertNil(store.addManualRecord(title: "  复习  ", note: "笔记", groupID: group, start: start, end: end))
        let record = try XCTUnwrap(store.records.first)
        XCTAssertEqual(record.title, "复习")
        XCTAssertEqual(record.focusedSeconds, 1800)
        XCTAssertEqual(record.pausedSeconds, 0)
        XCTAssertEqual(record.pauseIntervals, [])
        XCTAssertNotNil(store.addManualRecord(title: "重复", note: "", groupID: group, start: start, end: end))
        XCTAssertNotNil(store.manualRecordError(groupID: group, start: end, end: start))
        XCTAssertNotNil(store.manualRecordError(groupID: group, start: end, end: end))
        XCTAssertNotNil(store.manualRecordError(groupID: group, start: end, end: Date().addingTimeInterval(60)))
        XCTAssertNotNil(store.manualRecordError(groupID: UUID(), start: end, end: end.addingTimeInterval(60)))
        XCTAssertEqual(store.records.count, 1)
        // Adjacent sessions are allowed; matching endpoints are not overlap.
        XCTAssertNil(store.addManualRecord(title: "后续", note: "", groupID: group, start: end, end: end.addingTimeInterval(60)))
        let restored = FlowStore(dataDirectory: directory)
        XCTAssertEqual(restored.records, store.records)
        XCTAssertEqual(restored.records.map(\.id), store.records.map(\.id))
        store.startTimer(title: "正在计时", groupID: group)
        let activeStart = try XCTUnwrap(store.timer?.wallStartedAt)
        XCTAssertNotNil(store.manualRecordError(groupID: group, start: activeStart, end: activeStart.addingTimeInterval(20), now: activeStart.addingTimeInterval(30)))
        let timer = store.timer
        XCTAssertNil(store.addManualRecord(title: "更早的记录", note: "", groupID: group, start: start.addingTimeInterval(-3600), end: start.addingTimeInterval(-1800)))
        XCTAssertEqual(store.timer, timer, "补录不能改变当前计时")
    }

    @MainActor
    func testCrossOneAMSplitAndHistoricalDeletion() async throws {
        let (store, directory) = try fixture()
        let yesterday = Calendar.current.date(byAdding: .day, value: -2, to: Date())!.dayStart
        let boundary = yesterday.addingTimeInterval(3600)
        let start = boundary.addingTimeInterval(-1800)
        let end = boundary.addingTimeInterval(1800)
        XCTAssertNil(store.addManualRecord(title: "跨日", note: "", groupID: store.groups[0].id, start: start, end: end))
        let record = try XCTUnwrap(store.records.first)
        let previousDay = yesterday.addingTimeInterval(-86400)
        XCTAssertEqual(store.focusedSeconds(in: store.statsDayInterval(for: previousDay)), 1800, accuracy: 0.001)
        XCTAssertEqual(store.focusedSeconds(in: store.statsDayInterval(for: yesterday)), 1800, accuracy: 0.001)
        XCTAssertEqual(store.records(on: previousDay).map(\.id), [record.id])
        XCTAssertEqual(store.selectedDate, previousDay)
        var edited = record
        edited.endedAt = start.addingTimeInterval(600)
        store.updateRecord(edited)
        XCTAssertEqual(store.records[0].focusedSeconds, 600)
        store.deleteRecord(edited)
        XCTAssertTrue(FlowStore(dataDirectory: directory).records.isEmpty)
    }

    @MainActor
    func testSubjectRenameColorAndDeletionPropagateWithoutChangingTodoGroups() async throws {
        let (store, directory) = try fixture()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let todosBefore = try encoder.encode(store.todoGroups)
        store.addGroup(name: "政治", colorHex: "18A77B")
        var group = try XCTUnwrap(store.groups.last)
        let start = Date().addingTimeInterval(-7200)
        XCTAssertNil(store.addManualRecord(title: "政治学习", note: "", groupID: group.id, start: start, end: start.addingTimeInterval(600)))
        store.addReminder(title: "提醒", note: "", groupID: group.id, date: nil, bucket: .unscheduled)
        store.addGoal(title: "目标", groupID: group.id, cadence: .daily, targetMinutes: 60)
        store.startTimer(title: "专注", groupID: group.id)
        let timerBefore = store.timer
        let recordBefore = store.records[0]
        store.toggleGroup(group)
        group.name = "思想政治理论"
        group.colorHex = "F15B6C"
        store.updateGroup(group)
        XCTAssertEqual(store.group(for: recordBefore.groupID).name, "思想政治理论")
        XCTAssertEqual(store.group(for: try XCTUnwrap(store.timer?.groupID)).colorHex, "F15B6C")
        XCTAssertFalse(store.group(for: group.id).isVisible, "编辑不能重置筛选状态")
        XCTAssertEqual(store.records[0], recordBefore)
        XCTAssertEqual(store.timer, timerBefore)
        let restored = FlowStore(dataDirectory: directory)
        XCTAssertEqual(restored.group(for: group.id).name, "思想政治理论")
        XCTAssertEqual(restored.timer, timerBefore)
        store.deleteGroup(group)
        let fallback = store.groups[0].id
        XCTAssertEqual(store.records[0].groupID, fallback)
        XCTAssertEqual(store.records[0].focusedSeconds, 600)
        XCTAssertEqual(store.reminders[0].groupID, fallback)
        XCTAssertEqual(store.goals[0].groupID, fallback)
        XCTAssertEqual(store.timer?.groupID, fallback)
        XCTAssertEqual(try encoder.encode(store.todoGroups), todosBefore)
        XCTAssertEqual(FlowStore(dataDirectory: directory).records, store.records)
    }

    @MainActor
    func testRunningPausedSleepAndGroupChangesSurviveRestart() async throws {
        let (store, directory) = try fixture()
        store.startTimer(title: "数学", groupID: store.groups[0].id)
        let start = try XCTUnwrap(store.timer?.wallStartedAt)
        store.setTimerGroup(store.groups[1].id)
        XCTAssertEqual(store.timer?.wallStartedAt, start)
        XCTAssertEqual(try XCTUnwrap(FlowStore(dataDirectory: directory).timer).focusedElapsed(at: start.addingTimeInterval(28800)), 28800)
        store.pauseTimer(at: start.addingTimeInterval(60))
        store.setTimerGroup(store.groups[2].id)
        let restored = FlowStore(dataDirectory: directory)
        XCTAssertEqual(restored.timer?.groupID, store.groups[2].id)
        XCTAssertEqual(try XCTUnwrap(restored.timer).focusedElapsed(at: start.addingTimeInterval(28860)), 60)
        XCTAssertEqual(try XCTUnwrap(restored.timer).pausedElapsed(at: start.addingTimeInterval(28860)), 28800)
        restored.resumeTimer(at: start.addingTimeInterval(28860))
        restored.finishTimer(at: start.addingTimeInterval(28920))
        XCTAssertEqual(restored.records[0].focusedSeconds, 120)
        XCTAssertEqual(restored.records[0].pausedSeconds, 28800)
        XCTAssertEqual(restored.records[0].groupID, store.groups[2].id)
        XCTAssertNil(FlowStore(dataDirectory: directory).timer)
    }

    @MainActor
    func testSaveFailureDoesNotPretendManualEntryWasSaved() async throws {
        let (store, directory) = try fixture()
        // A directory occupying the file path reliably simulates a failed atomic write.
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("data.json"), withIntermediateDirectories: true)
        let start = Date().addingTimeInterval(-7200)
        XCTAssertNotNil(store.addManualRecord(title: "失败", note: "", groupID: store.groups[0].id, start: start, end: start.addingTimeInterval(600)))
        XCTAssertTrue(store.records.isEmpty)
        XCTAssertNotNil(store.persistenceWarning)
    }

    @MainActor
    func testActualButtonsOpenManualEntryAndSubjectManagement() async throws -> Bool {
        _ = NSApplication.shared
        let (store, _) = try fixture()
        let hosting = NSHostingView(rootView: RootView().environmentObject(store))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1024, height: 768), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        store.tab = .today
        try await Task.sleep(for: .milliseconds(400))
        guard !(hosting.accessibilityChildren() ?? []).isEmpty else { return false }
        let add = try XCTUnwrap(accessibleElements(hosting).first { $0.accessibilityLabel() == "补录专注时间" })
        XCTAssertTrue(add.accessibilityPerformPress())
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertNotNil(store.manualRecordDate)
        let manualSheet = try XCTUnwrap(window.attachedSheet)
        let cancel = try XCTUnwrap(accessibleElements(manualSheet).first { $0.accessibilityLabel() == "取消补录" })
        XCTAssertTrue(cancel.accessibilityPerformPress())
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertNil(store.manualRecordDate)
        store.tab = .timer
        try await Task.sleep(for: .milliseconds(400))
        let manage = try XCTUnwrap(accessibleElements(hosting).first { $0.accessibilityIdentifier() == "manage-subjects" })
        XCTAssertTrue(manage.accessibilityPerformPress())
        try await Task.sleep(for: .milliseconds(400))
        let subjectSheet = try XCTUnwrap(window.attachedSheet)
        XCTAssertNotNil(accessibleElements(subjectSheet).first { $0.accessibilityLabel() == "编辑数学" })
        let close = try XCTUnwrap(accessibleElements(subjectSheet).first { $0.accessibilityLabel() == "关闭科目管理" })
        XCTAssertTrue(close.accessibilityPerformPress())
        try await Task.sleep(for: .milliseconds(300))
        return true
    }

    @MainActor
    private func accessibleElements(_ element: Any, depth: Int = 0) -> [any NSAccessibilityProtocol] {
        guard depth < 20, let accessible = element as? any NSAccessibilityProtocol else { return [] }
        return [accessible] + (accessible.accessibilityChildren() ?? []).flatMap { accessibleElements($0, depth: depth + 1) }
    }

    @MainActor
    func testProductionSnapshotRoundTripAndRendering() async throws {
        guard let snapshot = ProcessInfo.processInfo.environment["FLOWLINE_QA_SNAPSHOT"] else { return }
        let (_, directory) = try fixture()
        let original = try Data(contentsOf: URL(fileURLWithPath: snapshot))
        try original.write(to: directory.appendingPathComponent("data.json"))
        let store = FlowStore(dataDirectory: directory)
        let exported = directory.appendingPathComponent("roundtrip.json")
        try store.exportData(to: exported)
        let before = try JSONSerialization.jsonObject(with: original) as! NSDictionary
        let after = try JSONSerialization.jsonObject(with: Data(contentsOf: exported)) as! NSDictionary
        XCTAssertEqual(before, after, "全部正式数据字段在加载/保存后保持不变")
        if let latest = store.records.filter({ $0.endedAt <= Date() }).max(by: { $0.endedAt < $1.endedAt }) {
            store.selectedDate = store.statsDay(containing: latest.startedAt)
            store.insightDate = store.selectedDate
        }
        guard let artifacts = ProcessInfo.processInfo.environment["FLOWLINE_QA_ARTIFACTS"] else { return }
        let target = URL(fileURLWithPath: artifacts)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        _ = NSApplication.shared
        let snapshotDirectory = URL(fileURLWithPath: snapshot).deletingLastPathComponent()
        let resources = [snapshotDirectory, snapshotDirectory.deletingLastPathComponent()]
            .map { $0.appendingPathComponent("Flowline.app/Contents/Resources") }
            .first { FileManager.default.fileExists(atPath: $0.appendingPathComponent("Inter-Regular.ttf").path) }!
        for file in ["Inter-Regular.ttf", "Inter-SemiBold.ttf", "Outfit-Bold.ttf", "Outfit-SemiBold.ttf"] {
            CTFontManagerRegisterFontsForURL(resources.appendingPathComponent(file) as CFURL, .process, nil)
        }
        AppFonts.registerBundledFonts()
        for size in [CGSize(width: 980, height: 700), CGSize(width: 1024, height: 768), CGSize(width: 1440, height: 900)] {
            for tab in [MainTab.today, .timer, .insight] {
                store.tab = tab
                let name = "\(tab.rawValue)-\(Int(size.width))"
                try await render(RootView().environmentObject(store), size: size, to: target.appendingPathComponent(name + ".png"))
            }
        }
        try await render(ManualRecordEditor(date: store.statsToday).environmentObject(store), size: CGSize(width: 562, height: 652), to: target.appendingPathComponent("manual-editor.png"))
        try await render(SubjectManagementView().environmentObject(store), size: CGSize(width: 532, height: 512), to: target.appendingPathComponent("subject-manager.png"))
        try await render(GroupEditor(group: store.groups[0]).environmentObject(store), size: CGSize(width: 450, height: 450), to: target.appendingPathComponent("subject-editor.png"))
        store.addGroup(name: "超长科目名称测试：计算机专业基础综合", colorHex: "18A77B")
        for index in 1...9 { store.addGroup(name: "自定义科目\(index)", colorHex: "466DE8") }
        store.tab = .timer
        try await render(RootView().environmentObject(store), size: CGSize(width: 980, height: 700), to: target.appendingPathComponent("many-subjects.png"))
        store.tab = .insight
        store.insightPeriod = .month
        try await render(RootView().environmentObject(store), size: CGSize(width: 980, height: 700), to: target.appendingPathComponent("month-many-subjects.png"))
    }

    @MainActor
    private func render<V: View>(_ view: V, size: CGSize, to url: URL) async throws {
        let hosting = NSHostingView(rootView: view.preferredColorScheme(.light))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        window.setContentSize(size)
        window.orderFront(nil)
        try await Task.sleep(for: .milliseconds(350))
        hosting.layoutSubtreeIfNeeded()
        let bitmap = try XCTUnwrap(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: url)
        window.close()
    }
}
