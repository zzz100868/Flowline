import Foundation

public struct FocusPauseInterval: Codable, Equatable, Hashable, Sendable {
    public var start: Date
    public var end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = max(start, end)
    }

    public func overlap(with interval: DateInterval) -> TimeInterval {
        max(0, min(end, interval.end).timeIntervalSince(max(start, interval.start)))
    }
}

public enum FocusTimeline {
    public static func focusedSeconds(
        startedAt: Date,
        endedAt: Date,
        pauseIntervals: [FocusPauseInterval],
        within interval: DateInterval
    ) -> TimeInterval {
        let start = max(startedAt, interval.start)
        let end = min(endedAt, interval.end)
        guard end > start else { return 0 }
        let clipped = DateInterval(start: start, end: end)
        let paused = pauseIntervals.reduce(0) { $0 + $1.overlap(with: clipped) }
        return max(0, end.timeIntervalSince(start) - paused)
    }
}

public enum FocusCalendar {
    public static let statsDayOffset: TimeInterval = 3600

    public static func statsDay(containing date: Date, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: date.addingTimeInterval(-statsDayOffset))
    }
}

public struct FocusTimerEngine: Codable, Equatable {
    public var title: String
    public var note: String
    public var groupID: UUID
    public var wallStartedAt: Date
    public var runningSince: Date?
    public var accumulatedFocusedSeconds: TimeInterval
    public var accumulatedPausedSeconds: TimeInterval
    public var pausedSince: Date?
    public var pauseIntervals: [FocusPauseInterval]?
    public var pauseIntervalsComplete: Bool?

    public init(
        title: String,
        note: String,
        groupID: UUID,
        wallStartedAt: Date,
        runningSince: Date?,
        accumulatedFocusedSeconds: TimeInterval,
        accumulatedPausedSeconds: TimeInterval,
        pausedSince: Date?,
        pauseIntervals: [FocusPauseInterval]? = nil,
        pauseIntervalsComplete: Bool? = true
    ) {
        self.title = title
        self.note = note
        self.groupID = groupID
        self.wallStartedAt = wallStartedAt
        self.runningSince = runningSince
        self.accumulatedFocusedSeconds = accumulatedFocusedSeconds
        self.accumulatedPausedSeconds = accumulatedPausedSeconds
        self.pausedSince = pausedSince
        self.pauseIntervals = pauseIntervals
        self.pauseIntervalsComplete = pauseIntervalsComplete
    }

    public var isPaused: Bool { runningSince == nil }

    public func focusedElapsed(at date: Date) -> TimeInterval {
        accumulatedFocusedSeconds + (runningSince.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    public func pausedElapsed(at date: Date) -> TimeInterval {
        accumulatedPausedSeconds + (pausedSince.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    public mutating func pause(at date: Date) {
        guard let runningSince else { return }
        accumulatedFocusedSeconds += max(0, date.timeIntervalSince(runningSince))
        self.runningSince = nil
        pausedSince = date
    }

    public mutating func resume(at date: Date) {
        guard runningSince == nil else { return }
        if let pausedSince {
            accumulatedPausedSeconds += max(0, date.timeIntervalSince(pausedSince))
            pauseIntervals = (pauseIntervals ?? []) + [.init(start: pausedSince, end: date)]
        }
        self.pausedSince = nil
        runningSince = date
    }

    public func completedPauseIntervals(at date: Date) -> [FocusPauseInterval] {
        var result = pauseIntervals ?? []
        if let pausedSince {
            result.append(.init(start: pausedSince, end: date))
        }
        return result
    }

    public func precisePauseIntervals(at date: Date) -> [FocusPauseInterval]? {
        pauseIntervalsComplete == true ? completedPauseIntervals(at: date) : nil
    }
}
