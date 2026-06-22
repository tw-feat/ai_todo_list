import Foundation

public struct TaskAward: Equatable, Sendable {
    public let xp: Int
    public let coins: Int
    public let dimensionGains: [DimensionGain]

    public init(xp: Int, coins: Int, dimensionGains: [DimensionGain] = []) {
        self.xp = xp
        self.coins = coins
        self.dimensionGains = dimensionGains
    }
}

public struct RewardAvailability: Equatable, Sendable {
    public var canRedeem: Bool
    public var shortage: Int
    public var reason: String?

    public init(canRedeem: Bool, shortage: Int = 0, reason: String? = nil) {
        self.canRedeem = canRedeem
        self.shortage = shortage
        self.reason = reason
    }
}

public struct DimensionRank: Equatable, Sendable {
    public let level: Int
    public let label: String
    public let detail: String
    public let current: Int
    public let needed: Int

    public init(level: Int, label: String, detail: String, current: Int, needed: Int) {
        self.level = level
        self.label = label
        self.detail = detail
        self.current = current
        self.needed = needed
    }
}

public struct DimensionRankProfile: Equatable, Sendable {
    public let label: String
    public let stage: String
    public let detail: String
    public let actionHint: String

    public init(label: String, stage: String, detail: String, actionHint: String) {
        self.label = label
        self.stage = stage
        self.detail = detail
        self.actionHint = actionHint
    }
}

public enum LevelingEngine {
    public static func level(for totalXP: Int) -> Int {
        var level = 1
        var remaining = max(0, totalXP)
        while remaining >= xpNeededForNextLevel(from: level) {
            remaining -= xpNeededForNextLevel(from: level)
            level += 1
        }
        return level
    }

    public static func progress(for totalXP: Int) -> (current: Int, needed: Int) {
        let level = level(for: totalXP)
        var spent = 0
        if level > 1 {
            for previousLevel in 1..<level {
                spent += xpNeededForNextLevel(from: previousLevel)
            }
        }
        return (max(0, totalXP - spent), xpNeededForNextLevel(from: level))
    }

    public static func xpNeededForNextLevel(from level: Int) -> Int {
        100 + max(0, level - 1) * 50
    }
}

public enum QuarterClock {
    public static func key(for date: Date, calendar: Calendar = .current) -> String {
        let year = calendar.component(.year, from: date)
        let quarter = quarterNumber(for: date, calendar: calendar)
        return "\(year)-Q\(quarter)"
    }

    public static func quarterNumber(for date: Date, calendar: Calendar = .current) -> Int {
        let month = calendar.component(.month, from: date)
        return ((month - 1) / 3) + 1
    }

    public static func daysRemaining(in date: Date, calendar: Calendar = .current) -> Int {
        let quarter = quarterNumber(for: date, calendar: calendar)
        let year = calendar.component(.year, from: date)
        let endMonth = quarter * 3
        var components = DateComponents()
        components.year = year
        components.month = endMonth + 1
        components.day = 1
        let nextQuarterStart = calendar.date(from: components)
            ?? calendar.date(byAdding: .month, value: 3, to: date)
            ?? date
        return max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: nextQuarterStart).day ?? 0)
    }

    public static func startDate(for quarterKey: String, calendar: Calendar = .current) -> Date? {
        let parts = quarterKey.split(separator: "-")
        guard parts.count == 2,
              let year = Int(parts[0]),
              let quarter = Int(parts[1].replacingOccurrences(of: "Q", with: "")) else { return nil }
        var components = DateComponents()
        components.year = year
        components.month = (quarter - 1) * 3 + 1
        components.day = 1
        return calendar.date(from: components)
    }

    public static func rating(for dimensionXP: [LifeDimension: Int], coinsEarned: Int) -> String {
        let progress = ratingProgress(for: dimensionXP, coinsEarned: coinsEarned).combined
        return switch progress {
        case 0..<0.30: "C"
        case 0.30..<0.60: "B"
        case 0.60..<0.80: "A"
        default: "S"
        }
    }

    public static func ratingProgress(for dimensionXP: [LifeDimension: Int], coinsEarned: Int) -> (dimension: Double, coins: Double, combined: Double) {
        let dimensionProgress = min(1, Double(weightedDimensionPoints(dimensionXP)) / Double(quarterDimensionFullScore))
        let coinProgress = min(1, Double(max(0, coinsEarned)) / Double(quarterCoinFullScore))
        return (dimensionProgress, coinProgress, dimensionProgress * 0.5 + coinProgress * 0.5)
    }

    public static func weightedDimensionPoints(_ dimensionXP: [LifeDimension: Int]) -> Int {
        LifeDimension.allCases.reduce(0) { partial, dimension in
            let cap = quarterDimensionCap(for: dimension)
            return partial + min(max(0, dimensionXP[dimension, default: 0]), cap)
        }
    }

    public static func quarterDimensionCap(for dimension: LifeDimension) -> Int {
        let dailyCap = dimension == .execution ? 10 : 5
        return dailyCap * quarterReferenceDays
    }

    public static let quarterReferenceDays = 90
    public static let quarterCoinFullScore = 100 * quarterReferenceDays
    public static let quarterDimensionFullScore = LifeDimension.allCases.reduce(0) { $0 + quarterDimensionCap(for: $1) }

    public static func rank(for points: Int, dimension: LifeDimension) -> DimensionRank {
        let safePoints = max(0, points)
        let cap = quarterDimensionCap(for: dimension)
        let thresholds = [
            0,
            Int(Double(cap) * 0.20),
            Int(Double(cap) * 0.40),
            Int(Double(cap) * 0.60),
            Int(Double(cap) * 0.80)
        ]
        let level = min(5, (thresholds.lastIndex(where: { safePoints >= $0 }) ?? 0) + 1)
        let lower = thresholds[max(0, level - 1)]
        let upper = level >= 5 ? max(safePoints, lower) : thresholds[level]
        let text = rankText(for: dimension, level: level)
        return DimensionRank(
            level: level,
            label: text.label,
            detail: text.detail,
            current: max(0, safePoints - lower),
            needed: max(1, upper - lower)
        )
    }

    public static func rankText(for dimension: LifeDimension, level: Int) -> (label: String, detail: String) {
        let profile = rankProfile(for: dimension, level: level)
        return (profile.label, profile.detail)
    }

    public static func rankTexts(for dimension: LifeDimension) -> [(label: String, detail: String)] {
        rankProfiles(for: dimension).map { ($0.label, $0.detail) }
    }

    public static func rankProfile(for dimension: LifeDimension, level: Int) -> DimensionRankProfile {
        let normalizedLevel = min(5, max(1, level))
        return rankProfiles(for: dimension)[normalizedLevel - 1]
    }

    public static func rankProfiles(for dimension: LifeDimension) -> [DimensionRankProfile] {
        switch dimension {
        case .execution:
            [
                DimensionRankProfile(label: "平平无奇", stage: "觉醒前夜", detail: "行动系统还没完全启动，容易被想法和拖延拉住。", actionHint: "先完成一个 15 分钟内的小行动。"),
                DimensionRankProfile(label: "开始行动", stage: "初醒执行者", detail: "已经能把想法推成动作，拖延感开始下降。", actionHint: "每天锁定 1 个必须完成的关键动作。"),
                DimensionRankProfile(label: "节奏上手", stage: "节奏掌控", detail: "能稳定清掉关键 Todo，开始掌控一天的节拍。", actionHint: "把大任务拆成 2～3 个可以勾掉的步骤。"),
                DimensionRankProfile(label: "破局先锋", stage: "突破手", detail: "遇到复杂任务也能拆开推进，不再只等状态来了再做。", actionHint: "优先处理最卡住整体进度的那个动作。"),
                DimensionRankProfile(label: "行动王牌", stage: "全天候王牌", detail: "几乎每天都能把计划打穿，行动反馈已经形成循环。", actionHint: "保持节奏，并把经验反哺到下一季度。")
            ]
        case .knowledge:
            [
                DimensionRankProfile(label: "初识门道", stage: "好奇心点火", detail: "知识输入刚起步，重点不是多，而是持续接触。", actionHint: "安排一次阅读、课程、复盘或笔记。"),
                DimensionRankProfile(label: "勤勉读者", stage: "稳定输入", detail: "能规律阅读、练习或复盘，认知素材开始积累。", actionHint: "把输入结果写成 1 条可复用结论。"),
                DimensionRankProfile(label: "洞察渐起", stage: "理解成型", detail: "开始把知识转成判断，而不是只停留在看过。", actionHint: "用一个任务验证今天学到的东西。"),
                DimensionRankProfile(label: "策略脑", stage: "战术思考", detail: "能用学习成果优化任务决策，选择更有依据。", actionHint: "复盘一个决策，写下为什么这样做。"),
                DimensionRankProfile(label: "智识参谋", stage: "思考王牌", detail: "本季度的思考质量很强，知识能反过来指挥行动。", actionHint: "沉淀成模板、清单或长期策略。")
            ]
        case .fitness:
            [
                DimensionRankProfile(label: "热身中", stage: "身体启动", detail: "身体系统刚启动，先追求不间断，而不是一次练爆。", actionHint: "完成一次轻量训练、拉伸或早睡。"),
                DimensionRankProfile(label: "稳定出汗", stage: "节律建立", detail: "运动和作息开始有节奏，身体反馈更明确。", actionHint: "固定一个本周可重复的训练时间。"),
                DimensionRankProfile(label: "耐力成型", stage: "基础体能", detail: "体能任务完成得更稳定，恢复和训练都在变可靠。", actionHint: "记录训练后状态，别只记录是否完成。"),
                DimensionRankProfile(label: "体魄强袭", stage: "强度突破", detail: "训练或恢复质量明显提升，身体开始成为行动底盘。", actionHint: "给训练加一个明确指标或阶段目标。"),
                DimensionRankProfile(label: "铁腕体魄", stage: "状态王牌", detail: "本季度身体状态非常能打，精力输出有支撑。", actionHint: "维持强度，同时留出恢复日。")
            ]
        case .work:
            [
                DimensionRankProfile(label: "摸清门路", stage: "交付起步", detail: "工作推进刚开局，先抓最小交付，别让任务停在脑内。", actionHint: "今天交付一个能被别人看到的结果。"),
                DimensionRankProfile(label: "稳定交付", stage: "职业节奏", detail: "能持续完成职业任务，产出开始有稳定感。", actionHint: "把下一个交付拆到可验收标准。"),
                DimensionRankProfile(label: "推进主力", stage: "项目推进", detail: "项目节奏和产出都更清楚，开始能带动局面。", actionHint: "明确阻塞点，并主动推进一次沟通。"),
                DimensionRankProfile(label: "项目王牌", stage: "复杂交付", detail: "能扛住复杂交付并稳定推进，不容易被多线程拖散。", actionHint: "为关键项目设置下一步和截止时间。"),
                DimensionRankProfile(label: "交付王牌", stage: "锋利输出", detail: "本季度工作输出非常锋利，交付质量和节奏都在线。", actionHint: "复盘可复制的交付方法。")
            ]
        case .life:
            [
                DimensionRankProfile(label: "稍显混乱", stage: "整理前夜", detail: "生活维护刚开始，先把一处整理好，别一次改造全部。", actionHint: "选择一个空间、账单或生活杂事收口。"),
                DimensionRankProfile(label: "日常上轨", stage: "基础秩序", detail: "清洁、财务、兴趣开始稳定出现，生活不再完全靠临时救火。", actionHint: "给一个重复生活事项设定固定节奏。"),
                DimensionRankProfile(label: "秩序掌控", stage: "系统维护", detail: "能主动维护生活系统，杂事不会持续堆成压力。", actionHint: "做一次补给、整理、记账或关系维护。"),
                DimensionRankProfile(label: "余裕生活", stage: "余白出现", detail: "生活任务不再只是救火，开始能给自己留出余裕。", actionHint: "安排一件能提升生活质感的小事。"),
                DimensionRankProfile(label: "理想日常", stage: "日常王牌", detail: "本季度的生活质感很在线，秩序和兴趣能一起存在。", actionHint: "记录这套日常系统，留给下季度复用。")
            ]
        }
    }
}

public enum ProgressEngine {
    public static func award(for task: TodoTask) -> TaskAward {
        award(for: task, currentDayCoins: 0)
    }

    public static func award(for task: TodoTask, currentDayCoins: Int) -> TaskAward {
        let isMajorGoalTask = task.source == .majorGoal
        let hasWork = dimensionGains(for: task).contains { $0.dimension == .work }

        let baseCoins: Int
        if isMajorGoalTask {
            baseCoins = switch task.difficulty {
            case .easy: 8
            case .medium: 14
            case .hard: 24
            case .epic: 36
            }
        } else if hasWork {
            baseCoins = switch task.difficulty {
            case .easy: 7
            case .medium: 11
            case .hard: 16
            case .epic: 18
            }
        } else {
            baseCoins = switch task.difficulty {
            case .easy: 4
            case .medium: 6
            case .hard: 8
            case .epic: 9
            }
        }

        let priorityBonus: Int = switch task.priority {
        case .normal: 0
        case .important: isMajorGoalTask ? 4 : 2
        case .urgent: isMajorGoalTask ? 8 : 4
        }

        var coins = baseCoins + priorityBonus
        if !isMajorGoalTask {
            coins = min(coins, hasWork ? 19 : 9)
            coins = min(coins, max(0, 99 - max(0, currentDayCoins)))
        }
        return TaskAward(xp: coins * 2, coins: coins, dimensionGains: dimensionGains(for: task))
    }

    public static func dimensionGains(for task: TodoTask) -> [DimensionGain] {
        let defaultExecutionPoints: Int = switch task.difficulty {
        case .easy: 1
        case .medium: 2
        case .hard, .epic: 3
        }

        let defaultPrimaryPoints: Int = switch task.difficulty {
        case .easy: 1
        case .medium: 2
        case .hard: 2
        case .epic: 3
        }

        var merged: [LifeDimension: Int] = [:]
        let gains = task.dimensionGains?.filter { $0.points > 0 } ?? []
        if gains.isEmpty {
            merged[.execution] = defaultExecutionPoints
            if task.dimension != .execution {
                merged[task.dimension] = defaultPrimaryPoints
            }
        } else {
            for gain in gains {
                merged[gain.dimension] = max(merged[gain.dimension, default: 0], min(gain.points, 3))
            }
            merged[.execution] = max(merged[.execution, default: 0], min(defaultExecutionPoints, 3))
        }

        var result = LifeDimension.allCases.compactMap { dimension -> DimensionGain? in
            guard let points = merged[dimension], points > 0 else { return nil }
            return DimensionGain(dimension: dimension, points: points)
        }

        while result.reduce(0, { $0 + $1.points }) > 5 {
            if let index = result
                .enumerated()
                .filter({ $0.element.dimension != .execution && $0.element.points > 1 })
                .max(by: { $0.element.points < $1.element.points })?
                .offset {
                result[index].points -= 1
            } else if let index = result.firstIndex(where: { $0.points > 1 }) {
                result[index].points -= 1
            } else {
                break
            }
        }

        return result.filter { $0.points > 0 }
    }

    @discardableResult
    public static func importMilestonesFromGoal(
        goalID: UUID,
        milestoneIDs: Set<UUID>,
        scheduledDay: Date,
        snapshot: inout AppSnapshot,
        calendar: Calendar = .current,
        dimensionForMilestone: (MajorGoal, GoalMilestone) -> LifeDimension = { _, _ in .execution }
    ) -> Int {
        guard !milestoneIDs.isEmpty,
              let goal = snapshot.majorGoals.first(where: { $0.id == goalID }) else { return 0 }

        var importedCount = 0
        for milestone in goal.milestones ?? [] where milestoneIDs.contains(milestone.id) {
            let target = max(1, milestone.targetCount ?? 1)
            let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
            guard current < target else { continue }

            let alreadyExists = snapshot.tasks.contains {
                calendar.isDate($0.scheduledDay, inSameDayAs: scheduledDay)
                    && $0.relatedMajorGoalID == goal.id
                    && $0.relatedMilestoneID == milestone.id
            }
            guard !alreadyExists else { continue }

            snapshot.tasks.append(
                TodoTask(
                    title: milestone.title,
                    notes: "关联大事件：\(goal.title)",
                    dimension: dimensionForMilestone(goal, milestone),
                    priority: .important,
                    difficulty: .medium,
                    estimatedMinutes: 30,
                    scheduledDay: scheduledDay,
                    source: .majorGoal,
                    relatedMajorGoalID: goal.id,
                    relatedMilestoneID: milestone.id
                )
            )
            importedCount += 1
        }

        return importedCount
    }

    @discardableResult
    public static func complete(
        taskID: UUID,
        snapshot: inout AppSnapshot,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> TaskAward? {
        guard let taskIndex = snapshot.tasks.firstIndex(where: { $0.id == taskID }) else { return nil }
        guard snapshot.tasks[taskIndex].status == .pending else { return nil }

        let key = DayKey.make(from: now, calendar: calendar)
        let currentDayCoins = snapshot.dailyRecords.first(where: { $0.dateKey == key })?.coinsEarned ?? 0
        let award = award(for: snapshot.tasks[taskIndex], currentDayCoins: currentDayCoins)
        snapshot.tasks[taskIndex].status = .completed
        snapshot.tasks[taskIndex].completedAt = now
        snapshot.tasks[taskIndex].awardedXP = award.xp
        snapshot.tasks[taskIndex].awardedCoins = award.coins

        snapshot.profile.totalXP += award.xp
        snapshot.profile.coins += award.coins
        for gain in award.dimensionGains {
            snapshot.profile.dimensionXP[gain.dimension, default: 0] += gain.points
        }

        let completedTask = snapshot.tasks[taskIndex]
        snapshot.pointHistory = snapshot.pointHistory ?? []
        snapshot.pointHistory?.insert(
            PointHistoryEvent(
                taskID: taskID,
                taskTitle: completedTask.title,
                coins: award.coins,
                xp: award.xp,
                dimensionGains: award.dimensionGains,
                occurredAt: now
            ),
            at: 0
        )
        applyMilestoneProgress(for: completedTask, snapshot: &snapshot, now: now)

        if let recordIndex = snapshot.dailyRecords.firstIndex(where: { $0.dateKey == key }) {
            snapshot.dailyRecords[recordIndex].completedTaskIDs.insert(taskID)
            snapshot.dailyRecords[recordIndex].coinsEarned += award.coins
        } else {
            snapshot.dailyRecords.append(
                DailyRecord(dateKey: key, completedTaskIDs: [taskID], coinsEarned: award.coins)
            )
        }
        snapshot.profile.currentStreak = streak(in: snapshot.dailyRecords, through: now, calendar: calendar)
        return award
    }

    @discardableResult
    public static func undoCompletion(
        taskID: UUID,
        snapshot: inout AppSnapshot,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        guard let taskIndex = snapshot.tasks.firstIndex(where: { $0.id == taskID }) else { return false }
        guard snapshot.tasks[taskIndex].status == .completed else { return false }

        let xp = snapshot.tasks[taskIndex].awardedXP
        let coins = snapshot.tasks[taskIndex].awardedCoins
        let completedAt = snapshot.tasks[taskIndex].completedAt ?? now
        let task = snapshot.tasks[taskIndex]
        let eventGains = snapshot.pointHistory?
            .filter { $0.taskID == taskID }
            .flatMap(\.dimensionGains)
        let gains = (eventGains?.isEmpty == false) ? (eventGains ?? []) : dimensionGains(for: task)

        snapshot.profile.totalXP = max(0, snapshot.profile.totalXP - xp)
        snapshot.profile.coins = max(0, snapshot.profile.coins - coins)
        for gain in gains {
            snapshot.profile.dimensionXP[gain.dimension] = max(0, snapshot.profile.dimensionXP[gain.dimension, default: 0] - gain.points)
        }
        snapshot.pointHistory?.removeAll { $0.taskID == taskID }
        undoMilestoneProgress(for: task, snapshot: &snapshot)

        let key = DayKey.make(from: completedAt, calendar: calendar)
        if let recordIndex = snapshot.dailyRecords.firstIndex(where: { $0.dateKey == key }) {
            snapshot.dailyRecords[recordIndex].completedTaskIDs.remove(taskID)
            snapshot.dailyRecords[recordIndex].coinsEarned = max(0, snapshot.dailyRecords[recordIndex].coinsEarned - coins)
            if snapshot.dailyRecords[recordIndex].completedTaskIDs.isEmpty {
                snapshot.dailyRecords.remove(at: recordIndex)
            }
        }

        snapshot.tasks[taskIndex].status = .pending
        snapshot.tasks[taskIndex].completedAt = nil
        snapshot.tasks[taskIndex].awardedXP = 0
        snapshot.tasks[taskIndex].awardedCoins = 0
        snapshot.profile.currentStreak = streak(in: snapshot.dailyRecords, through: now, calendar: calendar)
        return true
    }

    @discardableResult
    public static func redeem(
        rewardID: UUID,
        snapshot: inout AppSnapshot,
        now: Date = .now
    ) -> Redemption? {
        guard let reward = snapshot.rewards.first(where: { $0.id == rewardID && $0.isEnabled }) else { return nil }
        guard availability(for: reward, in: snapshot, now: now).canRedeem else { return nil }
        snapshot.profile.coins -= reward.cost
        if let rewardIndex = snapshot.rewards.firstIndex(where: { $0.id == rewardID }),
           let stock = snapshot.rewards[rewardIndex].stock {
            snapshot.rewards[rewardIndex].stock = max(0, stock - 1)
        }
        let redemption = Redemption(
            rewardID: reward.id,
            rewardTitle: reward.title,
            cost: reward.cost,
            redeemedAt: now
        )
        snapshot.redemptions.insert(redemption, at: 0)
        return redemption
    }

    public static func availability(
        for reward: Reward,
        in snapshot: AppSnapshot,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> RewardAvailability {
        guard reward.isEnabled else {
            return RewardAvailability(canRedeem: false, reason: "奖励已停用")
        }

        if let stock = reward.stock, stock <= 0 {
            return RewardAvailability(canRedeem: false, reason: "库存不足")
        }

        if snapshot.profile.coins < reward.cost {
            return RewardAvailability(
                canRedeem: false,
                shortage: reward.cost - snapshot.profile.coins,
                reason: "还差 \(reward.cost - snapshot.profile.coins) 分"
            )
        }

        let matchingRedemptions = snapshot.redemptions.filter { $0.rewardID == reward.id }
        if reward.isWeeklyLimited == true,
           matchingRedemptions.contains(where: { calendar.isDate($0.redeemedAt, equalTo: now, toGranularity: .weekOfYear) }) {
            return RewardAvailability(canRedeem: false, reason: "本周已兑换")
        }

        if let cooldownDays = reward.cooldownDays,
           cooldownDays > 0,
           let latest = matchingRedemptions.map(\.redeemedAt).max(),
           let nextAvailable = calendar.date(byAdding: .day, value: cooldownDays, to: latest),
           nextAvailable > now {
            let days = max(1, calendar.dateComponents([.day], from: now, to: nextAvailable).day ?? 1)
            return RewardAvailability(canRedeem: false, reason: "冷却中，还需 \(days) 天")
        }

        return RewardAvailability(canRedeem: true)
    }

    public static func streak(
        in records: [DailyRecord],
        through now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let populatedDays = Set(records.filter { !$0.completedTaskIDs.isEmpty || $0.usedStreakShield == true }.map(\.dateKey))
        var cursor = calendar.startOfDay(for: now)
        if !populatedDays.contains(DayKey.make(from: cursor, calendar: calendar)),
           let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) {
            cursor = yesterday
        }

        var result = 0
        while populatedDays.contains(DayKey.make(from: cursor, calendar: calendar)) {
            result += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return result
    }

    public static func completeMilestone(
        goalID: UUID,
        milestoneID: UUID,
        snapshot: inout AppSnapshot,
        title: String? = nil,
        now: Date = .now
    ) -> Bool {
        guard let goalIndex = snapshot.majorGoals.firstIndex(where: { $0.id == goalID }),
              let milestoneIndex = snapshot.majorGoals[goalIndex].milestones?.firstIndex(where: { $0.id == milestoneID }) else { return false }

        var milestone = snapshot.majorGoals[goalIndex].milestones![milestoneIndex]
        let target = max(1, milestone.targetCount ?? 1)
        let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
        guard current < target else { return false }

        var events = milestone.progressEvents ?? []
        if !events.contains(where: { $0.taskID == nil }) {
            events.append(
                MilestoneProgressEvent(
                    title: title ?? milestone.title,
                    occurredAt: now
                )
            )
        }
        milestone.progressEvents = events
        milestone.currentCount = target
        milestone.isCompleted = true
        milestone.completedAt = milestone.completedAt ?? now
        snapshot.majorGoals[goalIndex].milestones![milestoneIndex] = milestone
        refreshMajorGoalProgress(at: goalIndex, snapshot: &snapshot, now: now)
        return true
    }

    @discardableResult
    public static func cancelMilestoneCompletion(
        goalID: UUID,
        milestoneID: UUID,
        snapshot: inout AppSnapshot,
        unlinkRelatedTasks: Bool = false
    ) -> [UUID] {
        guard let goalIndex = snapshot.majorGoals.firstIndex(where: { $0.id == goalID }),
              let milestoneIndex = snapshot.majorGoals[goalIndex].milestones?.firstIndex(where: { $0.id == milestoneID }) else { return [] }

        var milestone = snapshot.majorGoals[goalIndex].milestones![milestoneIndex]
        let events = milestone.progressEvents ?? []
        let linkedTaskIDs = Set(events.compactMap(\.taskID))

        if unlinkRelatedTasks {
            for index in snapshot.tasks.indices {
                if linkedTaskIDs.contains(snapshot.tasks[index].id)
                    || (snapshot.tasks[index].relatedMajorGoalID == goalID && snapshot.tasks[index].relatedMilestoneID == milestoneID) {
                    snapshot.tasks[index].relatedMilestoneID = nil
                }
            }
        }

        milestone.progressEvents = []
        milestone.currentCount = 0
        milestone.isCompleted = false
        milestone.completedAt = nil
        snapshot.majorGoals[goalIndex].milestones![milestoneIndex] = milestone
        snapshot.majorGoals[goalIndex].isArchived = false
        snapshot.majorGoals[goalIndex].completedAt = nil
        refreshMajorGoalProgress(at: goalIndex, snapshot: &snapshot)
        return Array(linkedTaskIDs)
    }

    public static func syncMilestoneProgressForUpdatedTask(
        previous: TodoTask,
        updated: TodoTask,
        snapshot: inout AppSnapshot,
        now: Date = .now
    ) {
        let oldRelation = (previous.relatedMajorGoalID, previous.relatedMilestoneID)
        let newRelation = (updated.relatedMajorGoalID, updated.relatedMilestoneID)
        guard oldRelation != newRelation else { return }

        removeMilestoneProgress(for: previous, snapshot: &snapshot)
        if updated.status == .completed {
            applyMilestoneProgress(for: updated, snapshot: &snapshot, now: updated.completedAt ?? now)
        }
    }

    @discardableResult
    public static func deleteMilestone(
        goalID: UUID,
        milestoneID: UUID,
        snapshot: inout AppSnapshot
    ) -> [UUID] {
        guard let goalIndex = snapshot.majorGoals.firstIndex(where: { $0.id == goalID }),
              let milestoneIndex = snapshot.majorGoals[goalIndex].milestones?.firstIndex(where: { $0.id == milestoneID }) else { return [] }

        let milestone = snapshot.majorGoals[goalIndex].milestones![milestoneIndex]
        var unlinkedTaskIDs = Set(milestone.progressEvents?.compactMap(\.taskID) ?? [])

        for index in snapshot.tasks.indices {
            if snapshot.tasks[index].relatedMajorGoalID == goalID,
               snapshot.tasks[index].relatedMilestoneID == milestoneID {
                snapshot.tasks[index].relatedMilestoneID = nil
                unlinkedTaskIDs.insert(snapshot.tasks[index].id)
            }
        }

        snapshot.majorGoals[goalIndex].milestones?.remove(at: milestoneIndex)
        refreshMajorGoalProgress(at: goalIndex, snapshot: &snapshot)
        return Array(unlinkedTaskIDs)
    }

    public static func refreshMajorGoalProgress(
        at goalIndex: Int,
        snapshot: inout AppSnapshot,
        now: Date = .now
    ) {
        guard snapshot.majorGoals.indices.contains(goalIndex) else { return }
        guard let milestones = snapshot.majorGoals[goalIndex].milestones,
              !milestones.isEmpty else {
            snapshot.majorGoals[goalIndex].progress = 0
            snapshot.majorGoals[goalIndex].isArchived = false
            snapshot.majorGoals[goalIndex].completedAt = nil
            return
        }

        let progressSum = milestones.reduce(0.0) { partial, milestone in
            let target = max(1, milestone.targetCount ?? 1)
            let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
            return partial + (Double(current) / Double(target))
        }
        let progress = min(1, progressSum / Double(milestones.count))
        snapshot.majorGoals[goalIndex].progress = progress
        if progress >= 1 {
            snapshot.majorGoals[goalIndex].isArchived = true
            snapshot.majorGoals[goalIndex].completedAt = snapshot.majorGoals[goalIndex].completedAt ?? now
        } else {
            snapshot.majorGoals[goalIndex].isArchived = false
            snapshot.majorGoals[goalIndex].completedAt = nil
        }
    }

    private static func applyMilestoneProgress(
        for task: TodoTask,
        snapshot: inout AppSnapshot,
        now: Date
    ) {
        guard let goalID = task.relatedMajorGoalID,
              let milestoneID = task.relatedMilestoneID,
              let goalIndex = snapshot.majorGoals.firstIndex(where: { $0.id == goalID }),
              let milestoneIndex = snapshot.majorGoals[goalIndex].milestones?.firstIndex(where: { $0.id == milestoneID }) else { return }

        var milestone = snapshot.majorGoals[goalIndex].milestones![milestoneIndex]
        var events = milestone.progressEvents ?? []
        guard !events.contains(where: { $0.taskID == task.id }) else { return }
        events.append(
            MilestoneProgressEvent(
                taskID: task.id,
                title: task.title,
                occurredAt: now
            )
        )
        milestone.progressEvents = events
        let target = max(1, milestone.targetCount ?? 1)
        milestone.currentCount = min(target, events.count)
        milestone.isCompleted = (milestone.currentCount ?? 0) >= target
        if milestone.isCompleted {
            milestone.completedAt = milestone.completedAt ?? now
        }
        snapshot.majorGoals[goalIndex].milestones![milestoneIndex] = milestone
        refreshMajorGoalProgress(at: goalIndex, snapshot: &snapshot, now: now)
    }

    private static func undoMilestoneProgress(
        for task: TodoTask,
        snapshot: inout AppSnapshot
    ) {
        removeMilestoneProgress(for: task, snapshot: &snapshot)
    }

    private static func removeMilestoneProgress(
        for task: TodoTask,
        snapshot: inout AppSnapshot
    ) {
        guard let goalID = task.relatedMajorGoalID,
              let milestoneID = task.relatedMilestoneID,
              let goalIndex = snapshot.majorGoals.firstIndex(where: { $0.id == goalID }),
              let milestoneIndex = snapshot.majorGoals[goalIndex].milestones?.firstIndex(where: { $0.id == milestoneID }) else { return }

        var milestone = snapshot.majorGoals[goalIndex].milestones![milestoneIndex]
        var events = milestone.progressEvents ?? []
        events.removeAll { $0.taskID == task.id }
        milestone.progressEvents = events
        let target = max(1, milestone.targetCount ?? 1)
        milestone.currentCount = min(target, events.count)
        milestone.isCompleted = (milestone.currentCount ?? 0) >= target
        milestone.completedAt = milestone.isCompleted ? milestone.completedAt : nil
        snapshot.majorGoals[goalIndex].milestones![milestoneIndex] = milestone
        snapshot.majorGoals[goalIndex].isArchived = false
        snapshot.majorGoals[goalIndex].completedAt = nil
        refreshMajorGoalProgress(at: goalIndex, snapshot: &snapshot)
    }
}

public enum DayKey {
    public static func make(from date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }
}
