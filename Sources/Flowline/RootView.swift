import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage("reduceMotion") private var reduceMotion = false

    var body: some View {
        ZStack(alignment: .leading) {
            Palette.canvas.ignoresSafeArea()

            Group {
                switch store.route {
                case .upcoming: UpcomingRoute()
                case .inbox: InboxScreen()
                case .tags: TagManagementScreen()
                default: MainShell()
                }
            }
            .transition(.opacity)

            if store.drawerIsOpen && store.route == nil {
                Color.black.opacity(0.24)
                    .ignoresSafeArea()
                    .onTapGesture { closeDrawer() }
                    .transition(.opacity)

                CalendarDrawer()
                    .frame(width: 400)
                    .transition(.move(edge: .leading))
            }

            if store.hasTimer && store.route == nil && store.tab != .timer {
                FloatingTimerPill()
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            if let warning = store.persistenceWarning {
                HStack(spacing: 9) {
                    Image(systemName: "exclamationmark.shield.fill")
                    Text(warning)
                }
                .font(AppFonts.body(12, weight: .semibold))
                .foregroundStyle(Color(hex: "8A5B00"))
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(Color(hex: "FFF2C7"))
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 10)
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: store.tab)
        .animation(.spring(response: 0.38, dampingFraction: 0.88), value: store.drawerIsOpen)
        .animation(.easeInOut(duration: 0.22), value: store.route?.id)
        .buttonStyle(CalflowPressStyle())
        .transaction { transaction in
            if reduceMotion || systemReduceMotion {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
        .sheet(item: $store.composer) { context in
            EntryComposer(context: context)
                .environmentObject(store)
        }
        .sheet(isPresented: settingsBinding) {
            SettingsScreen()
                .environmentObject(store)
        }
        .sheet(isPresented: Binding(
            get: { store.manualRecordDate != nil },
            set: { if !$0 { store.manualRecordDate = nil } }
        )) {
            ManualRecordEditor(date: store.manualRecordDate ?? store.selectedDate)
                .environmentObject(store)
        }
    }

    private var settingsBinding: Binding<Bool> {
        Binding(
            get: { store.route == .settings },
            set: { if !$0 { store.route = nil } }
        )
    }

    private func closeDrawer() {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.9)) { store.drawerIsOpen = false }
    }
}

private struct MainShell: View {
    @EnvironmentObject private var store: FlowStore

    var body: some View {
        VStack(spacing: 0) {
            if store.tab != .timer {
                MainHeader()
                if store.tab == .today { WeekStrip() }
                Divider().overlay(Palette.line)
            }

            Group {
                switch store.tab {
                case .today:
                    TodayScreen()
                        .transition(.opacity.combined(with: .offset(y: 10)))
                case .todo:
                    StudyListScreen()
                        .transition(.opacity.combined(with: .offset(y: 10)))
                case .timer:
                    TimerScreen()
                        .transition(.opacity.combined(with: .scale(scale: 0.985)))
                case .insight:
                    InsightScreen()
                        .transition(.opacity.combined(with: .offset(y: 10)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            BottomNavigation()
        }
    }
}

private struct UpcomingRoute: View {
    @EnvironmentObject private var store: FlowStore

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { store.route = nil } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(CalflowPressStyle())
                .help("返回")

                Text("本周").font(AppFonts.display(27))
                Text(store.statsToday.formatted(.dateTime.month(.defaultDigits)))
                Text("\(store.statsCalendar.component(.weekOfYear, from: store.statsToday))周")
                Spacer()

                Button { store.route = .inbox } label: {
                    Image(systemName: "tray")
                        .font(.system(size: 22, weight: .medium))
                }
                .buttonStyle(CalflowPressStyle())
                .accessibilityLabel("加入到今天")
            }
            .foregroundStyle(Palette.text)
            .padding(.horizontal, 27)
            .padding(.top, 17)
            .padding(.bottom, 12)

            UpcomingScreen()
        }
        .background(Palette.canvas)
    }
}

private struct MainHeader: View {
    @EnvironmentObject private var store: FlowStore
    @State private var showingDatePicker = false

    var body: some View {
        HStack(spacing: 17) {
            Button {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.9)) { store.drawerIsOpen = true }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 20, weight: .medium))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(CalflowPressStyle())
            .accessibilityLabel("日历筛选")

            HStack(spacing: 11) {
                if store.tab == .today {
                    Button { showingDatePicker.toggle() } label: {
                        HStack(spacing: 7) {
                            Text(todayTitle)
                                .font(AppFonts.display(27))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Palette.secondaryText)
                        }
                        .frame(minHeight: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CalflowPressStyle())
                    .help("选择日期")
                    .popover(isPresented: $showingDatePicker, arrowEdge: .top) {
                        VStack(spacing: 12) {
                            DatePicker(
                                "选择日期",
                                selection: Binding(
                                    get: { store.selectedDate },
                                    set: { store.selectedDate = $0.dayStart }
                                ),
                                displayedComponents: .date
                            )
                            .datePickerStyle(.graphical)
                            .labelsHidden()

                            Button("回到今天") {
                                store.selectedDate = store.statsToday
                                showingDatePicker = false
                            }
                            .buttonStyle(CalflowPressStyle())
                            .font(AppFonts.body(13, weight: .semibold))
                        }
                        .padding(16)
                    }
                } else {
                    Text(store.tab.rawValue)
                        .font(AppFonts.display(27))
                }
                if store.tab == .today {
                    let focused = store.focusedSeconds(on: store.selectedDate)
                    if focused > 0 {
                        Text("已专注 \(focused.compactDuration)")
                            .font(AppFonts.body(12, weight: .semibold))
                            .foregroundStyle(Palette.secondaryText)
                            .padding(.horizontal, 11)
                            .frame(height: 27)
                            .background(Palette.chip)
                            .clipShape(Capsule())
                            .contentTransition(.numericText())
                            .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                }
            }
            .foregroundStyle(Palette.text)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: store.records.count)

            Spacer()

            switch store.tab {
            case .today, .timer:
                Button { store.route = .upcoming } label: {
                    Image(systemName: "calendar")
                        .font(.system(size: 22, weight: .medium))
                }
                .buttonStyle(CalflowPressStyle())
                .accessibilityLabel("本周计划")

                Button { store.route = .inbox } label: {
                    Image(systemName: "tray")
                        .font(.system(size: 22, weight: .medium))
                }
                .buttonStyle(CalflowPressStyle())
                .accessibilityLabel("加入到今天")

            case .todo:
                Button { store.route = .settings } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 22, weight: .medium))
                }
                .buttonStyle(CalflowPressStyle())
                .accessibilityLabel("设置")

            case .insight:
                Button { store.route = .tags } label: {
                    Image(systemName: "number.square")
                        .font(.system(size: 22, weight: .medium))
                }
                .buttonStyle(CalflowPressStyle())
                .accessibilityLabel("标签管理")

                Button { store.route = .settings } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 22, weight: .medium))
                }
                .buttonStyle(CalflowPressStyle())
                .accessibilityLabel("设置")
            }
        }
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 27)
        .padding(.top, 17)
        .padding(.bottom, store.tab == .today ? 8 : 17)
    }

    private var todayTitle: String {
        Calendar.current.isDate(store.selectedDate, inSameDayAs: store.statsToday)
            ? "今天"
            : store.selectedDate.formatted(.dateTime.month().day())
    }
}

private struct WeekStrip: View {
    @EnvironmentObject private var store: FlowStore

    private var weekDates: [Date] {
        let calendar = store.statsCalendar
        let start = calendar.dateInterval(of: .weekOfYear, for: store.selectedDate)?.start ?? store.selectedDate
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(weekDates, id: \.self) { date in
                let isSelected = Calendar.current.isDate(date, inSameDayAs: store.selectedDate)
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { store.selectedDate = date.dayStart }
                } label: {
                    ZStack {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Palette.chip)
                                .frame(width: 54, height: 64)
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.black.opacity(0.065), lineWidth: 1)
                                .frame(width: 54, height: 64)
                        }
                        VStack(spacing: 7) {
                            Text(date.formatted(.dateTime.weekday(.narrow)))
                                .font(AppFonts.body(13, weight: .medium))
                            Text("\(Calendar.current.component(.day, from: date))")
                                .font(AppFonts.body(15, weight: isSelected ? .semibold : .regular))
                        }
                        .foregroundStyle(isSelected ? Palette.text : Palette.secondaryText.opacity(0.68))
                    }
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CalflowPressStyle())
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 46)
        .padding(.bottom, 35)
    }
}

private struct BottomNavigation: View {
    @EnvironmentObject private var store: FlowStore
    @Namespace private var indicator

    var body: some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: 52) {
                navButton(.today, icon: "house.fill")
                navButton(.todo, icon: "checklist")
                navButton(.timer, icon: "stopwatch.fill")
                navButton(.insight, icon: "chart.bar.fill")
            }
            .frame(maxWidth: .infinity)

            if store.tab == .today {
                Button {
                    store.manualRecordDate = store.selectedDate
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .regular))
                        .foregroundStyle(.white)
                        .frame(width: 54, height: 54)
                        .background(Color.black)
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.13), radius: 12, y: 5)
                }
                .buttonStyle(CalflowPressStyle())
                .help("补录专注时间")
                .accessibilityLabel("补录专注时间")
                .padding(.trailing, 29)
                .offset(y: -66)
            }
        }
        .frame(height: 70)
        .background(Palette.white)
        .overlay(alignment: .top) { Divider().overlay(Palette.line) }
    }

    private func navButton(_ tab: MainTab, icon: String) -> some View {
        Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) { store.tab = tab }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .medium))
                    .symbolEffect(.bounce, value: store.tab == tab)
                    .shadow(color: store.tab == tab ? .black.opacity(0.18) : .clear, radius: 8)
                Text(tab.rawValue).font(AppFonts.body(11, weight: .medium))
            }
            .foregroundStyle(store.tab == tab ? Color(hex: "4C4C49") : Palette.secondaryText.opacity(0.63))
            .frame(width: 62, height: 52)
            .background {
                if store.tab == tab {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Palette.chip.opacity(0.85))
                        .matchedGeometryEffect(id: "tab-indicator", in: indicator)
                }
            }
        }
        .buttonStyle(CalflowPressStyle())
    }
}

struct FloatingTimerPill: View {
    @EnvironmentObject private var store: FlowStore

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if let timer = store.timer {
                Button { store.tab = .timer } label: {
                    VStack(spacing: 4) {
                        Image(systemName: timer.isPaused ? "pause.circle.fill" : "stopwatch.fill")
                            .font(.system(size: 20, weight: .semibold))
                        Text(short(timer.focusedElapsed(at: context.date)))
                            .font(AppFonts.body(13, weight: .semibold))
                    }
                    .foregroundStyle(Color(hex: "F0A620"))
                    .frame(width: 62, height: 68)
                    .background(Color(hex: "FFF5DC"))
                    .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 18, topTrailingRadius: 18))
                }
                .buttonStyle(CalflowPressStyle())
            }
        }
    }

    private func short(_ seconds: TimeInterval) -> String {
        let value = max(0, Int(seconds))
        if value >= 3600 {
            return String(format: "%d:%02d:%02d", value / 3600, (value % 3600) / 60, value % 60)
        }
        return String(format: "%d:%02d", value / 60, value % 60)
    }
}
