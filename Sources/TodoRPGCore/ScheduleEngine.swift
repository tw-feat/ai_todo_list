import Foundation

public struct DailyReview: Equatable, Sendable {
    public var completedCount: Int
    public var totalCount: Int
    public var completionRate: Double
    public var coinsEarned: Int
    public var strongestDimension: LifeDimension?
    public var summary: String
}

public enum ScheduleEngine {
    public static func sorted(
        _ tasks: [TodoTask],
        mode: TaskSortMode,
        calendar: Calendar = .current
    ) -> [TodoTask] {
        tasks.sorted { lhs, rhs in
            if lhs.status != rhs.status { return lhs.status == .pending }

            switch mode {
            case .smart:
                if let lhsStart = lhs.plannedStart, let rhsStart = rhs.plannedStart, lhsStart != rhsStart {
                    return lhsStart < rhsStart
                }
                if lhs.priority != rhs.priority { return priorityRank(lhs.priority) > priorityRank(rhs.priority) }
                if lhs.difficulty != rhs.difficulty { return lhs.difficulty > rhs.difficulty }
                return lhs.createdAt < rhs.createdAt
            case .priority:
                if lhs.priority != rhs.priority { return priorityRank(lhs.priority) > priorityRank(rhs.priority) }
                if lhs.difficulty != rhs.difficulty { return lhs.difficulty > rhs.difficulty }
                return lhs.estimatedMinutes > rhs.estimatedMinutes
            case .easyWins:
                if lhs.estimatedMinutes != rhs.estimatedMinutes { return lhs.estimatedMinutes < rhs.estimatedMinutes }
                if lhs.difficulty != rhs.difficulty { return lhs.difficulty < rhs.difficulty }
                return priorityRank(lhs.priority) > priorityRank(rhs.priority)
            case .deepWork:
                if lhs.difficulty != rhs.difficulty { return lhs.difficulty > rhs.difficulty }
                if lhs.estimatedMinutes != rhs.estimatedMinutes { return lhs.estimatedMinutes > rhs.estimatedMinutes }
                return priorityRank(lhs.priority) > priorityRank(rhs.priority)
            case .fitnessFirst:
                if lhs.dimension != rhs.dimension {
                    if lhs.dimension == .fitness { return true }
                    if rhs.dimension == .fitness { return false }
                }
                return priorityRank(lhs.priority) > priorityRank(rhs.priority)
            case .scheduledTime:
                switch (lhs.plannedStart, rhs.plannedStart) {
                case let (.some(lhsStart), .some(rhsStart)) where lhsStart != rhsStart:
                    return lhsStart < rhsStart
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                default:
                    return lhs.createdAt < rhs.createdAt
                }
            }
        }
    }

    public static func scheduled(
        _ tasks: [TodoTask],
        mode: TaskSortMode = .smart,
        routine: LifeRoutine,
        habit: UsageHabit,
        day: Date = .now,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [TodoTask] {
        let windows = scheduleWindows(for: day, routine: routine, calendar: calendar)
        guard !windows.isEmpty else { return sorted(tasks, mode: mode, calendar: calendar) }

        let ordered = sorted(tasks, mode: mode, calendar: calendar)
        var result: [TodoTask] = []
        var windowIndex = 0
        var cursor = windows[0].start

        if calendar.isDate(day, inSameDayAs: now),
           let afterNow = calendar.date(byAdding: .minute, value: 10, to: now),
           afterNow > cursor {
            cursor = afterNow
        }

        for var task in ordered {
            guard task.status == .pending else {
                result.append(task)
                continue
            }

            let duration = max(5, min(task.estimatedMinutes, 240))
            var placed = false
            let preferredMinute = preferredMinuteForTask(task, routine: routine, habit: habit)

            if let preferredWindowIndex = windows.firstIndex(where: { $0.contains(minute: preferredMinute, calendar: calendar) }) {
                windowIndex = min(max(windowIndex, preferredWindowIndex), windows.count - 1)
                cursor = max(cursor, windows[windowIndex].start)
            }

            while windowIndex < windows.count {
                let window = windows[windowIndex]
                cursor = max(cursor, window.start)
                guard let end = calendar.date(byAdding: .minute, value: duration, to: cursor) else { break }

                if end <= window.end {
                    task.plannedStart = cursor
                    task.plannedEnd = end
                    task.scheduledDay = day
                    cursor = calendar.date(byAdding: .minute, value: duration + 10, to: end) ?? end
                    placed = true
                    break
                }

                windowIndex += 1
                if windowIndex < windows.count {
                    cursor = windows[windowIndex].start
                }
            }

            if !placed {
                task.plannedStart = nil
                task.plannedEnd = nil
            }
            result.append(task)
        }

        return sorted(result, mode: .scheduledTime, calendar: calendar)
    }

    public static func dailyReview(
        tasks: [TodoTask],
        records: [DailyRecord],
        day: Date = .now,
        calendar: Calendar = .current
    ) -> DailyReview {
        let todayTasks = tasks.filter { calendar.isDate($0.scheduledDay, inSameDayAs: day) }
        let completed = todayTasks.filter { $0.status == .completed }
        let total = todayTasks.count
        let rate = total == 0 ? 0 : Double(completed.count) / Double(total)
        let dateKey = DayKey.make(from: day, calendar: calendar)
        let coins = records.first(where: { $0.dateKey == dateKey })?.coinsEarned ?? 0
        let strongestDimension = Dictionary(grouping: completed, by: \.dimension)
            .mapValues(\.count)
            .max { $0.value < $1.value }?
            .key

        let summary: String
        if total == 0 {
            summary = "今天还没有行动。给自己一条很小的任务也算开局。"
        } else if rate >= 0.85 {
            summary = "今天状态很燃，适合收尾一个重要目标。"
        } else if rate >= 0.5 {
            summary = "节奏不错，继续补一个小任务就能稳住连续感。"
        } else {
            summary = "今天先保底，不用硬刚。完成一条简单行动也算推进。"
        }

        return DailyReview(
            completedCount: completed.count,
            totalCount: total,
            completionRate: rate,
            coinsEarned: coins,
            strongestDimension: strongestDimension,
            summary: summary
        )
    }

    public static func recordPlanningHabit(
        _ habit: inout UsageHabit,
        at date: Date = .now,
        calendar: Calendar = .current
    ) {
        let minute = minuteOfDay(for: date, calendar: calendar)
        habit.preferredPlanningMinutes = rollingAverage(
            oldValue: habit.preferredPlanningMinutes,
            newValue: minute,
            oldCount: habit.planningSampleCount
        )
        habit.planningSampleCount += 1
        habit.lastRecordedAt = date
    }

    public static func recordCompletionHabit(
        _ habit: inout UsageHabit,
        task: TodoTask,
        at date: Date = .now,
        calendar: Calendar = .current
    ) {
        let minute = minuteOfDay(for: date, calendar: calendar)
        let oldValue = habit.completionMinutesByDimension[task.dimension]
        habit.completionMinutesByDimension[task.dimension] = rollingAverage(
            oldValue: oldValue,
            newValue: minute,
            oldCount: habit.completionSampleCount
        )
        habit.completionSampleCount += 1
        habit.lastRecordedAt = date
    }

    public static func timeString(minutes: Int) -> String {
        String(format: "%02d:%02d", max(0, minutes) / 60, max(0, minutes) % 60)
    }

    public static func minuteOfDay(for date: Date, calendar: Calendar = .current) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    public static func date(on day: Date, minutes: Int, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: day)
        return calendar.date(byAdding: .minute, value: max(0, min(minutes, 23 * 60 + 59)), to: start) ?? start
    }

    private static func scheduleWindows(
        for day: Date,
        routine: LifeRoutine,
        calendar: Calendar
    ) -> [ScheduleWindow] {
        let weekday = calendar.component(.weekday, from: day)
        let isWorkday = routine.workdayWeekdays.contains(weekday)

        let raw: [(Int, Int)]
        if isWorkday {
            raw = [
                (routine.wakeMinutes + 35, routine.workStartMinutes - 15),
                (routine.lunchStartMinutes, routine.lunchEndMinutes),
                (routine.workEndMinutes + 30, routine.sleepMinutes - 30)
            ]
        } else {
            raw = [
                (routine.wakeMinutes + 60, min(routine.lunchStartMinutes, routine.sleepMinutes - 90)),
                (routine.lunchEndMinutes, routine.sleepMinutes - 45)
            ]
        }

        return raw.compactMap { start, end in
            guard end - start >= 15 else { return nil }
            return ScheduleWindow(
                start: date(on: day, minutes: start, calendar: calendar),
                end: date(on: day, minutes: end, calendar: calendar)
            )
        }
    }

    private static func preferredMinuteForTask(
        _ task: TodoTask,
        routine: LifeRoutine,
        habit: UsageHabit
    ) -> Int {
        if let learned = habit.completionMinutesByDimension[task.dimension] {
            return learned
        }

        switch task.dimension {
        case .fitness:
            return routine.workEndMinutes + 60
        case .knowledge:
            return routine.workEndMinutes + 120
        case .work:
            return routine.workStartMinutes + 60
        case .life:
            return routine.lunchEndMinutes + 30
        case .execution:
            return routine.wakeMinutes + 80
        }
    }

    private static func priorityRank(_ priority: TaskPriority) -> Int {
        switch priority {
        case .normal: 0
        case .important: 1
        case .urgent: 2
        }
    }

    private static func rollingAverage(oldValue: Int?, newValue: Int, oldCount: Int) -> Int {
        guard let oldValue, oldCount > 0 else { return newValue }
        let cappedCount = min(oldCount, 20)
        return Int(((Double(oldValue) * Double(cappedCount)) + Double(newValue)) / Double(cappedCount + 1))
    }
}

private struct ScheduleWindow {
    var start: Date
    var end: Date

    func contains(minute: Int, calendar: Calendar) -> Bool {
        let startMinute = ScheduleEngine.minuteOfDay(for: start, calendar: calendar)
        let endMinute = ScheduleEngine.minuteOfDay(for: end, calendar: calendar)
        return minute >= startMinute && minute <= endMinute
    }
}
