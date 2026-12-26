import SwiftUI

struct TodayScreen: View {
    @EnvironmentObject private var store: FlowStore

    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 0) {
                BucketSection(bucket: .unscheduled, compact: true)
                Spacer().frame(height: 72)
                Button {
                    store.tab = .insight
                    store.insightSection = .time
                    store.insightPeriod = .day
                    store.insightDate = store.selectedDate
                } label: {
                    HStack(spacing: 5) {
                        Text(Calendar.current.isDate(store.selectedDate, inSameDayAs: store.statsToday) ? "查看今天回顾" : "查看当日回顾")
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                    }
                    .font(AppFonts.body(14, weight: .medium))
                    .foregroundStyle(Palette.secondaryText)
                }
                .buttonStyle(CalflowPressStyle())
                .frame(maxWidth: .infinity)
                Spacer()
            }
            .frame(maxWidth: .infinity)

            ScrollView {
                VStack(spacing: 26) {
                    BucketSection(bucket: .morning)
                    BucketSection(bucket: .afternoon)
                    BucketSection(bucket: .evening)
                }
                .padding(.bottom, 94)
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }
}

private struct BucketSection: View {
    @EnvironmentObject private var store: FlowStore
    let bucket: DayBucket
    var compact = false
    @State private var expanded = true

    private var reminders: [ReminderItem] {
        store.reminders(on: store.selectedDate, bucket: bucket)
    }

    private var records: [FocusRecord] {
        guard bucket != .unscheduled else { return [] }
        return store.records(on: store.selectedDate).filter { record in
            let hour = Calendar.current.component(.hour, from: record.startedAt)
            switch bucket {
            case .morning: return hour >= 1 && hour < 12
            case .afternoon: return hour >= 12 && hour < 18
            // 凌晨 1 点前开始的记录属于前一统计日,归入晚上
            case .evening: return hour >= 18 || hour < 1
            case .unscheduled: return false
            }
        }
    }

    private var count: Int { reminders.count + records.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: bucket.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(bucket.tint)
                    .frame(width: 17)
                Text(bucket.title).font(AppFonts.body(16, weight: .semibold))
                Text("\(count)").font(AppFonts.body(14)).foregroundStyle(Palette.secondaryText)
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) { expanded.toggle() }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(expanded ? 0 : -90))
                        .foregroundStyle(Palette.secondaryText)
                }
                .buttonStyle(CalflowPressStyle())
                Spacer()
                Button {
                    if bucket == .unscheduled {
                        store.openReminderComposer(date: store.selectedDate, bucket: bucket)
                    } else {
                        store.manualRecordDate = store.selectedDate
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(Palette.text.opacity(0.8))
                        .frame(width: 27, height: 27)
                }
                .buttonStyle(CalflowPressStyle())
                .help(bucket == .unscheduled ? "添加提醒" : "补录专注时间")
            }

            if expanded {
                VStack(spacing: 8) {
                    ForEach(reminders) {
                        ReminderRow(reminder: $0)
                            .transition(.opacity.combined(with: .offset(y: -8)).combined(with: .scale(scale: 0.98)))
                    }
                    ForEach(records) {
                        RecordCard(record: $0)
                            .transition(.opacity.combined(with: .offset(y: -8)).combined(with: .scale(scale: 0.98)))
                    }
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.82), value: count)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, minHeight: compact ? 40 : 74, alignment: .topLeading)
    }
}

struct ReminderRow: View {
    @EnvironmentObject private var store: FlowStore
    let reminder: ReminderItem

    var body: some View {
        HStack(spacing: 10) {
            Button { store.toggleReminder(reminder) } label: {
                Image(systemName: reminder.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundStyle(reminder.isCompleted ? store.group(for: reminder.groupID).color : Palette.tertiaryText)
            }
            .buttonStyle(CalflowPressStyle())

            VStack(alignment: .leading, spacing: 3) {
                Text(reminder.title)
                    .font(AppFonts.body(14, weight: .medium))
                    .strikethrough(reminder.isCompleted)
                if !reminder.note.isEmpty {
                    Text(reminder.note)
                        .font(AppFonts.body(11))
                        .foregroundStyle(Palette.secondaryText)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(reminder.isCompleted ? Palette.secondaryText : Palette.text)

            Spacer()

            Button { store.startTimer(from: reminder) } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 25, height: 25)
                    .background(Palette.text.opacity(0.86))
                    .clipShape(Circle())
            }
            .buttonStyle(CalflowPressStyle())
            .help("开始计时")
        }
        .padding(.horizontal, 12)
        .frame(height: reminder.note.isEmpty ? 43 : 50)
        .background(Color(hex: "FAFAF8"))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .contextMenu {
            Button("加入到今天") { store.moveReminderToToday(reminder) }
            Button("删除", role: .destructive) { store.deleteReminder(reminder) }
        }
    }
}

struct RecordCard: View {
    @EnvironmentObject private var store: FlowStore
    let record: FocusRecord
    @State private var isEditing = false

    var body: some View {
        Button { isEditing = true } label: {
            HStack(spacing: 12) {
                Capsule()
                    .fill(store.group(for: record.groupID).color)
                    .frame(width: 3, height: 39)
                VStack(alignment: .leading, spacing: 4) {
                    Text(record.title).font(AppFonts.body(15, weight: .semibold))
                    Text(record.focusedSeconds.compactDuration)
                        .font(AppFonts.body(12))
                        .foregroundStyle(Palette.secondaryText)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(record.startedAt.formatted(date: .omitted, time: .shortened))
                    Text(record.endedAt.formatted(date: .omitted, time: .shortened))
                        .foregroundStyle(Palette.secondaryText.opacity(0.75))
                }
                .font(AppFonts.body(11, weight: .medium))
                .foregroundStyle(Palette.secondaryText)
            }
            .padding(.horizontal, 14)
            .frame(height: 63)
            .background(Color(hex: "FAFAF9"))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(CalflowPressStyle())
        .help("点击编辑")
        .contextMenu {
            Text("暂停 \(record.pausedSeconds.compactDuration)")
            Button("编辑") { isEditing = true }
            Button("删除", role: .destructive) { store.deleteRecord(record) }
        }
        .sheet(isPresented: $isEditing) {
            RecordEditor(record: record).environmentObject(store)
        }
    }
}

struct RecordEditor: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: FocusRecord

    init(record: FocusRecord) {
        _draft = State(initialValue: record)
    }

    private var duration: TimeInterval { max(0, draft.endedAt.timeIntervalSince(draft.startedAt)) }
    private var paused: TimeInterval { min(max(0, draft.pausedSeconds), duration) }
    private var focused: TimeInterval { max(0, duration - paused) }

    var body: some View {
        VStack(alignment: .leading, spacing: 19) {
            HStack {
                Text("编辑专注记录").font(AppFonts.display(21))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").frame(width: 30, height: 30)
                }
                .buttonStyle(CalflowPressStyle())
            }

            TextField("专注名称", text: $draft.title)
                .textFieldStyle(.plain)
                .font(AppFonts.body(16, weight: .semibold))
                .padding(13)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            Picker("科目", selection: $draft.groupID) {
                ForEach(store.groups) { group in
                    Text(group.name).tag(group.id)
                }
            }
            .font(AppFonts.body(13))

            VStack(spacing: 11) {
                HStack {
                    Text("开始").font(AppFonts.body(13, weight: .medium)).frame(width: 40, alignment: .leading)
                    Spacer()
                    DatePicker("", selection: $draft.startedAt, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }
                Divider().overlay(Palette.line)
                HStack {
                    Text("结束").font(AppFonts.body(13, weight: .medium)).frame(width: 40, alignment: .leading)
                    Spacer()
                    DatePicker("", selection: $draft.endedAt, in: draft.startedAt..., displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }
            }
            .padding(14)
            .background(Palette.white)
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.black.opacity(0.06)))

            HStack(spacing: 16) {
                Label("专注 \(focused.compactDuration)", systemImage: "stopwatch.fill")
                    .foregroundStyle(Color(hex: "1EAA78"))
                Label("暂停 \(paused.compactDuration)", systemImage: "pause.circle")
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
            }
            .font(AppFonts.body(12, weight: .semibold))
            .contentTransition(.numericText())
            .animation(.snappy(duration: 0.25), value: focused)

            HStack {
                Button("删除", role: .destructive) {
                    store.deleteRecord(draft)
                    dismiss()
                }
                .buttonStyle(CalflowPressStyle())
                .font(AppFonts.body(13, weight: .semibold))
                .foregroundStyle(Palette.warning)
                Spacer()
                Button("保存") {
                    store.updateRecord(draft)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(.black)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(26)
        .frame(width: 460)
        .background(Palette.canvas)
    }
}
