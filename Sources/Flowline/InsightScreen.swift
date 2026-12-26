import SwiftUI
import Charts

struct InsightScreen: View {
    @EnvironmentObject private var store: FlowStore

    var body: some View {
        VStack(spacing: 0) {
            insightTabs
            Group {
                switch store.insightSection {
                case .time: TimeInsightView()
                case .activity: ActivityInsightView()
                case .goals: GoalsInsightView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var insightTabs: some View {
        HStack(spacing: 0) {
            ForEach(InsightSection.allCases) { section in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) { store.insightSection = section }
                } label: {
                    VStack(spacing: 12) {
                        Text(section.rawValue)
                            .font(AppFonts.body(15, weight: store.insightSection == section ? .semibold : .medium))
                            .foregroundStyle(store.insightSection == section ? Palette.text : Palette.secondaryText.opacity(0.66))
                        Rectangle()
                            .fill(store.insightSection == section ? Palette.text : Color.clear)
                            .frame(height: 1.5)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct TimeInsightView: View {
    @EnvironmentObject private var store: FlowStore
    @State private var slideDirection: CGFloat = 1
    @State private var showingDatePicker = false

    private var periodInterval: DateInterval {
        store.statsInterval(store.insightPeriod, containing: store.insightDate)
    }

    private var records: [FocusRecord] { store.visibleRecords(overlapping: periodInterval) }

    private var totalSeconds: TimeInterval {
        records.reduce(0) { $0 + store.focusedSeconds(of: $1, within: periodInterval) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 17) {
                periodPicker
                dateNavigator

                VStack(spacing: 14) {
                    HStack(alignment: .top, spacing: 14) {
                        VStack(spacing: 14) {
                            overviewCard
                            trendCard
                        }
                        VStack(spacing: 14) {
                            categoryCard
                            if store.insightPeriod != .day && store.insightPeriod != .year { distributionCard }
                        }
                    }
                    if store.insightPeriod == .year { distributionCard }
                }
                .id("\(store.insightPeriod.rawValue)-\(store.insightDate.timeIntervalSinceReferenceDate)")
                .transition(.asymmetric(
                    insertion: .offset(x: 36 * slideDirection).combined(with: .opacity),
                    removal: .offset(x: -36 * slideDirection).combined(with: .opacity)
                ))
            }
            .padding(.horizontal, 26)
            .padding(.top, 27)
            .padding(.bottom, 38)
        }
        .scrollIndicators(.hidden)
        .background(Palette.canvas)
    }

    private var periodPicker: some View {
        HStack(spacing: 9) {
            ForEach(InsightPeriod.allCases) { period in
                Button(period.rawValue) {
                    let old = InsightPeriod.allCases.firstIndex(of: store.insightPeriod) ?? 0
                    let new = InsightPeriod.allCases.firstIndex(of: period) ?? 0
                    slideDirection = new >= old ? 1 : -1
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) { store.insightPeriod = period }
                }
                .font(AppFonts.body(13, weight: .semibold))
                .foregroundStyle(store.insightPeriod == period ? .white : Palette.text)
                .frame(width: 48, height: 31)
                .background(store.insightPeriod == period ? Color.black : Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .buttonStyle(CalflowPressStyle())
            }
        }
    }

    private var dateNavigator: some View {
        HStack(spacing: 23) {
            Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                .buttonStyle(CalflowPressStyle())
            Button { showingDatePicker.toggle() } label: {
                HStack(spacing: 8) {
                    VStack(spacing: 2) {
                        Text(dateSubtitle).font(AppFonts.body(12, weight: .medium)).foregroundStyle(Palette.secondaryText)
                        Text(dateTitle).font(AppFonts.display(21))
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Palette.secondaryText)
                }
                .frame(minWidth: 130, minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(CalflowPressStyle())
            .help("直接选择日期")
            .popover(isPresented: $showingDatePicker, arrowEdge: .top) {
                VStack(spacing: 12) {
                    DatePicker(
                        "选择日期",
                        selection: Binding(
                            get: { store.insightDate },
                            set: { store.insightDate = store.statsDay(containing: $0) }
                        ),
                        in: ...store.statsToday,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .labelsHidden()

                    Button("回到今天") {
                        store.insightDate = store.statsToday
                        showingDatePicker = false
                    }
                    .buttonStyle(CalflowPressStyle())
                    .font(AppFonts.body(13, weight: .semibold))
                }
                .padding(16)
            }
            .contentTransition(.opacity)
            .animation(.easeInOut(duration: 0.2), value: store.insightDate)
            Button { shift(1) } label: { Image(systemName: "chevron.right") }
                .buttonStyle(CalflowPressStyle())
                .disabled(!canShiftForward)
                .opacity(canShiftForward ? 1 : 0.14)
        }
    }

    private var overviewCard: some View {
        InsightCard(title: "概览", subtitle: nil) {
            HStack(spacing: 18) {
                metric("\(records.count)", "专注次数")
                metric(totalSeconds.compactDuration, "总时长")
                if store.insightPeriod == .day {
                    metric(records.reduce(0) { $0 + store.pausedSeconds(of: $1, within: periodInterval) }.compactDuration, "暂停")
                } else {
                    metric(dailyAverage.compactDuration, "日均")
                }
            }
            .contentTransition(.numericText())
            .animation(.snappy(duration: 0.3), value: totalSeconds)
        }
        .frame(height: 151)
    }

    private var dailyAverage: TimeInterval {
        let activeDays = dateRange.filter { store.focusedSeconds(on: $0) > 59 }.count
        return activeDays == 0 ? 0 : totalSeconds / Double(activeDays)
    }

    private var trendCard: some View {
        InsightCard(
            title: "活跃趋势",
            subtitle: store.insightPeriod == .day ? "每 30 分钟统计一次，展示当天更细的专注节奏。" : "展示\(periodDescription)每天的专注时长。"
        ) {
            Group {
                if totalSeconds <= 0 {
                    EmptyChartState(text: emptyText)
                } else if store.insightPeriod == .day {
                    hourTrendChart
                } else {
                    rangeTrendChart
                }
            }
            .frame(height: 205)
        }
        .frame(height: 317)
    }

    @State private var hoveredHourBin: Int?
    @State private var hoveredTrendDate: Date?

    private var hourTrendChart: some View {
        Chart(hourlyTrend) { point in
            AreaMark(x: .value("时间", point.bin), y: .value("分钟", point.minutes))
                .interpolationMethod(.monotone)
                .foregroundStyle(
                    LinearGradient(colors: [Color(hex: "FF8A2A").opacity(0.4), Color(hex: "FF8A2A").opacity(0.02)], startPoint: .top, endPoint: .bottom)
                )
            LineMark(x: .value("时间", point.bin), y: .value("分钟", point.minutes))
                .interpolationMethod(.monotone)
                .foregroundStyle(Color(hex: "FF8A2A"))
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            if let bin = hoveredHourBin, bin == point.bin {
                RuleMark(x: .value("时间", bin))
                    .foregroundStyle(Palette.tertiaryText.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        ChartHoverBubble(
                            title: "\(clockLabel(forHalfHourBin: bin)) – \(clockLabel(forHalfHourBin: bin + 1))",
                            detail: point.minutes < 0.5 ? "无专注" : "专注 \(Int(point.minutes.rounded())) 分钟"
                        )
                    }
                PointMark(x: .value("时间", bin), y: .value("分钟", point.minutes))
                    .symbolSize(72)
                    .foregroundStyle(Color(hex: "FF8A2A"))
            }
        }
        .chartXScale(domain: 0...48)
        .chartYScale(domain: 0...max(10, (hourlyTrend.map(\.minutes).max() ?? 0) * 1.15))
        .chartXAxis {
            AxisMarks(values: Array(stride(from: 0, through: 48, by: 4))) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7, dash: [3, 3])).foregroundStyle(Palette.line)
                AxisValueLabel {
                    if let bin = value.as(Int.self) {
                        Text(clockLabel(forHalfHourBin: bin)).font(AppFonts.body(9)).foregroundStyle(Palette.secondaryText)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7, dash: [3, 3])).foregroundStyle(Palette.line)
                AxisValueLabel().font(AppFonts.body(9)).foregroundStyle(Palette.secondaryText)
            }
        }
        .chartOverlay { proxy in
            hoverCatcher(proxy) { x in
                if let value: Double = proxy.value(atX: x) {
                    hoveredHourBin = max(0, min(47, Int(value.rounded())))
                } else {
                    hoveredHourBin = nil
                }
            } onEnd: {
                hoveredHourBin = nil
            }
        }
        .animation(.easeOut(duration: 0.12), value: hoveredHourBin)
    }

    // 图表横轴用半小时分箱序号，0 = 统计日起点 1:00。
    private func clockLabel(forHalfHourBin bin: Int) -> String {
        let minutes = (60 + bin * 30) % 1440
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    private var rangeTrendChart: some View {
        Chart(rangeTrend) { point in
            AreaMark(x: .value("日期", point.date, unit: rangeUnit), y: .value("分钟", point.minutes))
                .interpolationMethod(.monotone)
                .foregroundStyle(
                    LinearGradient(colors: [Color(hex: "FF8A2A").opacity(0.4), Color(hex: "FF8A2A").opacity(0.02)], startPoint: .top, endPoint: .bottom)
                )
            LineMark(x: .value("日期", point.date, unit: rangeUnit), y: .value("分钟", point.minutes))
                .interpolationMethod(.monotone)
                .foregroundStyle(Color(hex: "FF8A2A"))
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            if let hovered = hoveredTrendDate, hovered == point.date {
                RuleMark(x: .value("日期", hovered, unit: rangeUnit))
                    .foregroundStyle(Palette.tertiaryText.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        ChartHoverBubble(
                            title: trendHoverTitle(point.date),
                            detail: point.minutes < 0.5 ? "无专注" : (point.minutes * 60).compactDuration
                        )
                    }
                PointMark(x: .value("日期", hovered, unit: rangeUnit), y: .value("分钟", point.minutes))
                    .symbolSize(72)
                    .foregroundStyle(Color(hex: "FF8A2A"))
            }
        }
        .chartXAxis {
            AxisMarks(values: rangeAxisDates) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7, dash: [3, 3])).foregroundStyle(Palette.line)
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(rangeAxisLabel(date)).font(AppFonts.body(9)).foregroundStyle(Palette.secondaryText)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7, dash: [3, 3])).foregroundStyle(Palette.line)
                AxisValueLabel().font(AppFonts.body(9)).foregroundStyle(Palette.secondaryText)
            }
        }
        .chartOverlay { proxy in
            hoverCatcher(proxy) { x in
                if let value: Date = proxy.value(atX: x) {
                    hoveredTrendDate = rangeTrend.min {
                        abs($0.date.timeIntervalSince(value)) < abs($1.date.timeIntervalSince(value))
                    }?.date
                } else {
                    hoveredTrendDate = nil
                }
            } onEnd: {
                hoveredTrendDate = nil
            }
        }
        .animation(.easeOut(duration: 0.12), value: hoveredTrendDate)
    }

    private func trendHoverTitle(_ date: Date) -> String {
        switch store.insightPeriod {
        case .day: return ""
        case .week: return date.formatted(.dateTime.month().day().weekday(.abbreviated))
        case .month: return date.formatted(.dateTime.month().day())
        case .year: return date.formatted(.dateTime.year().month())
        }
    }

    private func hoverCatcher(_ proxy: ChartProxy, onMove: @escaping (CGFloat) -> Void, onEnd: @escaping () -> Void) -> some View {
        GeometryReader { geo in
            Rectangle().fill(Color.clear).contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location):
                        guard let anchor = proxy.plotFrame else { return onEnd() }
                        onMove(location.x - geo[anchor].origin.x)
                    case .ended:
                        onEnd()
                    }
                }
        }
    }

    @State private var hoveredGroupID: UUID?

    private var hoveredAggregate: CategoryAggregate? {
        hoveredGroupID.flatMap { id in categoryAggregates.first { $0.id == id } }
    }

    private var categoryCard: some View {
        InsightCard(title: "\(periodDescription)的科目占比", subtitle: "查看各科目的专注投入。") {
            HStack(spacing: 22) {
                Chart(categoryAggregates.filter { $0.seconds > 0 }) { item in
                    let isHovered = item.id == hoveredGroupID
                    SectorMark(
                        angle: .value("时长", item.seconds),
                        innerRadius: .ratio(0.68),
                        outerRadius: .ratio(isHovered ? 1.0 : 0.93),
                        angularInset: 1.5
                    )
                    .cornerRadius(3)
                    .foregroundStyle(item.color)
                    .opacity(hoveredGroupID == nil || isHovered ? 1 : 0.35)
                }
                .chartLegend(.hidden)
                .chartBackground { proxy in
                    GeometryReader { geo in
                        if let anchor = proxy.plotFrame {
                            let frame = geo[anchor]
                            if totalSeconds == 0 {
                                Circle().stroke(Palette.chip, lineWidth: 20)
                                    .frame(width: frame.width * 0.8, height: frame.height * 0.8)
                                    .position(x: frame.midX, y: frame.midY)
                            }
                            DonutSummary(
                                seconds: hoveredAggregate?.seconds ?? totalSeconds,
                                label: hoveredAggregate?.name ?? "总专注",
                                color: hoveredAggregate?.color ?? Palette.secondaryText
                            )
                            .frame(width: min(frame.width, frame.height) * 0.48,
                                   height: min(frame.width, frame.height) * 0.48)
                            .position(x: frame.midX, y: frame.midY)
                        }
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        Rectangle().fill(Color.clear).contentShape(Rectangle())
                            .onContinuousHover { phase in
                                switch phase {
                                case .active(let location):
                                    hoveredGroupID = sectorGroupID(at: location, proxy: proxy, geo: geo)
                                case .ended:
                                    hoveredGroupID = nil
                                }
                            }
                    }
                }
                .animation(.snappy(duration: 0.3), value: totalSeconds)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: hoveredGroupID)
                .frame(width: 158, height: 158)

                ScrollView {
                  VStack(spacing: 10) {
                    ForEach(categoryAggregates) { item in
                        let isHovered = item.id == hoveredGroupID
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 7) {
                                Text(item.percentage)
                                    .font(AppFonts.body(12, weight: .semibold))
                                    .frame(width: 42, alignment: .leading)
                                Text(item.name).font(AppFonts.body(12, weight: .semibold))
                                    .lineLimit(1).truncationMode(.middle).help(item.name)
                                Spacer(minLength: 0)
                            }
                            Text(item.seconds.compactDuration)
                                .font(AppFonts.body(11)).monospacedDigit()
                                .foregroundStyle(Palette.secondaryText)
                            GeometryReader { proxy in
                                Capsule().fill(Palette.chip).overlay(alignment: .leading) {
                                    Capsule().fill(item.color).frame(width: max(0, proxy.size.width * item.ratio))
                                }
                            }
                            .frame(height: 5)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(isHovered ? Palette.chip.opacity(0.6) : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .onHover { hovering in
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                hoveredGroupID = hovering ? item.id : (hoveredGroupID == item.id ? nil : hoveredGroupID)
                            }
                        }
                    }
                  }
                }
                .scrollIndicators(.automatic)
                .frame(height: min(340, max(178, CGFloat(categoryAggregates.count) * 68)))
            }
        }
        .frame(height: max(318, min(340, CGFloat(categoryAggregates.count) * 68) + 100))
    }

    // 悬停点相对圆心的角度(顶部为 0、顺时针),映射回扇区
    private func sectorGroupID(at location: CGPoint, proxy: ChartProxy, geo: GeometryProxy) -> UUID? {
        guard let anchor = proxy.plotFrame else { return nil }
        let frame = geo[anchor]
        let dx = location.x - frame.midX
        let dy = location.y - frame.midY
        let radius = sqrt(dx * dx + dy * dy)
        let outer = min(frame.width, frame.height) / 2
        guard radius <= outer, radius >= outer * 0.68 else { return nil }
        var angle = atan2(dx, -dy)
        if angle < 0 { angle += .pi * 2 }
        let values = categoryAggregates.map { max(0, $0.seconds) }
        let total = values.reduce(0, +)
        guard total > 0 else { return nil }
        var cumulative = 0.0
        for (index, value) in values.enumerated() {
            cumulative += value
            if angle <= cumulative / total * .pi * 2 {
                return categoryAggregates[index].id
            }
        }
        return categoryAggregates.last?.id
    }

    private var distributionCard: some View {
        InsightCard(
            title: "时间分布",
            subtitle: distributionSubtitle
        ) {
            switch store.insightPeriod {
            case .day:
                TenMinuteGrid(slots: tenMinuteSlots)
            case .week:
                WeekDistribution(days: dateRange)
            case .month:
                MonthDistribution(days: dateRange)
            case .year:
                YearHeatmap(days: dateRange)
            }
        }
        .frame(minHeight: store.insightPeriod == .week ? 0 : (store.insightPeriod == .year ? 0 : 317))
    }

    private var distributionSubtitle: String {
        switch store.insightPeriod {
        case .day: "每格 10 分钟,颜色越深专注越满。"
        case .week: "一眼看清这周每天的投入。"
        case .month: "按日历排布,颜色越深专注越久。"
        case .year: "全年逐日热力图,悬停查看每天的专注。"
        }
    }

    private var emptyText: String {
        switch store.insightPeriod {
        case .day: "这天还没有专注记录"
        case .week: "这周还没有专注记录"
        case .month: "这个月还没有专注记录"
        case .year: "这一年还没有专注记录"
        }
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value).font(AppFonts.display(21)).lineLimit(1).minimumScaleFactor(0.65)
            Text(label).font(AppFonts.body(11, weight: .medium)).foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var categoryAggregates: [CategoryAggregate] {
        let total = max(1, totalSeconds)
        return store.groups.filter(\.isVisible).map { group in
            let seconds = records.filter { $0.groupID == group.id }
                .reduce(0) { $0 + store.focusedSeconds(of: $1, within: periodInterval) }
            return CategoryAggregate(group: group, seconds: seconds, total: total)
        }
    }

    // 新记录按真实暂停区间逐格扣除；旧记录没有暂停明细时由 FlowStore 使用比例兼容。
    // 分箱从统计日起点 1:00 开始，跨小时和跨天记录不会丢失。
    private func focusBins(binSeconds: Double, count: Int) -> (seconds: [Double], byGroup: [[UUID: Double]]) {
        var seconds = Array(repeating: 0.0, count: count)
        var byGroup = Array(repeating: [UUID: Double](), count: count)
        let interval = store.statsDayInterval(for: store.insightDate)
        for record in store.records where store.visibleGroupIDs.contains(record.groupID) {
            let start = max(record.startedAt, interval.start)
            let end = min(record.endedAt, interval.end)
            guard end > start else { continue }
            var cursor = start
            while cursor < end {
                let index = min(count - 1, Int(cursor.timeIntervalSince(interval.start) / binSeconds))
                let boundary = interval.start.addingTimeInterval(Double(index + 1) * binSeconds)
                let next = min(end, boundary)
                let portion = store.focusedSeconds(
                    of: record,
                    within: DateInterval(start: cursor, end: next)
                )
                seconds[index] += portion
                byGroup[index][record.groupID, default: 0] += portion
                cursor = next
            }
        }
        return (seconds, byGroup)
    }

    private var hourlyTrend: [HourTrendPoint] {
        let bins = focusBins(binSeconds: 1800, count: 48).seconds
        return (0..<48).map { .init(bin: $0, minutes: bins[$0] / 60) }
    }

    private var rangeUnit: Calendar.Component { store.insightPeriod == .year ? .month : .day }

    private var rangeTrend: [DateTrendPoint] {
        let calendar = Calendar.current
        if store.insightPeriod == .year {
            guard let yearStart = calendar.dateInterval(of: .year, for: store.insightDate)?.start else { return [] }
            let months = (0..<12).compactMap { calendar.date(byAdding: .month, value: $0, to: yearStart) }
            return months.map { month in
                .init(date: month, minutes: store.focusedSeconds(in: store.statsInterval(.month, containing: month)) / 60)
            }
        }
        return dateRange.map { .init(date: $0, minutes: store.focusedSeconds(on: $0) / 60) }
    }

    private var rangeAxisDates: [Date] {
        switch store.insightPeriod {
        case .day: return []
        case .week: return dateRange
        case .month: return stride(from: 0, to: dateRange.count, by: 7).map { dateRange[$0] }
        case .year: return rangeTrend.map(\.date)
        }
    }

    private func rangeAxisLabel(_ date: Date) -> String {
        switch store.insightPeriod {
        case .day: return ""
        case .week: return date.formatted(.dateTime.weekday(.narrow))
        case .month: return date.formatted(.dateTime.day())
        case .year: return date.formatted(.dateTime.month(.narrow))
        }
    }

    private var tenMinuteSlots: [SlotCell] {
        let bins = focusBins(binSeconds: 600, count: 144)
        return (0..<144).map { index in
            let dominant = bins.byGroup[index].max { $0.value < $1.value }?.key
            return SlotCell(
                id: index,
                minutes: bins.seconds[index] / 60,
                color: dominant.map { store.group(for: $0).color }
            )
        }
    }

    private var dateRange: [Date] {
        store.statsDays(store.insightPeriod, containing: store.insightDate)
    }

    private var periodDescription: String {
        switch store.insightPeriod {
        case .day: "一天"
        case .week: "一周"
        case .month: "一个月"
        case .year: "一年"
        }
    }

    private var dateTitle: String {
        switch store.insightPeriod {
        case .day: store.insightDate == store.statsToday ? "今天" : store.insightDate.formatted(.dateTime.month().day())
        case .week: dateRange.contains(store.statsToday) ? "本周" : "第\(store.statsCalendar.component(.weekOfYear, from: store.insightDate))周"
        case .month: store.insightDate.formatted(.dateTime.month(.wide))
        case .year: store.insightDate.formatted(.dateTime.year())
        }
    }

    private var dateSubtitle: String {
        switch store.insightPeriod {
        case .day: return store.insightDate.formatted(.dateTime.month().day().weekday(.abbreviated))
        case .week:
            guard let first = dateRange.first, let last = dateRange.last else { return "" }
            return first.formatted(.dateTime.month().day()) + " - " + last.formatted(.dateTime.month().day())
        case .month, .year: return ""
        }
    }

    private var canShiftForward: Bool {
        // 当前区间尚未包含今天才允许前进,避免周/月/年粒度下跳到未来
        guard let last = dateRange.last else { return false }
        return last.dayStart < store.statsToday
    }

    private func shift(_ direction: Int) {
        let component: Calendar.Component
        switch store.insightPeriod {
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        case .year: component = .year
        }
        slideDirection = direction > 0 ? 1 : -1
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            store.insightDate = Calendar.current.date(byAdding: component, value: direction, to: store.insightDate) ?? store.insightDate
        }
    }
}

private struct ActivityInsightView: View {
    @EnvironmentObject private var store: FlowStore
    private let filters = ["日历", "全部标签分组", "日历子分类", "无分组"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 10) {
                    ForEach(filters, id: \.self) { filter in
                        Button(filter) { store.activityFilter = filter }
                            .font(AppFonts.body(13, weight: .semibold))
                            .foregroundStyle(store.activityFilter == filter ? .white : Palette.text)
                            .padding(.horizontal, 12)
                            .frame(height: 33)
                            .background(store.activityFilter == filter ? Color.black : Palette.chip)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .buttonStyle(CalflowPressStyle())
                    }
                }

                if store.activityFilter == "无分组" || store.activityFilter == "日历子分类" {
                    VStack(spacing: 11) {
                        Image(systemName: store.activityFilter == "无分组" ? "tray" : "calendar.badge.exclamationmark")
                            .font(.system(size: 28, weight: .light))
                        Text(store.activityFilter == "无分组" ? "暂无无分组记录" : "暂无日历子分类")
                            .font(AppFonts.body(14, weight: .semibold))
                        Text("新数据出现后会自动显示在这里")
                            .font(AppFonts.body(12))
                            .foregroundStyle(Palette.secondaryText)
                    }
                    .foregroundStyle(Palette.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 260)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 34)], spacing: 22) {
                        ForEach(store.groups) { group in
                            ActivityCard(group: group)
                        }
                    }
                }
            }
            .padding(.horizontal, 30)
            .padding(.top, 27)
            .padding(.bottom, 38)
        }
        .scrollIndicators(.hidden)
        .background(Palette.canvas)
    }
}

private struct ActivityCard: View {
    @EnvironmentObject private var store: FlowStore
    @State private var editingGroup: CalendarGroup?
    let group: CalendarGroup

    private var groupRecords: [FocusRecord] { store.records.filter { $0.groupID == group.id } }
    // 最近 5 个完整周,列与星期对齐
    private var recentDates: [Date] {
        let calendar = store.statsCalendar
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: store.statsToday)?.start ?? store.statsToday
        guard let start = calendar.date(byAdding: .weekOfYear, value: -4, to: weekStart) else { return [] }
        return (0..<35).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private var weekdaySymbols: [String] {
        let calendar = store.statsCalendar
        let symbols = calendar.veryShortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return (0..<7).map { symbols[(first + $0) % 7] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "calendar")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(group.color)
                Spacer()
                Menu {
                    Button("编辑") { editingGroup = group }
                    Button(group.isVisible ? "隐藏" : "显示") { store.toggleGroup(group) }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Palette.secondaryText)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
            }
            Text(group.name).font(AppFonts.display(19))
            Text("\(activeDays) / \(totalSeconds.compactDuration) / \(average.compactDuration)")
                .font(AppFonts.body(12))
                .foregroundStyle(Palette.secondaryText)
            TinyHeatmap(dates: recentDates, groupID: group.id, tint: group.color)
                .environmentObject(store)
            HStack {
                ForEach(weekdaySymbols, id: \.self) {
                    Text($0).font(AppFonts.body(9)).foregroundStyle(Palette.secondaryText).frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(16)
        .frame(height: 268, alignment: .top)
        .calflowCard(radius: 15)
        .sheet(item: $editingGroup) { GroupEditor(group: $0).environmentObject(store) }
    }

    private var totalSeconds: TimeInterval { groupRecords.reduce(0) { $0 + $1.focusedSeconds } }
    private var activeDays: Int { Set(groupRecords.map { store.statsDay(containing: $0.startedAt) }).count }
    private var average: TimeInterval { activeDays == 0 ? 0 : totalSeconds / Double(activeDays) }
}

private struct GoalsInsightView: View {
    @EnvironmentObject private var store: FlowStore
    @State private var showingGoalEditor = false
    @State private var progressMode = "进度"
    @State private var showingProgressChoices = false

    private var filteredGoals: [GoalBoard] {
        guard let filter = store.goalFilter else { return store.goals }
        return store.goals.filter { $0.cadence == filter }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack {
                    Text(store.statsToday.formatted(.dateTime.weekday(.abbreviated)))
                    Text(store.statsToday.formatted(.dateTime.month().day()))
                        .font(AppFonts.display(22))
                    Text("\(store.statsCalendar.component(.weekOfYear, from: store.statsToday))周")
                        .font(AppFonts.body(11, weight: .semibold))
                        .foregroundStyle(Palette.secondaryText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Palette.chip)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                    Spacer()
                    Button { showingProgressChoices.toggle() } label: {
                        HStack(spacing: 6) {
                            Text(progressMode).foregroundStyle(.white)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .font(AppFonts.body(13, weight: .semibold))
                        .padding(.horizontal, 13)
                        .frame(height: 34)
                        .background(Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(CalflowPressStyle())
                    .popover(isPresented: $showingProgressChoices, arrowEdge: .bottom) {
                        VStack(alignment: .leading, spacing: 3) {
                            progressChoice("进度")
                            progressChoice("剩余")
                        }
                        .padding(8)
                        .frame(width: 120)
                    }
                }
                .frame(maxWidth: .infinity)

                HStack(spacing: 10) {
                    goalFilterButton(nil, title: "全部")
                    ForEach(GoalCadence.allCases) { goalFilterButton($0, title: $0.rawValue) }
                }

                Button { showingGoalEditor = true } label: {
                    Label("新增目标板块", systemImage: "plus")
                        .font(AppFonts.body(15, weight: .medium))
                        .foregroundStyle(Palette.tertiaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .overlay {
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(Palette.line, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        }
                }
                .buttonStyle(CalflowPressStyle())

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                    ForEach(filteredGoals) { GoalBoardCard(goal: $0, progressMode: progressMode) }
                }

                if filteredGoals.isEmpty {
                    Text("统计数据来自你的专注记录和提醒事项")
                        .font(AppFonts.body(12))
                        .foregroundStyle(Palette.tertiaryText)
                        .padding(.top, 18)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 23)
            .padding(.bottom, 34)
        }
        .background(Palette.canvas)
        .sheet(isPresented: $showingGoalEditor) { GoalEditor().environmentObject(store) }
    }

    private func goalFilterButton(_ cadence: GoalCadence?, title: String) -> some View {
        Button(title) { store.goalFilter = cadence }
            .font(AppFonts.body(13, weight: .semibold))
            .foregroundStyle(store.goalFilter == cadence ? .white : Palette.text)
            .padding(.horizontal, 15)
            .frame(height: 32)
            .background(store.goalFilter == cadence ? Color.black : Palette.chip)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .buttonStyle(CalflowPressStyle())
    }

    private func progressChoice(_ value: String) -> some View {
        Button {
            progressMode = value
            showingProgressChoices = false
        } label: {
            HStack {
                Text(value)
                Spacer()
                if progressMode == value { Image(systemName: "checkmark") }
            }
            .font(AppFonts.body(13, weight: .medium))
            .foregroundStyle(Palette.text)
            .padding(.horizontal, 9)
            .frame(height: 31)
            .contentShape(Rectangle())
        }
        .buttonStyle(CalflowPressStyle())
    }
}

private struct GoalBoardCard: View {
    @EnvironmentObject private var store: FlowStore
    let goal: GoalBoard
    let progressMode: String

    private var seconds: TimeInterval {
        let period: InsightPeriod
        switch goal.cadence {
        case .daily: period = .day
        case .weekly: period = .week
        case .monthly: period = .month
        }
        let interval = store.statsInterval(period, containing: store.statsToday)
        return store.records
            .filter { $0.groupID == goal.groupID }
            .reduce(0) { $0 + store.focusedSeconds(of: $1, within: interval) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Circle().fill(store.group(for: goal.groupID).color).frame(width: 9, height: 9)
                Text(goal.title).font(AppFonts.body(15, weight: .semibold))
                Spacer()
                Text(goal.cadence.rawValue).font(AppFonts.body(11, weight: .medium)).foregroundStyle(Palette.secondaryText)
                Menu { Button("删除", role: .destructive) { store.deleteGoal(goal) } } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                    .menuStyle(.borderlessButton)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(displayedSeconds.compactDuration).font(AppFonts.display(23))
                Text(progressMode == "进度" ? "/ \(goal.targetMinutes)分钟" : "剩余")
                    .font(AppFonts.body(12)).foregroundStyle(Palette.secondaryText)
            }
            GeometryReader { proxy in
                Capsule().fill(Palette.chip).overlay(alignment: .leading) {
                    Capsule().fill(store.group(for: goal.groupID).color)
                        .frame(width: proxy.size.width * min(1, seconds / Double(goal.targetMinutes * 60)))
                }
            }
            .frame(height: 7)
        }
        .padding(17)
        .frame(height: 130)
        .calflowCard()
    }

    private var displayedSeconds: TimeInterval {
        progressMode == "进度" ? seconds : max(0, Double(goal.targetMinutes * 60) - seconds)
    }
}

private struct GoalEditor: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = "每日专注"
    @State private var groupID: UUID?
    @State private var cadence: GoalCadence = .daily
    @State private var targetMinutes = 120

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack { Text("新增目标板块").font(AppFonts.display(22)); Spacer(); Button { dismiss() } label: { Image(systemName: "xmark") }.buttonStyle(CalflowPressStyle()) }
            TextField("目标名称", text: $title).textFieldStyle(.roundedBorder)
            Picker("分类", selection: Binding(get: { groupID ?? store.groups[0].id }, set: { groupID = $0 })) {
                ForEach(store.groups) { Text($0.name).tag($0.id) }
            }
            Picker("周期", selection: $cadence) { ForEach(GoalCadence.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            Stepper("目标 \(targetMinutes) 分钟", value: $targetMinutes, in: 15...10_000, step: 15)
            Button("创建") {
                store.addGoal(title: title, groupID: groupID ?? store.groups[0].id, cadence: cadence, targetMinutes: targetMinutes)
                dismiss()
            }
            .buttonStyle(.borderedProminent).tint(.black).frame(maxWidth: .infinity)
        }
        .padding(24)
        .frame(width: 440)
    }
}

private struct InsightCard<Content: View>: View {
    let title: String
    let subtitle: String?
    let content: Content
    @State private var hovering = false

    init(title: String, subtitle: String?, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(AppFonts.body(16, weight: .semibold))
                if let subtitle { Text(subtitle).font(AppFonts.body(11)).foregroundStyle(Palette.secondaryText) }
            }
            content
            Spacer(minLength: 0)
        }
        .padding(17)
        .calflowCard()
        .shadow(color: .black.opacity(hovering ? 0.07 : 0), radius: 14, y: 7)
        .offset(y: hovering ? -2 : 0)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: hovering)
    }
}

private struct HourTrendPoint: Identifiable {
    var id: Int { bin }
    let bin: Int
    let minutes: Double
}

private struct DateTrendPoint: Identifiable {
    var id: Date { date }
    let date: Date
    let minutes: Double
}

private struct SlotCell: Identifiable {
    let id: Int
    let minutes: Double
    let color: Color?
}

private struct CategoryAggregate: Identifiable {
    let id: UUID
    let name: String
    let color: Color
    let seconds: TimeInterval
    let ratio: Double
    let percentage: String

    init(group: CalendarGroup, seconds: TimeInterval, total: TimeInterval) {
        id = group.id
        name = group.name
        color = group.color
        self.seconds = seconds
        ratio = seconds / total
        percentage = String(format: "%.1f%%", ratio * 100)
    }
}

private struct TenMinuteGrid: View {
    let slots: [SlotCell]
    @State private var hoveredIndex: Int?

    var body: some View {
        VStack(spacing: 8) {
            VStack(spacing: 3) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 3) {
                        ForEach(0..<24, id: \.self) { column in
                            let index = column * 6 + row
                            let cell = slots[index]
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(fill(cell))
                                .frame(maxWidth: .infinity)
                                .frame(height: 25)
                                .overlay {
                                    if hoveredIndex == index {
                                        RoundedRectangle(cornerRadius: 2.5)
                                            .stroke(Palette.text.opacity(0.4), lineWidth: 1)
                                    }
                                }
                                .scaleEffect(hoveredIndex == index ? 1.12 : 1)
                                .onHover { hoveredIndex = $0 ? index : (hoveredIndex == index ? nil : hoveredIndex) }
                                .animation(.spring(response: 0.24, dampingFraction: 0.8), value: hoveredIndex == index)
                                .animation(.easeOut(duration: 0.3), value: cell.minutes)
                        }
                    }
                }
            }
            HStack {
                Text("1:00"); Spacer()
                Text("7:00"); Spacer()
                Text("13:00"); Spacer()
                Text("19:00"); Spacer()
                Text("1:00")
            }
            .font(AppFonts.body(9, weight: .medium))
            .foregroundStyle(Palette.tertiaryText)

            Text(hoverDetail)
                .font(AppFonts.body(11, weight: .medium))
                .foregroundStyle(Palette.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(hoveredIndex == nil ? 0 : 1)
                .animation(.easeOut(duration: 0.15), value: hoveredIndex == nil)
        }
    }

    // 分箱 0 = 统计日起点 1:00
    private func clockLabel(forBin bin: Int) -> String {
        let minutes = (60 + bin * 10) % 1440
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    private var hoverDetail: String {
        guard let index = hoveredIndex else { return " " }
        let cell = slots[index]
        let amount = cell.minutes < 0.5 ? "无专注" : "专注 \(Int(cell.minutes.rounded())) 分钟"
        return "\(clockLabel(forBin: index)) – \(clockLabel(forBin: index + 1)) · \(amount)"
    }

    private func fill(_ cell: SlotCell) -> Color {
        guard let color = cell.color, cell.minutes > 0.05 else { return Palette.chip.opacity(0.55) }
        let fraction = min(1, cell.minutes / 10)
        return color.opacity(0.22 + 0.72 * fraction)
    }
}

private func heatOpacity(_ seconds: TimeInterval) -> Double {
    if seconds < 60 { return 0 }
    if seconds < 1800 { return 0.25 }
    if seconds < 3600 { return 0.45 }
    if seconds < 7200 { return 0.68 }
    return 0.95
}

private let heatTint = Color(hex: "FF8A2A")

private struct EmptyChartState: View {
    let text: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "moon.zzz")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Palette.tertiaryText)
            Text(text)
                .font(AppFonts.body(13, weight: .medium))
                .foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ChartHoverBubble: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if !title.isEmpty {
                Text(title).font(AppFonts.body(10, weight: .medium)).foregroundStyle(Palette.secondaryText)
            }
            Text(detail).font(AppFonts.body(12, weight: .semibold)).foregroundStyle(Palette.text)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Palette.white)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.black.opacity(0.07)))
        .shadow(color: .black.opacity(0.09), radius: 8, y: 3)
    }
}

// 周视图:7 个大格
private struct WeekDistribution: View {
    @EnvironmentObject private var store: FlowStore
    let days: [Date]
    @State private var hovered: Date?

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(days, id: \.self) { day in
                    let seconds = store.focusedSeconds(on: day)
                    let isToday = day == store.statsToday
                    VStack(spacing: 7) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                            .font(AppFonts.body(11, weight: isToday ? .bold : .medium))
                            .foregroundStyle(isToday ? Palette.text : Palette.secondaryText)
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(seconds < 60 ? Palette.chip.opacity(0.55) : heatTint.opacity(heatOpacity(seconds)))
                            .frame(height: 88)
                            .overlay {
                                VStack(spacing: 3) {
                                    Text("\(Calendar.current.component(.day, from: day))")
                                        .font(AppFonts.body(11, weight: .semibold))
                                        .foregroundStyle(seconds >= 3600 ? .white : Palette.secondaryText)
                                    if seconds >= 60 {
                                        Text(seconds.compactDuration)
                                            .font(AppFonts.body(9, weight: .medium))
                                            .foregroundStyle(seconds >= 3600 ? .white.opacity(0.9) : Palette.secondaryText)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.7)
                                    }
                                }
                                .padding(.horizontal, 2)
                            }
                            .overlay {
                                if hovered == day {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(Palette.text.opacity(0.35), lineWidth: 1.2)
                                }
                            }
                            .scaleEffect(hovered == day ? 1.05 : 1)
                            .onHover { hovered = $0 ? day : (hovered == day ? nil : hovered) }
                            .animation(.spring(response: 0.26, dampingFraction: 0.8), value: hovered == day)
                    }
                }
            }
            Text(hoverDetail)
                .font(AppFonts.body(11, weight: .medium))
                .foregroundStyle(Palette.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(hovered == nil ? 0 : 1)
        }
    }

    private var hoverDetail: String {
        guard let day = hovered else { return " " }
        let seconds = store.focusedSeconds(on: day)
        return day.formatted(.dateTime.month().day().weekday(.abbreviated)) + " · " + (seconds < 60 ? "无专注" : seconds.compactDuration)
    }
}

// 月视图:真实日历排布
private struct MonthDistribution: View {
    @EnvironmentObject private var store: FlowStore
    let days: [Date]
    @State private var hovered: Date?

    private var weekdaySymbols: [String] {
        let calendar = store.statsCalendar
        let symbols = calendar.veryShortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return (0..<7).map { symbols[(first + $0) % 7] }
    }

    private var leadingOffset: Int {
        guard let first = days.first else { return 0 }
        let calendar = store.statsCalendar
        return (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 5) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(AppFonts.body(10, weight: .medium))
                        .foregroundStyle(Palette.tertiaryText)
                        .frame(maxWidth: .infinity)
                }
            }
            let cells: [Date?] = Array(repeating: nil, count: leadingOffset) + days.map { Optional($0) }
            let rows = Int((Double(cells.count) / 7).rounded(.up))
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 5) {
                    ForEach(0..<7, id: \.self) { column in
                        let index = row * 7 + column
                        if index < cells.count, let day = cells[index] {
                            monthCell(day)
                        } else {
                            Color.clear.frame(maxWidth: .infinity).frame(height: 33)
                        }
                    }
                }
            }
            Text(hoverDetail)
                .font(AppFonts.body(11, weight: .medium))
                .foregroundStyle(Palette.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(hovered == nil ? 0 : 1)
        }
    }

    private func monthCell(_ day: Date) -> some View {
        let seconds = store.focusedSeconds(on: day)
        let isToday = day == store.statsToday
        return RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(seconds < 60 ? Palette.chip.opacity(0.55) : heatTint.opacity(heatOpacity(seconds)))
            .frame(maxWidth: .infinity)
            .frame(height: 33)
            .overlay {
                Text("\(Calendar.current.component(.day, from: day))")
                    .font(AppFonts.body(10, weight: isToday ? .bold : .medium))
                    .foregroundStyle(seconds >= 3600 ? .white : (isToday ? Palette.text : Palette.secondaryText))
            }
            .overlay {
                if hovered == day {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Palette.text.opacity(0.35), lineWidth: 1.2)
                }
            }
            .scaleEffect(hovered == day ? 1.09 : 1)
            .onHover { hovered = $0 ? day : (hovered == day ? nil : hovered) }
            .animation(.spring(response: 0.24, dampingFraction: 0.8), value: hovered == day)
    }

    private var hoverDetail: String {
        guard let day = hovered else { return " " }
        let seconds = store.focusedSeconds(on: day)
        return day.formatted(.dateTime.month().day().weekday(.abbreviated)) + " · " + (seconds < 60 ? "无专注" : seconds.compactDuration)
    }
}

// 年视图:GitHub 风横向热力图(列 = 周,行 = 星期)
private struct YearHeatmap: View {
    @EnvironmentObject private var store: FlowStore
    let days: [Date]
    @State private var hovered: Date?

    private let cellSpacing: CGFloat = 2.5

    private var leadingOffset: Int {
        guard let first = days.first else { return 0 }
        let calendar = store.statsCalendar
        return (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
    }

    private var weekColumns: [[Date?]] {
        let cells: [Date?] = Array(repeating: nil, count: leadingOffset) + days.map { Optional($0) }
        return stride(from: 0, to: cells.count, by: 7).map { start in
            (start..<start + 7).map { $0 < cells.count ? cells[$0] : nil }
        }
    }

    var body: some View {
        let columns = weekColumns
        let secondsByDay = store.focusedSecondsByStatsDay()
        VStack(alignment: .leading, spacing: 7) {
            GeometryReader { proxy in
                let cell = (proxy.size.width - CGFloat(columns.count - 1) * cellSpacing) / CGFloat(columns.count)
                VStack(alignment: .leading, spacing: 3) {
                    monthLabels(columns: columns, cellWidth: cell)
                    HStack(alignment: .top, spacing: cellSpacing) {
                        ForEach(columns.indices, id: \.self) { columnIndex in
                            VStack(spacing: cellSpacing) {
                                ForEach(0..<7, id: \.self) { rowIndex in
                                    if let day = columns[columnIndex][rowIndex] {
                                        yearCell(day, size: cell, seconds: secondsByDay[day] ?? 0)
                                    } else {
                                        Color.clear.frame(width: cell, height: cell)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .frame(height: yearGridHeight)

            HStack(spacing: 12) {
                Text(hoverDetail)
                    .font(AppFonts.body(11, weight: .medium))
                    .foregroundStyle(Palette.secondaryText)
                    .opacity(hovered == nil ? 0 : 1)
                Spacer()
                Text("少").font(AppFonts.body(9)).foregroundStyle(Palette.tertiaryText)
                HStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: 2).fill(Palette.chip.opacity(0.55)).frame(width: 9, height: 9)
                    ForEach([0.25, 0.45, 0.68, 0.95], id: \.self) { level in
                        RoundedRectangle(cornerRadius: 2).fill(heatTint.opacity(level)).frame(width: 9, height: 9)
                    }
                }
                Text("多").font(AppFonts.body(9)).foregroundStyle(Palette.tertiaryText)
            }
        }
    }

    private var yearGridHeight: CGFloat {
        // 月份标签(14) + 间距 + 7 行格子:格宽在 ~940pt 容器里约 15pt
        14 + 3 + 7 * 15 + 6 * cellSpacing
    }

    private func monthLabels(columns: [[Date?]], cellWidth: CGFloat) -> some View {
        HStack(alignment: .top, spacing: cellSpacing) {
            ForEach(columns.indices, id: \.self) { columnIndex in
                let label = monthLabel(for: columns[columnIndex])
                Text(label ?? " ")
                    .font(AppFonts.body(9, weight: .medium))
                    .foregroundStyle(Palette.tertiaryText)
                    .fixedSize()
                    .frame(width: cellWidth, height: 12, alignment: .leading)
            }
        }
    }

    private func monthLabel(for column: [Date?]) -> String? {
        for case let day? in column where Calendar.current.component(.day, from: day) == 1 {
            return day.formatted(.dateTime.month(.narrow))
        }
        return nil
    }

    private func yearCell(_ day: Date, size: CGFloat, seconds: TimeInterval) -> some View {
        RoundedRectangle(cornerRadius: 2.5)
            .fill(seconds < 60 ? Palette.chip.opacity(0.55) : heatTint.opacity(heatOpacity(seconds)))
            .frame(width: size, height: size)
            .overlay {
                if hovered == day {
                    RoundedRectangle(cornerRadius: 2.5).stroke(Palette.text.opacity(0.5), lineWidth: 1)
                }
            }
            .onHover { hovered = $0 ? day : (hovered == day ? nil : hovered) }
    }

    private var hoverDetail: String {
        guard let day = hovered else { return " " }
        let seconds = store.focusedSeconds(on: day)
        return day.formatted(.dateTime.year().month().day().weekday(.abbreviated)) + " · " + (seconds < 60 ? "无专注" : seconds.compactDuration)
    }
}

private struct TinyHeatmap: View {
    @EnvironmentObject private var store: FlowStore
    let dates: [Date]
    let groupID: UUID
    let tint: Color
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 5) {
            ForEach(dates, id: \.self) { date in
                let seconds = store.records
                    .filter { $0.groupID == groupID }
                    .reduce(0) { $0 + store.focusedSeconds(of: $1, within: store.statsDayInterval(for: date)) }
                RoundedRectangle(cornerRadius: 3)
                    .fill(seconds == 0 ? Palette.chip.opacity(0.55) : tint.opacity(min(0.95, 0.25 + seconds / 7200)))
                    .aspectRatio(1, contentMode: .fit)
            }
        }
    }
}
