import SwiftUI
import FlowCore

typealias FocusTimerEngine = FlowCore.FocusTimerEngine

enum MainTab: String, Codable, CaseIterable, Identifiable {
    case today = "今天"
    case todo = "清单"
    case timer = "计时"
    case insight = "统计"
    var id: String { rawValue }
}

enum FullScreenRoute: String, Identifiable {
    case upcoming, inbox, tags, settings
    var id: String { rawValue }
}

enum InsightSection: String, CaseIterable, Identifiable {
    case time = "时间"
    case activity = "动态"
    case goals = "目标"
    var id: String { rawValue }
}

enum InsightPeriod: String, Codable, CaseIterable, Identifiable {
    case day = "天"
    case week = "周"
    case month = "月"
    case year = "年"
    var id: String { rawValue }
}

enum DayBucket: String, Codable, CaseIterable, Identifiable {
    case unscheduled, morning, afternoon, evening
    var id: String { rawValue }

    var title: String {
        switch self {
        case .unscheduled: "尚未安排时间"
        case .morning: "早上"
        case .afternoon: "下午"
        case .evening: "晚上"
        }
    }

    var symbol: String {
        switch self {
        case .unscheduled: "archivebox.fill"
        case .morning: "sunrise.fill"
        case .afternoon: "sun.max.fill"
        case .evening: "moon.fill"
        }
    }

    var tint: Color {
        switch self {
        case .unscheduled: Palette.secondaryText
        case .morning: Palette.morning
        case .afternoon: Palette.afternoon
        case .evening: Palette.evening
        }
    }
}

struct CalendarGroup: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var colorHex: String
    var isVisible: Bool

    var color: Color { Color(hex: colorHex) }

    static let defaults: [CalendarGroup] = [
        .init(id: UUID(), name: "数学", colorHex: "C62AD9", isVisible: true),
        .init(id: UUID(), name: "英语", colorHex: "FF8A2A", isVisible: true),
        .init(id: UUID(), name: "日历", colorHex: "3D9CFF", isVisible: true),
        .init(id: UUID(), name: "408", colorHex: "466DE8", isVisible: true)
    ]
}

struct TodoGroup: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var colorHex: String

    var color: Color { Color(hex: colorHex) }

    static let defaults: [TodoGroup] = [
        .init(id: UUID(), name: "默认", colorHex: "7C5CE7")
    ]
}

struct FocusRecord: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var note: String
    var groupID: UUID
    var startedAt: Date
    var endedAt: Date
    var focusedSeconds: TimeInterval
    var pausedSeconds: TimeInterval
    var pauseIntervals: [FocusPauseInterval]?
}

struct ReminderItem: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var note: String
    var groupID: UUID
    var date: Date?
    var bucket: DayBucket
    var isCompleted: Bool
    var createdAt: Date
}

struct StudyTodo: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var note: String
    var groupID: UUID
    // 有日期的是“每日 Todo”，nil 表示长期 Todo。日期只用于归档，不会触发自动删除。
    var date: Date?
    var isCompleted: Bool
    var createdAt: Date
    var completedAt: Date?
}

enum GoalCadence: String, Codable, CaseIterable, Identifiable {
    case daily = "每日"
    case weekly = "每周"
    case monthly = "每月"
    var id: String { rawValue }
}

struct GoalBoard: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var groupID: UUID
    var cadence: GoalCadence
    var targetMinutes: Int
}

struct InspirationQuote: Identifiable, Codable, Hashable {
    var id: UUID
    var text: String
    var source: String
    var createdAt: Date
}

struct ComposerContext: Identifiable {
    enum Mode { case reminder, timer }
    let id = UUID()
    var mode: Mode
    var date: Date?
    var bucket: DayBucket
}

struct PersistedData: Codable {
    var groups: [CalendarGroup]
    var todoGroups: [TodoGroup]
    var records: [FocusRecord]
    var reminders: [ReminderItem]
    var studyTodos: [StudyTodo]
    var goals: [GoalBoard]
    var quotes: [InspirationQuote]
    var timer: FocusTimerEngine?

    init(
        groups: [CalendarGroup],
        todoGroups: [TodoGroup],
        records: [FocusRecord],
        reminders: [ReminderItem],
        studyTodos: [StudyTodo],
        goals: [GoalBoard],
        quotes: [InspirationQuote],
        timer: FocusTimerEngine?
    ) {
        self.groups = groups
        self.todoGroups = todoGroups
        self.records = records
        self.reminders = reminders
        self.studyTodos = studyTodos
        self.goals = goals
        self.quotes = quotes
        self.timer = timer
    }

    private enum CodingKeys: String, CodingKey {
        case groups, todoGroups, records, reminders, studyTodos, goals, quotes, timer
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        groups = try container.decodeIfPresent([CalendarGroup].self, forKey: .groups) ?? []
        todoGroups = try container.decodeIfPresent([TodoGroup].self, forKey: .todoGroups) ?? []
        records = try container.decodeIfPresent([FocusRecord].self, forKey: .records) ?? []
        reminders = try container.decodeIfPresent([ReminderItem].self, forKey: .reminders) ?? []
        studyTodos = try container.decodeIfPresent([StudyTodo].self, forKey: .studyTodos) ?? []
        goals = try container.decodeIfPresent([GoalBoard].self, forKey: .goals) ?? []
        quotes = try container.decodeIfPresent([InspirationQuote].self, forKey: .quotes) ?? []
        timer = try container.decodeIfPresent(FocusTimerEngine.self, forKey: .timer)
    }

    static var empty: PersistedData {
        .init(groups: CalendarGroup.defaults, todoGroups: TodoGroup.defaults, records: [], reminders: [], studyTodos: [], goals: [], quotes: [], timer: nil)
    }
}

extension TimeInterval {
    var compactDuration: String {
        let seconds = max(0, Int(self))
        if seconds == 0 { return "0分钟" }
        if seconds < 60 { return "<1分钟" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)分钟" }
        let hours = minutes / 60
        let remainder = minutes % 60
        return remainder == 0 ? "\(hours)小时" : "\(hours)小时\(remainder)分钟"
    }
}

extension Date {
    var dayStart: Date { Calendar.current.startOfDay(for: self) }
}
