import Foundation
import FlowCore

struct LegacyTimer: Codable {
    var title: String
    var note: String
    var groupID: UUID
    var wallStartedAt: Date
    var runningSince: Date?
    var accumulatedFocusedSeconds: TimeInterval
    var accumulatedPausedSeconds: TimeInterval
    var pausedSince: Date?
}

let start = Date(timeIntervalSince1970: 1_000)
var timer = FocusTimerEngine(
    title: "Flow", note: "", groupID: UUID(), wallStartedAt: start,
    runningSince: start, accumulatedFocusedSeconds: 0,
    accumulatedPausedSeconds: 0, pausedSince: nil
)

timer.pause(at: start.addingTimeInterval(10))
precondition(timer.focusedElapsed(at: start.addingTimeInterval(70)) == 10)
precondition(timer.pausedElapsed(at: start.addingTimeInterval(70)) == 60)

timer.resume(at: start.addingTimeInterval(70))
precondition(timer.focusedElapsed(at: start.addingTimeInterval(80)) == 20)
precondition(timer.pausedElapsed(at: start.addingTimeInterval(80)) == 60)

print("PASS: pause excluded from focused time; resume continues from focused total")

// 模拟笔记本待机 8 小时：进程冻结期间没有任何 tick，唤醒后按墙钟差值应完整计入
let sleepGap: TimeInterval = 8 * 3600
precondition(timer.focusedElapsed(at: start.addingTimeInterval(80 + sleepGap)) == 20 + sleepGap)
precondition(timer.pausedElapsed(at: start.addingTimeInterval(80 + sleepGap)) == 60)

// 入睡前落盘、唤醒后恢复：运行状态、开始时刻和累计时间都必须保持。
let runningSnapshot = try! JSONEncoder().encode(timer)
let restoredRunning = try! JSONDecoder().decode(FocusTimerEngine.self, from: runningSnapshot)
precondition(restoredRunning.wallStartedAt == timer.wallStartedAt)
precondition(!restoredRunning.isPaused)
precondition(restoredRunning.focusedElapsed(at: start.addingTimeInterval(80 + sleepGap)) == 20 + sleepGap)

// 暂停状态下待机：待机时长只计入暂停，不混入专注
timer.pause(at: start.addingTimeInterval(80 + sleepGap))
precondition(timer.focusedElapsed(at: start.addingTimeInterval(80 + sleepGap * 2)) == 20 + sleepGap)
precondition(timer.pausedElapsed(at: start.addingTimeInterval(80 + sleepGap * 2)) == 60 + sleepGap)

let pausedSnapshot = try! JSONEncoder().encode(timer)
var restoredPaused = try! JSONDecoder().decode(FocusTimerEngine.self, from: pausedSnapshot)
precondition(restoredPaused.isPaused)
precondition(restoredPaused.focusedElapsed(at: start.addingTimeInterval(80 + sleepGap * 2)) == 20 + sleepGap)
precondition(restoredPaused.pausedElapsed(at: start.addingTimeInterval(80 + sleepGap * 2)) == 60 + sleepGap)
restoredPaused.resume(at: start.addingTimeInterval(80 + sleepGap * 2))
precondition(!restoredPaused.isPaused)
precondition(restoredPaused.completedPauseIntervals(at: start.addingTimeInterval(81 + sleepGap * 2)).last?.end == start.addingTimeInterval(80 + sleepGap * 2))

print("PASS: standby preserves running/paused state across persistence and counts time correctly")

// 跨日记录：暂停发生在哪一天，就只从那一天扣除。
let crossDayStart = Date(timeIntervalSince1970: 100_000)
let midnight = crossDayStart.addingTimeInterval(3600)
let crossDayEnd = midnight.addingTimeInterval(3600)
let pauses = [FocusPauseInterval(start: midnight, end: crossDayEnd)]
let firstDay = DateInterval(start: crossDayStart, end: midnight)
let secondDay = DateInterval(start: midnight, end: crossDayEnd)
precondition(FocusTimeline.focusedSeconds(startedAt: crossDayStart, endedAt: crossDayEnd, pauseIntervals: pauses, within: firstDay) == 3600)
precondition(FocusTimeline.focusedSeconds(startedAt: crossDayStart, endedAt: crossDayEnd, pauseIntervals: pauses, within: secondDay) == 0)

print("PASS: pause intervals are attributed to the exact side of a date boundary")

var shanghai = Calendar(identifier: .gregorian)
shanghai.timeZone = TimeZone(identifier: "Asia/Shanghai")!
let afterMidnight = shanghai.date(from: DateComponents(year: 2026, month: 7, day: 21, hour: 0, minute: 30))!
let afterCutoff = shanghai.date(from: DateComponents(year: 2026, month: 7, day: 21, hour: 1, minute: 1))!
let july20 = shanghai.date(from: DateComponents(year: 2026, month: 7, day: 20))!
let july21 = shanghai.date(from: DateComponents(year: 2026, month: 7, day: 21))!
precondition(FocusCalendar.statsDay(containing: afterMidnight, calendar: shanghai) == july20)
precondition(FocusCalendar.statsDay(containing: afterCutoff, calendar: shanghai) == july21)

print("PASS: the statistical day switches at 01:00")

let legacy = LegacyTimer(
    title: "旧计时", note: "", groupID: UUID(), wallStartedAt: start,
    runningSince: start, accumulatedFocusedSeconds: 12,
    accumulatedPausedSeconds: 3, pausedSince: nil
)
let migrated = try! JSONDecoder().decode(FocusTimerEngine.self, from: JSONEncoder().encode(legacy))
precondition(migrated.pauseIntervals == nil)
precondition(migrated.pauseIntervalsComplete == nil)
precondition(migrated.precisePauseIntervals(at: start.addingTimeInterval(20)) == nil)

print("PASS: timers saved before pause intervals remain decodable")
