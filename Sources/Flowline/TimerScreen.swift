import SwiftUI
import AppKit

struct TimerScreen: View {
    @EnvironmentObject private var store: FlowStore
    @State private var noteIsOpen = false
    @State private var titleIsOpen = false
    @State private var soundEnabled = false
    @State private var draftNote = ""
    @State private var draftTitle = ""

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            if let timer = store.timer {
                VStack(spacing: 0) {
                    timerHeader(timer)
                    Spacer(minLength: 30)
                    titleBlock(timer)
                    Spacer().frame(height: 24)
                    TimerDial(
                        seconds: timer.focusedElapsed(at: timeline.date),
                        tint: store.group(for: timer.groupID).color,
                        isPaused: timer.isPaused
                    )
                    if timer.isPaused {
                        Text("休息中 · 暂停时间不计入专注")
                            .font(AppFonts.body(13, weight: .semibold))
                            .foregroundStyle(Color(hex: "F2A51F"))
                            .padding(.top, 19)
                    } else {
                        Text("专注时间")
                            .font(AppFonts.body(13, weight: .medium))
                            .foregroundStyle(Palette.secondaryText)
                            .padding(.top, 19)
                    }
                    Spacer(minLength: 24)
                    controls(timer)
                    Spacer().frame(height: 50)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Palette.canvas)
                .sheet(isPresented: $noteIsOpen) { noteEditor }
                .sheet(isPresented: $titleIsOpen) { titleEditor }
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            } else {
                StartFocusView()
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.hasTimer)
    }

    private func timerHeader(_ timer: FocusTimerEngine) -> some View {
        HStack {
            Color.clear.frame(width: 38, height: 38)

            Spacer()
            HStack(spacing: 7) {
                Circle()
                    .fill(timer.isPaused ? Color(hex: "F2A51F") : store.group(for: timer.groupID).color)
                    .frame(width: 7, height: 7)
                Text(timer.isPaused ? "已暂停" : "专注中")
                    .font(AppFonts.body(13, weight: .semibold))
            }
            .padding(.horizontal, 13)
            .frame(height: 31)
            .background(Palette.chip)
            .clipShape(Capsule())
            .animation(.easeInOut(duration: 0.25), value: timer.isPaused)
            Spacer()

            Button {
                soundEnabled.toggle()
                if soundEnabled { NSSound(named: "Submarine")?.play() }
            } label: {
                Image(systemName: soundEnabled ? "speaker.wave.2.fill" : "speaker.slash")
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 38, height: 38)
            }
            .buttonStyle(CalflowPressStyle())
            .help(soundEnabled ? "关闭提示音" : "开启提示音")
        }
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 25)
        .padding(.top, 18)
    }

    private func titleBlock(_ timer: FocusTimerEngine) -> some View {
        VStack(spacing: 9) {
            Button {
                draftTitle = timer.title
                titleIsOpen = true
            } label: {
                HStack(spacing: 8) {
                    Text(timer.title).font(AppFonts.display(25))
                    Image(systemName: "pencil")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.secondaryText)
                }
            }
            .buttonStyle(CalflowPressStyle())
            Menu {
                ForEach(store.groups) { group in
                    Button(group.name) { store.setTimerGroup(group.id) }
                }
            } label: {
                Text(store.group(for: timer.groupID).name)
                    .font(AppFonts.body(13, weight: .medium))
                    .foregroundStyle(store.group(for: timer.groupID).color)
                    .lineLimit(1)
            }
            .menuStyle(.borderlessButton).fixedSize()
            .help("修改当前专注科目")
        }
    }

    private func controls(_ timer: FocusTimerEngine) -> some View {
        HStack(spacing: 68) {
            controlButton(icon: "text.alignleft", title: timer.note.isEmpty ? "笔记" : "已记录") {
                draftNote = timer.note
                noteIsOpen = true
            }
            controlButton(icon: timer.isPaused ? "play.fill" : "pause.fill", title: timer.isPaused ? "继续" : "暂停") {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    if timer.isPaused { store.resumeTimer() } else { store.pauseTimer() }
                }
            }
            controlButton(icon: "stop.fill", title: "完成", destructive: true) {
                store.finishTimer()
            }
        }
    }

    private func controlButton(icon: String, title: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 54, height: 54)
                    .background(destructive ? Color(hex: "FFF0ED") : Palette.white)
                    .foregroundStyle(destructive ? Palette.warning : Palette.text)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.black.opacity(0.06)))
                    .shadow(color: .black.opacity(0.055), radius: 12, y: 5)
                Text(title)
                    .font(AppFonts.body(12, weight: .medium))
                    .foregroundStyle(destructive ? Palette.warning : Palette.secondaryText)
            }
        }
        .buttonStyle(CalflowPressStyle())
    }

    private var noteEditor: some View {
        VStack(spacing: 0) {
            HStack {
                Button { noteIsOpen = false } label: {
                    Image(systemName: "chevron.down").frame(width: 34, height: 34)
                }.buttonStyle(CalflowPressStyle())
                Spacer()
                Text("专注笔记").font(AppFonts.display(19))
                Spacer()
                Button("保存") {
                    store.setTimerNote(draftNote)
                    noteIsOpen = false
                }
                .buttonStyle(CalflowPressStyle())
                .font(AppFonts.body(14, weight: .semibold))
            }
            .padding(20)
            TextEditor(text: $draftNote)
                .font(AppFonts.body(16))
                .scrollContentBackground(.hidden)
                .padding(22)
                .background(Color(hex: "F7F7F5"))
                .clipShape(RoundedRectangle(cornerRadius: 13))
                .padding(20)
        }
        .frame(width: 500, height: 370)
        .background(Palette.canvas)
    }

    private var titleEditor: some View {
        VStack(spacing: 22) {
            Text("修改专注名称").font(AppFonts.display(20))
            TextField("专注名称", text: $draftTitle)
                .textFieldStyle(.plain)
                .font(AppFonts.body(18, weight: .semibold))
                .padding(14)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            HStack {
                Button("取消") { titleIsOpen = false }
                Spacer()
                Button("保存") {
                    store.setTimerTitle(draftTitle)
                    titleIsOpen = false
                }
                .keyboardShortcut(.defaultAction)
            }
            .font(AppFonts.body(14, weight: .semibold))
        }
        .padding(28)
        .frame(width: 410)
    }
}

private struct TimerDial: View {
    let seconds: TimeInterval
    let tint: Color
    let isPaused: Bool

    private var hours: Int { max(0, Int(seconds)) / 3600 }
    private var minutes: Int { (max(0, Int(seconds)) % 3600) / 60 }
    private var remainder: Int { max(0, Int(seconds)) % 60 }

    var body: some View {
        ZStack {
            Circle()
                .fill(Palette.white)
                .overlay(Circle().stroke(Color.black.opacity(0.055), lineWidth: 1))
                .shadow(color: (isPaused ? Color.black : tint).opacity(isPaused ? 0.045 : 0.13), radius: 24, y: 8)

            ForEach(0..<60, id: \.self) { index in
                let reached = !isPaused && index < remainder
                Capsule()
                    .fill(reached ? tint : (index % 5 == 0 ? Palette.secondaryText.opacity(0.72) : Palette.tertiaryText.opacity(0.52)))
                    .frame(width: reached || index % 5 == 0 ? 2 : 1, height: index % 5 == 0 ? 9 : 5)
                    .offset(y: -137)
                    .rotationEffect(.degrees(Double(index) * 6))
                    .animation(.easeOut(duration: 0.35), value: reached)
            }

            // 秒点沿表盘外圈匀速走动
            Circle()
                .fill(isPaused ? Color(hex: "F2A51F") : tint)
                .frame(width: 7, height: 7)
                .offset(y: -137)
                .rotationEffect(.degrees(Double(remainder) * 6))
                .animation(isPaused ? nil : .spring(response: 0.45, dampingFraction: 0.8), value: remainder)
                .shadow(color: (isPaused ? Color(hex: "F2A51F") : tint).opacity(0.5), radius: 4)

            VStack(spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    timeUnit(String(format: "%02d", hours), "时")
                    Text(":")
                        .font(AppFonts.display(48, weight: .semibold))
                        .foregroundStyle(Palette.tertiaryText)
                        .opacity(isPaused ? 0.4 : 1)
                    timeUnit(String(format: "%02d", minutes), "分")
                }
                Text(String(format: "%02d 秒", remainder))
                    .font(AppFonts.body(13, weight: .semibold))
                    .foregroundStyle(isPaused ? Color(hex: "F2A51F") : tint)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.3), value: remainder)
            }
        }
        .frame(width: 300, height: 300)
        .scaleEffect(isPaused ? 0.965 : 1)
        .saturation(isPaused ? 0.35 : 1)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isPaused)
    }

    private func timeUnit(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(AppFonts.display(58, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.text)
                .contentTransition(.numericText())
                .animation(.snappy(duration: 0.35), value: value)
            Text(label)
                .font(AppFonts.body(11, weight: .medium))
                .foregroundStyle(Palette.secondaryText)
        }
    }
}

private struct StartFocusView: View {
    @EnvironmentObject private var store: FlowStore
    @State private var title = ""
    @State private var groupID: UUID?
    @FocusState private var titleFocused: Bool

    private var selectedGroup: CalendarGroup {
        store.groups.first(where: { $0.id == groupID }) ?? store.groups[0]
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            Image(systemName: "stopwatch")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(selectedGroup.color)
                .padding(.bottom, 22)
                .animation(.easeInOut(duration: 0.25), value: groupID)

            Text("开始一段专注")
                .font(AppFonts.display(26))
                .foregroundStyle(Palette.text)

            TextField("准备专注什么？", text: $title)
                .textFieldStyle(.plain)
                .font(AppFonts.body(17, weight: .medium))
                .multilineTextAlignment(.center)
                .focused($titleFocused)
                .onSubmit(start)
                .frame(width: 330)
                .padding(.vertical, 13)
                .background(Palette.white)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(titleFocused ? selectedGroup.color.opacity(0.55) : Color.black.opacity(0.07), lineWidth: 1.5)
                }
                .animation(.easeInOut(duration: 0.2), value: titleFocused)
                .padding(.top, 26)

            ScrollView {
                SubjectPicker(selection: Binding(
                    get: { selectedGroup.id },
                    set: { groupID = $0 }
                ))
                .padding(2)
            }
            .scrollIndicators(.automatic)
            .frame(width: 440, height: min(210, 54 + CGFloat((store.groups.count + 3) / 4) * 48))
            .padding(.top, 16)

            Button(action: start) {
                HStack(spacing: 9) {
                    Image(systemName: "play.fill").font(.system(size: 13, weight: .bold))
                    Text("开始专注").font(AppFonts.body(15, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 34)
                .frame(height: 48)
                .background(Color.black)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.16), radius: 12, y: 5)
            }
            .buttonStyle(CalflowPressStyle())
            .keyboardShortcut(.defaultAction)
            .padding(.top, 34)

            Text("暂停不计入专注时间 · 待机也会继续计时")
                .font(AppFonts.body(11))
                .foregroundStyle(Palette.tertiaryText)
                .padding(.top, 15)

            Spacer()
            Spacer().frame(height: 30)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.canvas)
        .onAppear { groupID = groupID ?? store.groups.first?.id }
    }

    private func start() {
        store.startTimer(title: title, groupID: selectedGroup.id)
        title = ""
    }
}
