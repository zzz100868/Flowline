import SwiftUI
import AppKit

struct InboxScreen: View {
    @EnvironmentObject private var store: FlowStore
    @State private var selection: InboxTab = .overdue

    private enum InboxTab: String, CaseIterable, Identifiable {
        case overdue = "已逾期", scheduled = "计划中", noDate = "没有日期"
        var id: String { rawValue }
    }

    private var items: [ReminderItem] {
        let now = store.statsToday
        return store.reminders.filter { item in
            guard !item.isCompleted else { return false }
            switch selection {
            case .overdue: return item.date.map { $0.dayStart < now } ?? false
            case .scheduled: return item.date.map { $0.dayStart >= now } ?? false
            case .noDate: return item.date == nil
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { store.route = nil } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 38, height: 38)
                }.buttonStyle(CalflowPressStyle())
                Text("加入到今天").font(AppFonts.display(27))
                Spacer()
                Button {
                    store.openReminderComposer(date: nil, bucket: .unscheduled)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .medium))
                        .frame(width: 38, height: 38)
                }.buttonStyle(CalflowPressStyle())
            }
            .padding(.horizontal, 27)
            .padding(.top, 17)

            HStack(spacing: 8) {
                ForEach(InboxTab.allCases) { tab in
                    Button { selection = tab } label: {
                        HStack(spacing: 6) {
                            Text(tab.rawValue)
                            Text("\(count(for: tab))").foregroundStyle(Palette.secondaryText)
                        }
                        .font(AppFonts.body(13, weight: .semibold))
                        .foregroundStyle(selection == tab ? Palette.text : Palette.secondaryText)
                        .padding(.horizontal, 15)
                        .frame(height: 34)
                        .background(selection == tab ? Palette.chip : Color.clear)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CalflowPressStyle())
                }
                Spacer()
                if !items.isEmpty {
                    Button("全部加入到今天") { items.forEach(store.moveReminderToToday) }
                        .buttonStyle(CalflowPressStyle())
                        .font(AppFonts.body(13, weight: .semibold))
                        .foregroundStyle(Palette.warning)
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 28)
            .padding(.bottom, 19)
            Divider().overlay(Palette.line)

            if items.isEmpty {
                InboxEmptyState(tab: selection.rawValue)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        ForEach(items) { item in
                            HStack(spacing: 12) {
                                Circle().fill(store.group(for: item.groupID).color).frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title).font(AppFonts.body(15, weight: .semibold))
                                    HStack(spacing: 8) {
                                        Text(store.group(for: item.groupID).name)
                                        if let date = item.date { Text(date.formatted(date: .abbreviated, time: .omitted)) }
                                    }
                                    .font(AppFonts.body(11, weight: .medium))
                                    .foregroundStyle(Palette.secondaryText)
                                }
                                Spacer()
                                Button("加入今天") { store.moveReminderToToday(item) }
                                    .buttonStyle(CalflowPressStyle())
                                    .font(AppFonts.body(12, weight: .semibold))
                                    .padding(.horizontal, 13)
                                    .frame(height: 31)
                                    .background(Palette.chip)
                                    .clipShape(Capsule())
                                Menu {
                                    Button("开始计时") { store.startTimer(from: item) }
                                    Button("删除", role: .destructive) { store.deleteReminder(item) }
                                } label: {
                                    Image(systemName: "ellipsis").frame(width: 40, height: 40).contentShape(Rectangle())
                                }.menuStyle(.borderlessButton).fixedSize()
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 67)
                            .calflowCard(radius: 11)
                        }
                    }
                    .padding(34)
                    .frame(maxWidth: 700)
                }
            }
        }
        .background(Palette.canvas)
    }

    private func count(for tab: InboxTab) -> Int {
        let now = store.statsToday
        return store.reminders.filter { item in
            guard !item.isCompleted else { return false }
            switch tab {
            case .overdue: return item.date.map { $0.dayStart < now } ?? false
            case .scheduled: return item.date.map { $0.dayStart >= now } ?? false
            case .noDate: return item.date == nil
            }
        }.count
    }
}

private struct InboxEmptyState: View {
    let tab: String

    var body: some View {
        VStack(spacing: 21) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(hex: "F1F0EC"))
                    .frame(width: 172, height: 118)
                    .rotationEffect(.degrees(-5))
                RoundedRectangle(cornerRadius: 16)
                    .fill(Palette.white)
                    .frame(width: 172, height: 118)
                    .overlay {
                        VStack(spacing: 10) {
                            Image(systemName: "tray")
                                .font(.system(size: 29, weight: .light))
                            Capsule().fill(Palette.line).frame(width: 83, height: 6)
                            Capsule().fill(Palette.line).frame(width: 56, height: 6)
                        }.foregroundStyle(Palette.secondaryText)
                    }
                    .shadow(color: .black.opacity(0.06), radius: 16, y: 8)
            }
            Text("这里暂时没有\(tab)事项")
                .font(AppFonts.body(15, weight: .semibold))
            Text("待安排的事情会出现在这里")
                .font(AppFonts.body(13))
                .foregroundStyle(Palette.secondaryText)
        }
    }
}

struct TagManagementScreen: View {
    @EnvironmentObject private var store: FlowStore
    @State private var selectedTab = "全部标签分组"
    @State private var editingGroup: CalendarGroup?
    @State private var addGroup = false
    private let tabs = ["全部标签", "全部标签分组", "日历子分类", "无分组"]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { store.route = nil } label: {
                    Image(systemName: "chevron.down").frame(width: 38, height: 38)
                }.buttonStyle(CalflowPressStyle())
                Text("全部标签分组").font(AppFonts.display(27))
                Spacer()
                Button { addGroup = true } label: {
                    Image(systemName: "plus").font(.system(size: 17)).frame(width: 38, height: 38)
                }.buttonStyle(CalflowPressStyle())
            }
            .padding(.horizontal, 27)
            .padding(.top, 17)

            HStack(spacing: 12) {
                Image(systemName: "lightbulb.fill").foregroundStyle(Color(hex: "F0B12C"))
                Text("用标签分组整理课程、项目或生活领域，洞察页会按同样的颜色统计。")
                    .font(AppFonts.body(13, weight: .medium))
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(Color(hex: "FFF8DF"))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 34)
            .padding(.top, 25)

            HStack(spacing: 8) {
                ForEach(tabs, id: \.self) { tab in
                    Button { selectedTab = tab } label: {
                        Text(tab)
                            .font(AppFonts.body(12, weight: .semibold))
                            .foregroundStyle(selectedTab == tab ? Palette.text : Palette.secondaryText)
                            .padding(.horizontal, 15)
                            .frame(height: 33)
                            .background(selectedTab == tab ? Palette.chip : Color.clear)
                            .clipShape(Capsule())
                    }.buttonStyle(CalflowPressStyle())
                }
                Spacer()
            }
            .padding(.horizontal, 34)
            .padding(.vertical, 23)

            ScrollView {
                LazyVStack(spacing: 10) {
                    if selectedTab == "无分组" {
                        InboxEmptyState(tab: "无分组")
                            .padding(.top, 100)
                    } else {
                        ForEach(store.groups) { group in
                            groupRow(group)
                        }
                    }
                }
                .padding(.horizontal, 34)
                .frame(maxWidth: 720)
            }
            Spacer(minLength: 5)
        }
        .background(Palette.canvas)
        .overlay(alignment: .bottomTrailing) {
            Button { addGroup = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 19))
                    .foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(Color.black)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
            }
            .buttonStyle(CalflowPressStyle())
            .padding(28)
        }
        .sheet(isPresented: $addGroup) { GroupEditor() }
        .sheet(item: $editingGroup) { GroupEditor(group: $0) }
    }

    private func groupRow(_ group: CalendarGroup) -> some View {
        HStack(spacing: 13) {
            Image(systemName: "calendar")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(group.color)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
                Text(group.name).font(AppFonts.body(15, weight: .semibold))
                let recordCount = store.records.filter { $0.groupID == group.id }.count
                Text("\(recordCount) 条专注记录")
                    .font(AppFonts.body(11))
                    .foregroundStyle(Palette.secondaryText)
            }
            Spacer()
            Menu {
                Button("编辑") { editingGroup = group }
                if store.groups.count > 1 {
                    Button("删除", role: .destructive) { store.deleteGroup(group) }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 15)
        .frame(height: 69)
        .calflowCard(radius: 11)
    }
}

struct GroupEditor: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    var group: CalendarGroup?
    @State private var name: String
    @State private var colorHex: String
    @State private var saveError: String?

    private let colors = ["C62AD9", "FF8A2A", "3D9CFF", "466DE8", "18A77B", "F2B82D", "F15B6C", "7C5CE7"]

    init(group: CalendarGroup? = nil) {
        self.group = group
        _name = State(initialValue: group?.name ?? "")
        _colorHex = State(initialValue: group?.colorHex ?? "3D9CFF")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text(group == nil ? "新建科目" : "编辑科目").font(AppFonts.display(21))
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 30, height: 30) }
                    .buttonStyle(CalflowPressStyle())
            }
            TextField("科目名称", text: $name)
                .textFieldStyle(.plain)
                .font(AppFonts.body(16, weight: .semibold))
                .padding(14)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("颜色").font(AppFonts.body(13, weight: .semibold))
            HStack(spacing: 13) {
                ForEach(colors, id: \.self) { hex in
                    Button { colorHex = hex } label: {
                        Circle().fill(Color(hex: hex)).frame(width: 27, height: 27)
                            .overlay(Circle().stroke(Palette.text, lineWidth: colorHex == hex ? 2 : 0).padding(-4))
                    }.buttonStyle(CalflowPressStyle())
                }
            }
            ColorPicker(
                "自定义颜色",
                selection: Binding(
                    get: { Color(hex: colorHex) },
                    set: { if let hex = $0.hexRGB { colorHex = hex } }
                ),
                supportsOpacity: false
            )
            .font(AppFonts.body(13, weight: .semibold))
            .frame(minHeight: 40)
            if let saveError {
                Text(saveError).font(AppFonts.body(12)).foregroundStyle(Palette.warning)
            }
            HStack {
                Spacer()
                Button("保存") {
                    if var group {
                        group.name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "未命名" : name
                        group.colorHex = colorHex
                        saveError = store.updateGroup(group)
                    } else {
                        saveError = store.addGroup(name: name, colorHex: colorHex)
                    }
                    if saveError == nil { dismiss() }
                }
                .buttonStyle(.borderedProminent)
                .tint(.black)
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(28)
        .frame(width: 450)
        .background(Palette.canvas)
    }
}

struct SettingsScreen: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    @State private var statusMessage = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    settingsHeader
                    banner
                    shortcuts
                    settingsGroup("偏好") {
                        NavigationLink { GeneralSettings() } label: {
                            settingRow("常规", icon: "switch.2", tint: "4C72E8", detail: "外观与默认页面")
                        }
                        NavigationLink { TimingSettings() } label: {
                            settingRow("时间追踪", icon: "stopwatch.fill", tint: "F0A620", detail: "暂停规则与计时说明")
                        }
                        NavigationLink { InsightSettings() } label: {
                            settingRow("洞察", icon: "chart.bar.fill", tint: "8B62E8", detail: "周起始日与统计方式")
                        }
                    }
                    settingsGroup("数据") {
                        Button(action: exportData) {
                            settingRow("导出本地数据", icon: "square.and.arrow.up", tint: "1EAA78", detail: "JSON 备份")
                        }
                        NavigationLink { ArchiveSettings() } label: {
                            settingRow("归档", icon: "archivebox.fill", tint: "777775", detail: "已完成与专注记录")
                        }
                    }
                    settingsGroup("关于") {
                        NavigationLink { AboutScreen() } label: {
                            settingRow("关于 Flowline", icon: "info.circle.fill", tint: "3D9CFF", detail: "版本、隐私和致谢")
                        }
                    }
                    if !statusMessage.isEmpty {
                        Text(statusMessage).font(AppFonts.body(12, weight: .medium)).foregroundStyle(Palette.secondaryText)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
            .background(Palette.canvas)
            .toolbar(.hidden)
        }
        .frame(width: 600, height: 720)
        .background(Palette.canvas)
    }

    private var settingsHeader: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down").frame(width: 36, height: 36)
            }.buttonStyle(CalflowPressStyle())
            Text("设置").font(AppFonts.display(27))
            Spacer()
        }
        .padding(.top, 17)
    }

    private var banner: some View {
        HStack(spacing: 13) {
            Image(systemName: "sparkles")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color(hex: "E7A515"))
            VStack(alignment: .leading, spacing: 3) {
                Text("你的数据只保存在这台 Mac 上").font(AppFonts.body(14, weight: .semibold))
                Text("无需账户，没有订阅，也不会上传专注记录。")
                    .font(AppFonts.body(11)).foregroundStyle(Palette.secondaryText)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(height: 66)
        .background(Color(hex: "FFF6D8"))
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }

    private var shortcuts: some View {
        HStack(spacing: 13) {
            shortcut("计时规则", "pause.fill", "F0A620")
            shortcut("标签分组", "number.square.fill", "8761E8")
            shortcut("本地隐私", "lock.fill", "1EAA78")
        }
    }

    private func shortcut(_ title: String, _ icon: String, _ tint: String) -> some View {
        NavigationLink {
            if title == "计时规则" { TimingSettings() }
            else if title == "标签分组" { TagSettingsInfo() }
            else { PrivacyInfo() }
        } label: {
            VStack(spacing: 9) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(Color(hex: tint))
                Text(title).font(AppFonts.body(12, weight: .semibold)).foregroundStyle(Palette.text)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .calflowCard(radius: 13)
        }.buttonStyle(CalflowPressStyle())
    }

    private func settingsGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(AppFonts.body(12, weight: .semibold)).foregroundStyle(Palette.secondaryText).padding(.leading, 4)
            VStack(spacing: 0) { content() }
                .calflowCard(radius: 13)
        }
    }

    private func settingRow(_ title: String, icon: String, tint: String, detail: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 31, height: 31).background(Color(hex: tint)).clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(AppFonts.body(14, weight: .semibold)).foregroundStyle(Palette.text)
                Text(detail).font(AppFonts.body(10)).foregroundStyle(Palette.secondaryText)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.tertiaryText)
        }
        .padding(.horizontal, 14)
        .frame(height: 59)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Divider().padding(.leading, 58).overlay(Palette.line) }
    }

    private func exportData() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Flowline-数据.json"
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try store.exportData(to: url)
                statusMessage = "已导出到 \(url.lastPathComponent)"
            } catch {
                statusMessage = "导出失败：\(error.localizedDescription)"
            }
        }
    }
}

private struct SettingsDetail<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) { content }
                .foregroundStyle(Palette.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(26)
        }
            .navigationTitle(title)
            .background(Palette.canvas)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct GeneralSettings: View {
    @AppStorage("launchTab") private var launchTab = "今天"
    @AppStorage("reduceMotion") private var reduceMotion = false
    var body: some View {
        SettingsDetail("常规") {
            Picker("启动时打开", selection: $launchTab) { ForEach(MainTab.allCases.map(\.rawValue), id: \.self) { Text($0) } }
            Toggle("减少动画", isOn: $reduceMotion)
            Text("Flowline 会记住窗口大小，并在下次启动时打开你选择的页面。")
                .font(AppFonts.body(12)).foregroundStyle(Palette.secondaryText)
        }
    }
}

private struct TimingSettings: View {
    var body: some View {
        SettingsDetail("时间追踪") {
            Label("暂停期间不会增加专注时间", systemImage: "checkmark.circle.fill")
                .font(AppFonts.body(16, weight: .semibold)).foregroundStyle(Color(hex: "1EAA78"))
            Text("点击暂停时，当前专注片段会立即封存。即使休息一小时，重新打开 App 或重启 Mac，这段休息也只会记为暂停，不会混进专注统计。")
                .font(AppFonts.body(14)).foregroundStyle(Palette.secondaryText).lineSpacing(5)
            Divider()
            Label("关盖待机不会结束计时", systemImage: "moon.zzz.fill")
                .font(AppFonts.body(15, weight: .semibold))
            Text("关盖前正在计时，待机期间继续算专注；关盖前已经手动暂停，待机期间继续算暂停。唤醒后保持同一条计时记录和原来的状态。")
                .font(AppFonts.body(13)).foregroundStyle(Palette.secondaryText).lineSpacing(5)
            Divider()
            Text("完成计时后，记录会同时保存实际专注时长和暂停时长，洞察页只汇总前者。")
                .font(AppFonts.body(13, weight: .medium))
        }
    }
}

private struct InsightSettings: View {
    @EnvironmentObject private var store: FlowStore
    var body: some View {
        SettingsDetail("洞察") {
            Toggle("每周从周一开始", isOn: $store.weekStartsMonday)
            Text("所有图表只统计专注时间，不统计暂停时间。")
                .font(AppFonts.body(13)).foregroundStyle(Palette.secondaryText)
            Text("凌晨 1:00 前的专注计入前一天，熬夜学习不会被拆成两天。")
                .font(AppFonts.body(13)).foregroundStyle(Palette.secondaryText)
        }
    }
}

private struct ArchiveSettings: View {
    @EnvironmentObject private var store: FlowStore
    var body: some View {
        SettingsDetail("归档") {
            Text("\(store.records.count) 条专注记录").font(AppFonts.display(23))
            Text("\(store.reminders.filter(\.isCompleted).count) 条已完成提醒")
                .font(AppFonts.body(14)).foregroundStyle(Palette.secondaryText)
            Text("为了避免误删，这里只提供查看；单条记录可在今天页面右键删除。")
                .font(AppFonts.body(12)).foregroundStyle(Palette.secondaryText)
        }
    }
}

private struct AboutScreen: View {
    var body: some View {
        SettingsDetail("关于 Flowline") {
            Text("Flowline").font(AppFonts.display(30))
            Text("2.1 · 考研学习版").font(AppFonts.body(13, weight: .semibold))
            Text("一款本地优先的专注计时与时间可视化工具。界面借鉴你熟悉的日历式工作流，但所有计时逻辑和数据层都独立实现。")
                .font(AppFonts.body(14)).foregroundStyle(Palette.secondaryText).lineSpacing(5)
        }
    }
}

private struct TagSettingsInfo: View {
    var body: some View { SettingsDetail("标签分组") { Text("可以从左侧筛选抽屉或洞察页右上角打开标签管理，新增、改名、自由选色或删除分组。") } }
}

private struct PrivacyInfo: View {
    var body: some View { SettingsDetail("本地隐私") { Text("所有数据保存在你的用户资料夹 Application Support/Flowline 中，不会上传网络。") } }
}
