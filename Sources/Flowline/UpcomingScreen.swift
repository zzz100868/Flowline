import SwiftUI

struct UpcomingScreen: View {
    @EnvironmentObject private var store: FlowStore
    @AppStorage("flowline.weeklyFocus") private var weeklyFocus = ""
    @State private var focusExpanded = true
    @State private var editingFocus = false

    private var weekDates: [Date] {
        let calendar = store.statsCalendar
        let start = calendar.dateInterval(of: .weekOfYear, for: store.statsToday)?.start ?? store.statsToday
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        VStack(spacing: 0) {
            weeklyFocusHeader

            GeometryReader { proxy in
                let columnWidth = proxy.size.width / 4
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        todoCell.frame(width: columnWidth)
                        ForEach(Array(weekDates.prefix(3)), id: \.self) { WeekCell(date: $0).frame(width: columnWidth) }
                    }
                    .frame(maxHeight: .infinity)
                    HStack(spacing: 0) {
                        ForEach(Array(weekDates.suffix(4)), id: \.self) { WeekCell(date: $0).frame(width: columnWidth) }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
        }
    }

    private var weeklyFocusHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "figure.mind.and.body").font(.system(size: 13, weight: .semibold))
                Text("本周重点").font(AppFonts.body(14, weight: .semibold))
                Button { editingFocus.toggle() } label: {
                    Image(systemName: "pencil").font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(CalflowPressStyle())
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { focusExpanded.toggle() }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(focusExpanded ? 0 : -90))
                }
                .buttonStyle(CalflowPressStyle())
            }
            if focusExpanded {
                if editingFocus {
                    TextField("这周你将专注于什么？", text: $weeklyFocus)
                        .textFieldStyle(.plain)
                        .font(AppFonts.body(13))
                        .onSubmit { editingFocus = false }
                } else {
                    Text(weeklyFocus.isEmpty ? "想一想你的目标和上周的反思——这周你将专注于什么？" : weeklyFocus)
                        .font(AppFonts.body(13))
                        .foregroundStyle(Palette.secondaryText.opacity(0.72))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Palette.canvas)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 13)
        .padding(.bottom, 6)
    }

    private var todoCell: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "archivebox.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.secondaryText)
                Text("To-dos").font(AppFonts.body(14, weight: .semibold))
                Spacer()
                Button { store.openReminderComposer(date: nil, bucket: .unscheduled) } label: { Image(systemName: "plus") }
                    .buttonStyle(CalflowPressStyle())
            }
            ForEach(store.reminders(on: nil).filter { !$0.isCompleted }.prefix(7)) { reminder in
                CompactWeekRow(title: reminder.title, time: nil, color: store.group(for: reminder.groupID).color)
            }
            Spacer()
        }
        .padding(13)
        .overlay(alignment: .trailing) { Divider().overlay(Palette.line) }
        .overlay(alignment: .bottom) { Divider().overlay(Palette.line) }
    }
}

private struct WeekCell: View {
    @EnvironmentObject private var store: FlowStore
    let date: Date

    private var dayRecords: [FocusRecord] { store.records(on: date) }
    private var dayReminders: [ReminderItem] { store.reminders(on: date).filter { !$0.isCompleted } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(date.formatted(.dateTime.weekday(.abbreviated)))
                Text("\(Calendar.current.component(.day, from: date))")
                    .foregroundStyle(date.dayStart == store.statsToday ? .white : Palette.text)
                    .padding(.horizontal, date.dayStart == store.statsToday ? 9 : 0)
                    .padding(.vertical, date.dayStart == store.statsToday ? 3 : 0)
                    .background(date.dayStart == store.statsToday ? Color(hex: "484846") : .clear)
                    .clipShape(Capsule())
                Spacer()
                Button { store.openReminderComposer(date: date, bucket: .unscheduled) } label: { Image(systemName: "plus") }
                    .buttonStyle(CalflowPressStyle())
            }
            .font(AppFonts.body(13, weight: .semibold))

            ForEach(dayRecords.prefix(6)) { record in
                CompactWeekRow(
                    title: record.title,
                    time: record.startedAt.formatted(date: .omitted, time: .shortened),
                    color: store.group(for: record.groupID).color
                )
            }
            ForEach(dayReminders.prefix(max(0, 7 - dayRecords.count))) { reminder in
                CompactWeekRow(title: reminder.title, time: nil, color: store.group(for: reminder.groupID).color)
            }
            Spacer()
        }
        .padding(12)
        .overlay(alignment: .trailing) { Divider().overlay(Palette.line) }
        .overlay(alignment: .bottom) { Divider().overlay(Palette.line) }
    }
}

private struct CompactWeekRow: View {
    let title: String
    let time: String?
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Capsule().fill(color).frame(width: 3, height: 13)
            if let time { Text(time).foregroundStyle(Palette.secondaryText) }
            Text(title).lineLimit(1)
        }
        .font(AppFonts.body(11))
    }
}
