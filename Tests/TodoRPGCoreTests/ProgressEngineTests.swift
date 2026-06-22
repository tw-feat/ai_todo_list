import Foundation
import Testing
@testable import TodoRPGCore

struct ProgressEngineTests {
    @Test func awardUsesDifficultyAndPriority() {
        let normal = TodoTask(title: "普通任务", priority: .normal, difficulty: .easy)
        let urgent = TodoTask(title: "紧急任务", priority: .urgent, difficulty: .hard)

        #expect(ProgressEngine.award(for: urgent).coins > ProgressEngine.award(for: normal).coins)
        #expect(ProgressEngine.award(for: urgent).xp == ProgressEngine.award(for: urgent).coins * 2)
    }

    @Test func completionIsIdempotentAndUndoRestoresBalance() {
        let task = TodoTask(title: "完成测试", dimension: .knowledge, priority: .important, difficulty: .medium)
        var snapshot = AppSnapshot(tasks: [task])

        let firstAward = ProgressEngine.complete(taskID: task.id, snapshot: &snapshot)
        let secondAward = ProgressEngine.complete(taskID: task.id, snapshot: &snapshot)

        #expect(firstAward != nil)
        #expect(secondAward == nil)
        #expect(snapshot.profile.coins == firstAward?.coins)
        #expect(snapshot.profile.dimensionXP[.knowledge] == firstAward?.dimensionGains.first(where: { $0.dimension == .knowledge })?.points)
        #expect(snapshot.profile.dimensionXP[.execution] ?? 0 > 0)

        #expect(ProgressEngine.undoCompletion(taskID: task.id, snapshot: &snapshot))
        #expect(snapshot.profile.coins == 0)
        #expect(snapshot.profile.totalXP == 0)
        #expect(snapshot.tasks[0].status == .pending)
    }

    @Test func completionWritesTraceablePointHistoryAndUndoRemovesIt() {
        let now = Date(timeIntervalSince1970: 1_767_312_000)
        let task = TodoTask(
            title: "完成今日核心交互",
            dimension: .work,
            dimensionGains: [
                DimensionGain(dimension: .work, points: 3),
                DimensionGain(dimension: .knowledge, points: 2)
            ],
            priority: .important,
            difficulty: .hard
        )
        var snapshot = AppSnapshot(tasks: [task])

        let award = ProgressEngine.complete(taskID: task.id, snapshot: &snapshot, now: now)
        let event = snapshot.pointHistory?.first

        #expect(award != nil)
        #expect(event?.taskID == task.id)
        #expect(event?.taskTitle == task.title)
        #expect(event?.coins == award?.coins)
        #expect(event?.xp == award?.xp)
        #expect(event?.occurredAt == now)
        #expect(event?.dimensionGains.contains(DimensionGain(dimension: .execution, points: 3)) == true)
        #expect(event?.dimensionGains.contains(where: { $0.dimension == .work && $0.points > 0 }) == true)
        #expect(snapshot.dailyRecords.first?.completedTaskIDs.contains(task.id) == true)

        #expect(ProgressEngine.undoCompletion(taskID: task.id, snapshot: &snapshot, now: now))
        #expect(snapshot.pointHistory?.contains(where: { $0.taskID == task.id }) == false)
        #expect(snapshot.dailyRecords.contains(where: { $0.completedTaskIDs.contains(task.id) }) == false)
    }

    @Test func manualMilestoneCompletionIsIdempotentAndCancelable() {
        let milestone = GoalMilestone(title: "每周至少 3 次训练", targetCount: 12, currentCount: 4)
        let goal = MajorGoal(title: "建立运动习惯", milestones: [milestone])
        var snapshot = AppSnapshot(majorGoals: [goal])

        let first = ProgressEngine.completeMilestone(goalID: goal.id, milestoneID: milestone.id, snapshot: &snapshot)
        let second = ProgressEngine.completeMilestone(goalID: goal.id, milestoneID: milestone.id, snapshot: &snapshot)
        let completed = snapshot.majorGoals[0].milestones![0]

        #expect(first)
        #expect(!second)
        #expect(completed.currentCount == 12)
        #expect(completed.progressEvents?.filter { $0.taskID == nil }.count == 1)

        let unlinked = ProgressEngine.cancelMilestoneCompletion(goalID: goal.id, milestoneID: milestone.id, snapshot: &snapshot)
        let canceled = snapshot.majorGoals[0].milestones![0]

        #expect(unlinked.isEmpty)
        #expect(canceled.currentCount == 0)
        #expect(!canceled.isCompleted)
        #expect(canceled.progressEvents?.isEmpty != false)
    }

    @Test func cancelingLinkedMilestoneKeepsTaskCompletionAndCanRelink() {
        let milestone = GoalMilestone(title: "完成一次训练")
        let goal = MajorGoal(title: "建立运动习惯", milestones: [milestone])
        let task = TodoTask(
            title: "完成一次训练",
            source: .majorGoal,
            relatedMajorGoalID: goal.id,
            relatedMilestoneID: milestone.id
        )
        var snapshot = AppSnapshot(tasks: [task], majorGoals: [goal])

        let award = ProgressEngine.complete(taskID: task.id, snapshot: &snapshot)
        #expect(award != nil)
        #expect(snapshot.majorGoals[0].milestones![0].isCompleted)
        #expect(snapshot.pointHistory?.first?.taskID == task.id)
        #expect(snapshot.pointHistory?.first?.taskTitle == task.title)
        #expect(snapshot.pointHistory?.first?.coins == award?.coins)

        let unlinked = ProgressEngine.cancelMilestoneCompletion(
            goalID: goal.id,
            milestoneID: milestone.id,
            snapshot: &snapshot,
            unlinkRelatedTasks: true
        )

        #expect(unlinked == [task.id])
        #expect(snapshot.tasks[0].status == .completed)
        #expect(snapshot.tasks[0].awardedCoins == award?.coins)
        #expect(snapshot.tasks[0].relatedMajorGoalID == goal.id)
        #expect(snapshot.tasks[0].relatedMilestoneID == nil)
        #expect(!snapshot.majorGoals[0].milestones![0].isCompleted)

        let previous = snapshot.tasks[0]
        var relinked = previous
        relinked.relatedMilestoneID = milestone.id
        snapshot.tasks[0] = relinked
        ProgressEngine.syncMilestoneProgressForUpdatedTask(previous: previous, updated: relinked, snapshot: &snapshot)

        #expect(snapshot.majorGoals[0].milestones![0].isCompleted)
        #expect(snapshot.majorGoals[0].milestones![0].progressEvents?.count == 1)
    }

    @Test func deletingMilestoneUnlinksTasksButKeepsTaskCompletion() {
        let now = Date(timeIntervalSince1970: 1_767_312_000)
        let taskID = UUID()
        let milestone = GoalMilestone(
            title: "跑通 Todo 闭环",
            isCompleted: true,
            currentCount: 1,
            completedAt: now,
            progressEvents: [
                MilestoneProgressEvent(taskID: taskID, title: "跑通 Todo 闭环", occurredAt: now)
            ]
        )
        let goal = MajorGoal(
            title: "完成 App 第一版",
            progress: 1,
            milestones: [milestone],
            isArchived: true,
            completedAt: now
        )
        let task = TodoTask(
            id: taskID,
            title: "跑通 Todo 闭环",
            status: .completed,
            source: .majorGoal,
            completedAt: now,
            relatedMajorGoalID: goal.id,
            relatedMilestoneID: milestone.id
        )
        var snapshot = AppSnapshot(tasks: [task], majorGoals: [goal])

        let unlinked = ProgressEngine.deleteMilestone(
            goalID: goal.id,
            milestoneID: milestone.id,
            snapshot: &snapshot
        )

        #expect(unlinked == [taskID])
        #expect(snapshot.tasks[0].status == TodoStatus.completed)
        #expect(snapshot.tasks[0].relatedMajorGoalID == goal.id)
        #expect(snapshot.tasks[0].relatedMilestoneID == nil)
        #expect(snapshot.majorGoals[0].milestones?.isEmpty == true)
        #expect(snapshot.majorGoals[0].progress == 0)
        #expect(snapshot.majorGoals[0].isArchived == false)
        #expect(snapshot.majorGoals[0].completedAt == nil)
    }

    @Test func progressMilestoneAdvancesWithLinkedTasksAndRollsBackOnUndo() {
        let milestone = GoalMilestone(title: "四周完成 2 次训练", targetCount: 2, currentCount: 0)
        let goal = MajorGoal(title: "建立稳定运动习惯", milestones: [milestone])
        let firstTask = TodoTask(
            title: "完成一次 30 分钟训练",
            dimension: .fitness,
            source: .majorGoal,
            relatedMajorGoalID: goal.id,
            relatedMilestoneID: milestone.id
        )
        let secondTask = TodoTask(
            title: "完成第二次训练",
            dimension: .fitness,
            source: .majorGoal,
            relatedMajorGoalID: goal.id,
            relatedMilestoneID: milestone.id
        )
        var snapshot = AppSnapshot(tasks: [firstTask, secondTask], majorGoals: [goal])

        let firstAward = ProgressEngine.complete(taskID: firstTask.id, snapshot: &snapshot)
        let duplicateAward = ProgressEngine.complete(taskID: firstTask.id, snapshot: &snapshot)
        var updatedMilestone = snapshot.majorGoals[0].milestones![0]

        #expect(firstAward != nil)
        #expect(duplicateAward == nil)
        #expect(updatedMilestone.currentCount == 1)
        #expect(!updatedMilestone.isCompleted)
        #expect(updatedMilestone.progressEvents?.count == 1)
        #expect(snapshot.majorGoals[0].progress == 0.5)
        #expect(snapshot.majorGoals[0].isArchived == false)

        let secondAward = ProgressEngine.complete(taskID: secondTask.id, snapshot: &snapshot)
        updatedMilestone = snapshot.majorGoals[0].milestones![0]

        #expect(secondAward != nil)
        #expect(updatedMilestone.currentCount == 2)
        #expect(updatedMilestone.isCompleted)
        #expect(updatedMilestone.completedAt != nil)
        #expect(updatedMilestone.progressEvents?.count == 2)
        #expect(snapshot.majorGoals[0].progress == 1)
        #expect(snapshot.majorGoals[0].isArchived == true)

        #expect(ProgressEngine.undoCompletion(taskID: secondTask.id, snapshot: &snapshot))
        updatedMilestone = snapshot.majorGoals[0].milestones![0]

        #expect(updatedMilestone.currentCount == 1)
        #expect(!updatedMilestone.isCompleted)
        #expect(updatedMilestone.completedAt == nil)
        #expect(updatedMilestone.progressEvents?.count == 1)
        #expect(snapshot.majorGoals[0].progress == 0.5)
        #expect(snapshot.majorGoals[0].isArchived == false)
    }

    @Test func importingMilestonesCreatesLinkedTasksOnSelectedDateAndSkipsCompletedOrDuplicateItems() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let firstDay = calendar.date(from: DateComponents(year: 2026, month: 6, day: 22))!
        let secondDay = calendar.date(from: DateComponents(year: 2026, month: 6, day: 23))!

        let existingMilestone = GoalMilestone(title: "跑通 Todo 闭环")
        let freshMilestone = GoalMilestone(title: "完成 AI 设置与任务编辑")
        let completedMilestone = GoalMilestone(title: "真机输入验收", isCompleted: true, currentCount: 1)
        let goal = MajorGoal(
            title: "完成 App 第一版",
            milestones: [existingMilestone, freshMilestone, completedMilestone]
        )
        let existingTask = TodoTask(
            title: existingMilestone.title,
            scheduledDay: firstDay,
            source: .majorGoal,
            relatedMajorGoalID: goal.id,
            relatedMilestoneID: existingMilestone.id
        )
        var snapshot = AppSnapshot(tasks: [existingTask], majorGoals: [goal])

        let selectedIDs: Set<UUID> = [
            existingMilestone.id,
            freshMilestone.id,
            completedMilestone.id
        ]
        let firstImport = ProgressEngine.importMilestonesFromGoal(
            goalID: goal.id,
            milestoneIDs: selectedIDs,
            scheduledDay: firstDay,
            snapshot: &snapshot,
            calendar: calendar
        ) { _, _ in .work }

        #expect(firstImport == 1)
        #expect(snapshot.tasks.count == 2)
        let importedTask = snapshot.tasks.first { $0.relatedMilestoneID == freshMilestone.id }
        #expect(importedTask?.scheduledDay == firstDay)
        #expect(importedTask?.source == .majorGoal)
        #expect(importedTask?.relatedMajorGoalID == goal.id)
        #expect(importedTask?.dimension == .work)
        #expect(importedTask?.notes == "关联大事件：完成 App 第一版")
        #expect(snapshot.tasks.contains { $0.relatedMilestoneID == completedMilestone.id } == false)

        let duplicateImport = ProgressEngine.importMilestonesFromGoal(
            goalID: goal.id,
            milestoneIDs: selectedIDs,
            scheduledDay: firstDay,
            snapshot: &snapshot,
            calendar: calendar
        )
        #expect(duplicateImport == 0)
        #expect(snapshot.tasks.count == 2)

        let nextDayImport = ProgressEngine.importMilestonesFromGoal(
            goalID: goal.id,
            milestoneIDs: selectedIDs,
            scheduledDay: secondDay,
            snapshot: &snapshot,
            calendar: calendar
        )
        #expect(nextDayImport == 2)
        #expect(snapshot.tasks.filter { calendar.isDate($0.scheduledDay, inSameDayAs: secondDay) }.count == 2)
        #expect(snapshot.tasks.filter { $0.relatedMilestoneID == completedMilestone.id }.isEmpty)
    }

    @Test func rewardCannotOverdrawCoins() {
        let reward = Reward(title: "电影", cost: 150)
        var snapshot = AppSnapshot(profile: CharacterProfile(coins: 100), rewards: [reward])
        #expect(ProgressEngine.redeem(rewardID: reward.id, snapshot: &snapshot) == nil)
        #expect(snapshot.profile.coins == 100)
    }

    @Test func rewardWithZeroStockCannotBeRedeemedAndKeepsHistoryUntouched() {
        let reward = Reward(title: "限量咖啡", cost: 80, stock: 0)
        var snapshot = AppSnapshot(
            profile: CharacterProfile(coins: 500),
            rewards: [reward],
            redemptions: []
        )

        let availability = ProgressEngine.availability(for: reward, in: snapshot)
        let redemption = ProgressEngine.redeem(rewardID: reward.id, snapshot: &snapshot)

        #expect(!availability.canRedeem)
        #expect(availability.reason == "库存不足")
        #expect(redemption == nil)
        #expect(snapshot.profile.coins == 500)
        #expect(snapshot.rewards[0].stock == 0)
        #expect(snapshot.redemptions.isEmpty)
    }

    @Test func rewardCooldownAndWeeklyLimitBlockRedemption() {
        let now = Date(timeIntervalSince1970: 1_767_312_000)
        let reward = Reward(title: "电影", cost: 100, cooldownDays: 3, isWeeklyLimited: true)
        let redemption = Redemption(rewardID: reward.id, rewardTitle: reward.title, cost: 100, redeemedAt: now)
        let snapshot = AppSnapshot(
            profile: CharacterProfile(coins: 500),
            rewards: [reward],
            redemptions: [redemption]
        )

        let availability = ProgressEngine.availability(for: reward, in: snapshot, now: now)

        #expect(!availability.canRedeem)
        #expect(availability.reason != nil)
    }

    @Test func redemptionWritesHistoryAndReducesStock() {
        let reward = Reward(title: "咖啡", cost: 80, rarity: .rare, stock: 1)
        var snapshot = AppSnapshot(
            profile: CharacterProfile(coins: 120),
            rewards: [reward]
        )

        let redemption = ProgressEngine.redeem(rewardID: reward.id, snapshot: &snapshot)

        #expect(redemption?.rewardTitle == "咖啡")
        #expect(snapshot.profile.coins == 40)
        #expect(snapshot.rewards[0].stock == 0)
        #expect(snapshot.redemptions.first?.rewardID == reward.id)
        #expect(snapshot.redemptions.first?.cost == 80)
        #expect(!ProgressEngine.availability(for: snapshot.rewards[0], in: snapshot).canRedeem)
        #expect(ProgressEngine.availability(for: snapshot.rewards[0], in: snapshot).reason == "库存不足")
    }

    @Test func redemptionPreservesEarnedPointHistoryForRating() {
        let reward = Reward(title: "咖啡", cost: 80, rarity: .rare, stock: 2)
        let taskID = UUID()
        let earnedEvent = PointHistoryEvent(
            taskID: taskID,
            taskTitle: "完成核心交互",
            coins: 120,
            xp: 240,
            dimensionGains: [DimensionGain(dimension: .execution, points: 2)]
        )
        var snapshot = AppSnapshot(
            profile: CharacterProfile(coins: 120),
            rewards: [reward],
            pointHistory: [earnedEvent]
        )

        let beforeEarnedCoins = snapshot.pointHistory?.reduce(0) { $0 + $1.coins }
        let redemption = ProgressEngine.redeem(rewardID: reward.id, snapshot: &snapshot)
        let afterEarnedCoins = snapshot.pointHistory?.reduce(0) { $0 + $1.coins }

        #expect(redemption != nil)
        #expect(snapshot.profile.coins == 40)
        #expect(beforeEarnedCoins == 120)
        #expect(afterEarnedCoins == 120)
        #expect(snapshot.pointHistory?.first == earnedEvent)
        #expect(snapshot.redemptions.first?.cost == 80)
    }

    @Test func levelProgressGrowsGradually() {
        #expect(LevelingEngine.level(for: 0) == 1)
        #expect(LevelingEngine.level(for: 100) == 2)
        #expect(LevelingEngine.level(for: 250) == 3)
    }

    @Test func quarterRatingUsesDimensionAndEarnedCoinProgressEqually() {
        #expect(QuarterClock.rating(for: [:], coinsEarned: 0) == "C")

        let fullDimensionXP = Dictionary(
            uniqueKeysWithValues: LifeDimension.allCases.map {
                ($0, QuarterClock.quarterDimensionCap(for: $0))
            }
        )
        #expect(QuarterClock.rating(for: fullDimensionXP, coinsEarned: 0) == "B")
        #expect(QuarterClock.rating(for: [:], coinsEarned: QuarterClock.quarterCoinFullScore) == "B")

        let sixtyPercentDimensionXP = Dictionary(
            uniqueKeysWithValues: LifeDimension.allCases.map {
                ($0, Int(Double(QuarterClock.quarterDimensionCap(for: $0)) * 0.60))
            }
        )
        #expect(QuarterClock.rating(for: sixtyPercentDimensionXP, coinsEarned: Int(Double(QuarterClock.quarterCoinFullScore) * 0.60)) == "A")

        let eightyPercentDimensionXP = Dictionary(
            uniqueKeysWithValues: LifeDimension.allCases.map {
                ($0, Int(Double(QuarterClock.quarterDimensionCap(for: $0)) * 0.80))
            }
        )
        #expect(QuarterClock.rating(for: eightyPercentDimensionXP, coinsEarned: Int(Double(QuarterClock.quarterCoinFullScore) * 0.80)) == "S")
    }

    @Test func dimensionRankUsesDimensionSpecificLabelsAndQuarterCaps() {
        let executionStart = QuarterClock.rank(for: 0, dimension: .execution)
        let workTop = QuarterClock.rank(for: 360, dimension: .work)
        let lifeTop = QuarterClock.rank(for: 360, dimension: .life)

        #expect(QuarterClock.quarterDimensionCap(for: .execution) == 900)
        #expect(QuarterClock.quarterDimensionCap(for: .knowledge) == 450)
        #expect(executionStart.level == 1)
        #expect(executionStart.label == "平平无奇")
        #expect(workTop.level == 5)
        #expect(workTop.label == "交付王牌")
        #expect(lifeTop.label == "理想日常")
        #expect(workTop.detail.contains("工作输出"))
        #expect(QuarterClock.rankProfile(for: .execution, level: 1).stage == "觉醒前夜")
        #expect(QuarterClock.rankProfile(for: .work, level: 1).stage == "交付起步")
        #expect(QuarterClock.rankProfile(for: .life, level: 5).actionHint.contains("下季度"))
        #expect(QuarterClock.rankProfiles(for: .knowledge).map(\.stage) != QuarterClock.rankProfiles(for: .fitness).map(\.stage))
    }

    @Test func weightedDimensionProgressCapsOverflowValues() {
        let overflowXP = Dictionary(
            uniqueKeysWithValues: LifeDimension.allCases.map {
                ($0, QuarterClock.quarterDimensionCap(for: $0) + 999)
            }
        )

        #expect(QuarterClock.weightedDimensionPoints(overflowXP) == QuarterClock.quarterDimensionFullScore)
    }
}
