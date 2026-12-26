import SwiftUI

struct ManualRecordEditor: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var note = ""
    @State private var groupID = UUID()
    @State private var start: Date
    @State private var end: Date
    @State private var saveError: String?

    init(date: Date, now: Date = Date()) {
        let calendar = Calendar.current
        // Start on the chosen statistical day; the user can change both full dates.
        let dayStart = calendar.startOfDay(for: date).addingTimeInterval(FlowStore.statsDayOffset)
        let proposedEnd = min(dayStart.addingTimeInterval(9 * 3600), now)
        _end = State(initialValue: proposedEnd)
        _start = State(initialValue: max(dayStart, proposedEnd.addingTimeInterval(-3600)))
    }

    private var validation: String? {
        store.manualRecordError(groupID: groupID, start: start, end: end)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("补录专注时间").font(AppFonts.display(23))
                    Text("记录已经完成的学习，会同步计入统计。")
                        .font(AppFonts.body(12)).foregroundStyle(Palette.secondaryText)
                }
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 32, height: 32) }
                    .buttonStyle(CalflowPressStyle()).accessibilityLabel("取消补录")
            }
            .padding(.bottom, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TextField("专注名称（可选）", text: $title)
                        .textFieldStyle(.plain).font(AppFonts.body(16, weight: .medium))
                        .padding(14).background(Palette.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.line))
                    SubjectPicker(selection: $groupID)
                    VStack(spacing: 14) {
                        DatePicker("开始", selection: $start, displayedComponents: [.date, .hourAndMinute])
                        Divider()
                        DatePicker("结束", selection: $end, displayedComponents: [.date, .hourAndMinute])
                    }
                    .datePickerStyle(.field).font(AppFonts.body(13))
                    .padding(16).calflowCard(radius: 12)

                    HStack(spacing: 7) {
                        Image(systemName: "clock")
                        Text("专注时长")
                        Spacer()
                        Text(max(0, end.timeIntervalSince(start)).compactDuration)
                            .font(AppFonts.body(17, weight: .semibold)).monospacedDigit()
                    }
                    .font(AppFonts.body(12)).foregroundStyle(Palette.text)
                    TextField("备注（可选）", text: $note, axis: .vertical)
                        .textFieldStyle(.plain).lineLimit(2...3).font(AppFonts.body(13))
                        .padding(14).background(Palette.chip.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    Text(saveError ?? validation ?? "补录时长不包含休息；有休息时请分段补录。")
                        .font(AppFonts.body(12)).foregroundStyle(validation != nil || saveError != nil ? Palette.warning : Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("manual-record-validation")
                }.padding(2)
            }
            .scrollIndicators(.hidden)
            HStack {
                Button("取消") { dismiss() }.buttonStyle(CalflowPressStyle())
                Spacer()
                Button("保存记录") {
                    saveError = store.addManualRecord(title: title, note: note, groupID: groupID, start: start, end: end)
                    if saveError == nil { dismiss() }
                }
                .buttonStyle(.borderedProminent).tint(Palette.text)
                .keyboardShortcut(.defaultAction).disabled(validation != nil)
                .accessibilityIdentifier("save-manual-record")
            }.padding(.top, 18)
        }
        .padding(26).frame(width: 510, height: 600).background(Palette.canvas)
        .onAppear { groupID = store.groups.first(where: \.isVisible)?.id ?? store.groups[0].id }
        .onChange(of: start) { _, _ in saveError = nil }
        .onChange(of: end) { _, _ in saveError = nil }
        .onChange(of: groupID) { _, _ in saveError = nil }
    }
}
