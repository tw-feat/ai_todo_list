import Foundation
import Testing
@testable import TodoRPGCore

struct ScheduleEngineTests {
    @Test func schedulesTasksInsideExplicitRoutineWindows() {
        let calendar = testCalendar
        let day = Date(timeIntervalSince1970: 1_767_225_600) // 2026-01-01 00:00:00 UTC
        let routine = LifeRoutine(
            wakeMinutes: 7 * 60,
            workStartMinutes: 9 * 60,
            lunchStartMinutes: 12 * 60,
            lunchEndMinutes: 13 * 60,
            workEndMinutes: 18 * 60,
            sleepMinutes: 23 * 60,
            workdayWeekdays: [5]
        )
        let tasks = [
            TodoTask(title: "写方案", priority: .urgent, difficulty: .hard, estimatedMinutes: 45, scheduledDay: day),
            TodoTask(title: "跑步", dimension: .fitness, priority: .normal, difficulty: .medium, estimatedMinutes: 30, scheduledDay: day)
        ]

        let scheduled = ScheduleEngine.scheduled(
            tasks,
            mode: .smart,
            routine: routine,
            habit: UsageHabit(),
            day: day,
            now: day,
            calendar: calendar
        )

        #expect(scheduled.allSatisfy { $0.plannedStart != nil && $0.plannedEnd != nil })
        #expect(scheduled[0].plannedStart! < scheduled[1].plannedStart!)
    }

    @Test func recordsPlanningAndCompletionHabits() {
        let calendar = testCalendar
        var habit = UsageHabit()
        let planDate = ScheduleEngine.date(on: .now, minutes: 8 * 60 + 30, calendar: calendar)
        ScheduleEngine.recordPlanningHabit(&habit, at: planDate, calendar: calendar)

        let task = TodoTask(title: "健身", dimension: .fitness)
        let completionDate = ScheduleEngine.date(on: .now, minutes: 20 * 60, calendar: calendar)
        ScheduleEngine.recordCompletionHabit(&habit, task: task, at: completionDate, calendar: calendar)

        #expect(habit.preferredPlanningMinutes == 8 * 60 + 30)
        #expect(habit.completionMinutesByDimension[.fitness] == 20 * 60)
    }

    private var testCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }
}
