import SwiftUI

struct EntryComposer: View {
    @EnvironmentObject private var store: FlowStore
    let context: ComposerContext

    @State private var title = ""
    @State private var note = ""
    @State private var groupID: UUID?
    @State private var date: Date
    @State private var bucket: DayBucket
    @State private var hasDate: Bool

    init(context: ComposerContext) {
        self.context = context
        _date = State(initialValue: context.date ?? Date())
        _bucket = State(initialValue: context.bucket)
        _hasDate = State(initialValue: context.date != nil)
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            VStack(alignment: .leading, spacing: 15) {
                TextField(context.mode == .timer ? "准备专注什么？" : "添加一个提醒", text: $title)
                    .textFieldStyle(.plain)
                    .font(AppFonts.display(24, weight: .semibold))
                TextField("添加备注…", text: $note)
                    .textFieldStyle(.plain)
                    .font(AppFonts.body(14))
                    .foregroundStyle(Palette.secondaryText)
                Divider().overlay(Palette.line)
                if context.mode == .reminder { scheduling }
            }
            .padding(.horizontal, 28)
            .padding(.top, 18)
            Spacer()
            bottomBar
        }
        .frame(width: 500, height: context.mode == .reminder ? 400 : 315)
        .background(Palette.canvas)
        .onAppear { groupID = groupID ?? store.groups.first?.id }
    }

    private var topBar: some View {
        HStack {
            ZStack {
                Circle()
                    .fill(Color(hex: "D9EAFF"))
                    .frame(width: 39, height: 39)
                    .offset(x: -9)
                Circle()
                    .fill(Color(hex: "3D9CFF"))
                    .frame(width: 39, height: 39)
                    .offset(x: 9)
                Image(systemName: context.mode == .timer ? "stopwatch.fill" : "calendar")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .offset(x: 9)
            }
            .frame(width: 62)

            Menu {
                ForEach(store.groups) { group in
                    Button(group.name) { groupID = group.id }
                }
            } label: {
                HStack(spacing: 6) {
                    Circle().fill(selectedGroup.color).frame(width: 8, height: 8)
                    Text(selectedGroup.name).font(AppFonts.body(13, weight: .semibold))
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(Palette.text)
                .frame(minHeight: 40)
                .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()
            Button { store.composer = nil } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(CalflowPressStyle())
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
    }

    private var scheduling: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 8) {
                ForEach([DayBucket.unscheduled, .morning, .afternoon, .evening]) { value in
                    chip(value.title, selected: bucket == value) { bucket = value }
                }
            }
            HStack(spacing: 8) {
                chip("今天", selected: hasDate && date.dayStart == store.statsToday) {
                    date = store.statsToday; hasDate = true
                }
                chip("明天", selected: hasDate && date.dayStart == tomorrow) {
                    date = tomorrow; hasDate = true
                }
                chip("本周", selected: hasDate && date.dayStart == endOfWeek) {
                    date = endOfWeek; hasDate = true
                }
                chip("下周", selected: hasDate && date.dayStart == startOfNextWeek) {
                    date = startOfNextWeek; hasDate = true
                }
                chip("无日期", selected: !hasDate) { hasDate = false }
            }
        }
    }

    private func chip(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(AppFonts.body(12, weight: .medium))
                .foregroundStyle(selected ? Palette.text : Palette.secondaryText)
                .padding(.horizontal, 12)
                .frame(height: 31)
                .background(selected ? Palette.chip : Color.clear)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(selected ? Color.clear : Palette.line))
        }
        .buttonStyle(CalflowPressStyle())
    }

    private var bottomBar: some View {
        HStack(spacing: 15) {
            if context.mode == .reminder {
                if hasDate {
                    DatePicker("", selection: $date, displayedComponents: [.date])
                        .labelsHidden()
                        .datePickerStyle(.field)
                } else {
                    Button { hasDate = true; date = Date() } label: {
                        Label("选择日期", systemImage: "calendar")
                    }
                    .buttonStyle(CalflowPressStyle())
                    .font(AppFonts.body(12, weight: .medium))
                    .foregroundStyle(Palette.secondaryText)
                }
                Spacer()
                Text(bucket.title)
                    .font(AppFonts.body(12, weight: .medium))
                    .foregroundStyle(Palette.secondaryText)
            } else {
                Label("暂停不计入专注时间", systemImage: "pause.circle")
                    .font(AppFonts.body(12, weight: .medium))
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
            }

            Button(action: submit) {
                Image(systemName: "arrow.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Color.black)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
            }
            .buttonStyle(CalflowPressStyle())
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 25)
        .padding(.bottom, 23)
    }

    private var selectedGroup: CalendarGroup {
        store.groups.first(where: { $0.id == groupID }) ?? store.groups[0]
    }

    private var tomorrow: Date {
        store.statsCalendar.date(byAdding: .day, value: 1, to: store.statsToday) ?? store.statsToday
    }

    private var endOfWeek: Date {
        guard let interval = store.statsCalendar.dateInterval(of: .weekOfYear, for: store.statsToday) else { return store.statsToday }
        return store.statsCalendar.date(byAdding: .day, value: -1, to: interval.end)?.dayStart ?? store.statsToday
    }

    private var startOfNextWeek: Date {
        store.statsCalendar.dateInterval(of: .weekOfYear, for: store.statsToday)?.end.dayStart ?? tomorrow
    }

    private func submit() {
        guard let groupID = groupID ?? store.groups.first?.id else { return }
        switch context.mode {
        case .timer:
            store.startTimer(title: title, note: note, groupID: groupID)
        case .reminder:
            store.addReminder(title: title, note: note, groupID: groupID, date: hasDate ? date : nil, bucket: bucket)
        }
    }
}
