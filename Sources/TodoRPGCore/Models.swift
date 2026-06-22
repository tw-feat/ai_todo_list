import Foundation

public enum LifeDimension: String, CaseIterable, Codable, Hashable, Sendable {
    case execution
    case knowledge
    case fitness
    case work
    case life

    public var displayName: String {
        switch self {
        case .execution: "执行力"
        case .knowledge: "学识"
        case .fitness: "体魄"
        case .work: "工作"
        case .life: "生活"
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        switch value {
        case "execution": self = .execution
        case "knowledge": self = .knowledge
        case "fitness": self = .fitness
        case "work": self = .work
        case "life": self = .life
        case "connection": self = .life
        case "flow": self = .execution
        default: self = .execution
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

public struct DimensionGain: Identifiable, Codable, Equatable, Sendable {
    public var id: LifeDimension { dimension }
    public var dimension: LifeDimension
    public var points: Int

    public init(dimension: LifeDimension, points: Int) {
        self.dimension = dimension
        self.points = max(0, min(points, 3))
    }
}

public enum TaskPriority: String, CaseIterable, Codable, Sendable {
    case normal
    case important
    case urgent

    public var displayName: String {
        switch self {
        case .normal: "普通"
        case .important: "重要"
        case .urgent: "紧急"
        }
    }
}

public enum TaskDifficulty: Int, CaseIterable, Codable, Comparable, Sendable {
    case easy = 1
    case medium = 2
    case hard = 3
    case epic = 4

    public static func < (lhs: TaskDifficulty, rhs: TaskDifficulty) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var displayName: String {
        switch self {
        case .easy: "简单"
        case .medium: "中等"
        case .hard: "困难"
        case .epic: "挑战"
        }
    }
}

public enum TodoStatus: String, Codable, Sendable {
    case pending
    case completed
}

public enum TaskSource: String, Codable, Sendable {
    case manual
    case ai
    case habit
    case majorGoal
}

public enum TaskSortMode: String, CaseIterable, Codable, Sendable {
    case smart
    case priority
    case easyWins
    case deepWork
    case fitnessFirst
    case scheduledTime

    public var displayName: String {
        switch self {
        case .smart: "智能排程"
        case .priority: "优先级优先"
        case .easyWins: "先做小任务"
        case .deepWork: "深度工作优先"
        case .fitnessFirst: "健身优先"
        case .scheduledTime: "按时间"
        }
    }
}

public struct TodoTask: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var dimension: LifeDimension
    public var dimensionGains: [DimensionGain]?
    public var priority: TaskPriority
    public var difficulty: TaskDifficulty
    public var estimatedMinutes: Int
    public var scheduledDay: Date
    public var plannedStart: Date?
    public var plannedEnd: Date?
    public var deadline: Date?
    public var status: TodoStatus
    public var source: TaskSource
    public var createdAt: Date
    public var completedAt: Date?
    public var awardedXP: Int
    public var awardedCoins: Int
    public var relatedMajorGoalID: UUID?
    public var relatedMilestoneID: UUID?

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        dimension: LifeDimension = .execution,
        dimensionGains: [DimensionGain]? = nil,
        priority: TaskPriority = .normal,
        difficulty: TaskDifficulty = .medium,
        estimatedMinutes: Int = 25,
        scheduledDay: Date = .now,
        plannedStart: Date? = nil,
        plannedEnd: Date? = nil,
        deadline: Date? = nil,
        status: TodoStatus = .pending,
        source: TaskSource = .manual,
        createdAt: Date = .now,
        completedAt: Date? = nil,
        awardedXP: Int = 0,
        awardedCoins: Int = 0,
        relatedMajorGoalID: UUID? = nil,
        relatedMilestoneID: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dimension = dimension
        self.dimensionGains = dimensionGains
        self.priority = priority
        self.difficulty = difficulty
        self.estimatedMinutes = estimatedMinutes
        self.scheduledDay = scheduledDay
        self.plannedStart = plannedStart
        self.plannedEnd = plannedEnd
        self.deadline = deadline
        self.status = status
        self.source = source
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.awardedXP = awardedXP
        self.awardedCoins = awardedCoins
        self.relatedMajorGoalID = relatedMajorGoalID
        self.relatedMilestoneID = relatedMilestoneID
    }
}

public struct PlanDraft: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var sourceText: String
    public var summary: String
    public var tasks: [TodoTask]
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        sourceText: String,
        summary: String,
        tasks: [TodoTask],
        createdAt: Date = .now
    ) {
        self.id = id
        self.sourceText = sourceText
        self.summary = summary
        self.tasks = tasks
        self.createdAt = createdAt
    }
}

public struct MajorGoal: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var progress: Double
    public var deadline: Date?
    public var nextAction: String
    public var milestones: [GoalMilestone]?
    public var isArchived: Bool?
    public var completedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        progress: Double = 0,
        deadline: Date? = nil,
        nextAction: String = "",
        milestones: [GoalMilestone]? = nil,
        isArchived: Bool? = false,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.progress = progress
        self.deadline = deadline
        self.nextAction = nextAction
        self.milestones = milestones
        self.isArchived = isArchived
        self.completedAt = completedAt
    }
}

public struct GoalMilestone: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool
    public var targetCount: Int?
    public var currentCount: Int?
    public var completedAt: Date?
    public var progressEvents: [MilestoneProgressEvent]?

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        targetCount: Int? = nil,
        currentCount: Int? = nil,
        completedAt: Date? = nil,
        progressEvents: [MilestoneProgressEvent]? = nil
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.targetCount = targetCount
        self.currentCount = currentCount
        self.completedAt = completedAt
        self.progressEvents = progressEvents
    }
}

public struct MilestoneProgressEvent: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var taskID: UUID?
    public var title: String
    public var occurredAt: Date

    public init(
        id: UUID = UUID(),
        taskID: UUID? = nil,
        title: String,
        occurredAt: Date = .now
    ) {
        self.id = id
        self.taskID = taskID
        self.title = title
        self.occurredAt = occurredAt
    }
}

public struct CharacterProfile: Codable, Equatable, Sendable {
    public var totalXP: Int
    public var coins: Int
    public var dimensionXP: [LifeDimension: Int]
    public var currentStreak: Int
    public var streakShields: Int?

    public init(
        totalXP: Int = 0,
        coins: Int = 0,
        dimensionXP: [LifeDimension: Int] = [:],
        currentStreak: Int = 0,
        streakShields: Int? = 1
    ) {
        self.totalXP = totalXP
        self.coins = coins
        self.dimensionXP = dimensionXP
        self.currentStreak = currentStreak
        self.streakShields = streakShields
    }
}

public enum RewardRarity: String, CaseIterable, Codable, Sendable {
    case common
    case rare
    case epic
    case legendary

    public var displayName: String {
        switch self {
        case .common: "普通"
        case .rare: "稀有"
        case .epic: "史诗"
        case .legendary: "传说"
        }
    }
}

public struct Reward: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var cost: Int
    public var symbolName: String
    public var isEnabled: Bool
    public var rarity: RewardRarity?
    public var cooldownDays: Int?
    public var isWeeklyLimited: Bool?
    public var stock: Int?

    public init(
        id: UUID = UUID(),
        title: String,
        cost: Int,
        symbolName: String = "gift.fill",
        isEnabled: Bool = true,
        rarity: RewardRarity? = .common,
        cooldownDays: Int? = nil,
        isWeeklyLimited: Bool? = false,
        stock: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.cost = cost
        self.symbolName = symbolName
        self.isEnabled = isEnabled
        self.rarity = rarity
        self.cooldownDays = cooldownDays
        self.isWeeklyLimited = isWeeklyLimited
        self.stock = stock
    }
}

public struct Redemption: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var rewardID: UUID
    public var rewardTitle: String
    public var cost: Int
    public var redeemedAt: Date

    public init(
        id: UUID = UUID(),
        rewardID: UUID,
        rewardTitle: String,
        cost: Int,
        redeemedAt: Date = .now
    ) {
        self.id = id
        self.rewardID = rewardID
        self.rewardTitle = rewardTitle
        self.cost = cost
        self.redeemedAt = redeemedAt
    }
}

public struct DailyRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: String { dateKey }
    public var dateKey: String
    public var completedTaskIDs: Set<UUID>
    public var coinsEarned: Int
    public var usedStreakShield: Bool?

    public init(
        dateKey: String,
        completedTaskIDs: Set<UUID> = [],
        coinsEarned: Int = 0,
        usedStreakShield: Bool? = false
    ) {
        self.dateKey = dateKey
        self.completedTaskIDs = completedTaskIDs
        self.coinsEarned = coinsEarned
        self.usedStreakShield = usedStreakShield
    }
}

public struct PointHistoryEvent: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var taskID: UUID?
    public var taskTitle: String
    public var coins: Int
    public var xp: Int
    public var dimensionGains: [DimensionGain]
    public var occurredAt: Date

    public init(
        id: UUID = UUID(),
        taskID: UUID? = nil,
        taskTitle: String,
        coins: Int,
        xp: Int,
        dimensionGains: [DimensionGain],
        occurredAt: Date = .now
    ) {
        self.id = id
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.coins = coins
        self.xp = xp
        self.dimensionGains = dimensionGains
        self.occurredAt = occurredAt
    }
}

public struct QuarterRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: String { quarterKey }
    public var quarterKey: String
    public var rating: String
    public var dimensionXP: [LifeDimension: Int]
    public var completedTaskCount: Int
    public var coinsEarned: Int
    public var startedAt: Date
    public var endedAt: Date?

    public init(
        quarterKey: String,
        rating: String = "C",
        dimensionXP: [LifeDimension: Int] = [:],
        completedTaskCount: Int = 0,
        coinsEarned: Int = 0,
        startedAt: Date = .now,
        endedAt: Date? = nil
    ) {
        self.quarterKey = quarterKey
        self.rating = rating
        self.dimensionXP = dimensionXP
        self.completedTaskCount = completedTaskCount
        self.coinsEarned = coinsEarned
        self.startedAt = startedAt
        self.endedAt = endedAt
    }
}

public struct LifeRoutine: Codable, Equatable, Sendable {
    public var wakeMinutes: Int
    public var workStartMinutes: Int
    public var lunchStartMinutes: Int
    public var lunchEndMinutes: Int
    public var workEndMinutes: Int
    public var sleepMinutes: Int
    public var workdayWeekdays: Set<Int>
    public var notes: String

    public init(
        wakeMinutes: Int = 7 * 60 + 30,
        workStartMinutes: Int = 9 * 60,
        lunchStartMinutes: Int = 12 * 60,
        lunchEndMinutes: Int = 13 * 60,
        workEndMinutes: Int = 18 * 60,
        sleepMinutes: Int = 23 * 60 + 30,
        workdayWeekdays: Set<Int> = [2, 3, 4, 5, 6],
        notes: String = ""
    ) {
        self.wakeMinutes = wakeMinutes
        self.workStartMinutes = workStartMinutes
        self.lunchStartMinutes = lunchStartMinutes
        self.lunchEndMinutes = lunchEndMinutes
        self.workEndMinutes = workEndMinutes
        self.sleepMinutes = sleepMinutes
        self.workdayWeekdays = workdayWeekdays
        self.notes = notes
    }
}

public struct UsageHabit: Codable, Equatable, Sendable {
    public var preferredPlanningMinutes: Int?
    public var completionMinutesByDimension: [LifeDimension: Int]
    public var planningSampleCount: Int
    public var completionSampleCount: Int
    public var lastRecordedAt: Date?

    public init(
        preferredPlanningMinutes: Int? = nil,
        completionMinutesByDimension: [LifeDimension: Int] = [:],
        planningSampleCount: Int = 0,
        completionSampleCount: Int = 0,
        lastRecordedAt: Date? = nil
    ) {
        self.preferredPlanningMinutes = preferredPlanningMinutes
        self.completionMinutesByDimension = completionMinutesByDimension
        self.planningSampleCount = planningSampleCount
        self.completionSampleCount = completionSampleCount
        self.lastRecordedAt = lastRecordedAt
    }
}

public struct UserContextProfile: Codable, Equatable, Sendable {
    public var explicitPrompt: String
    public var learnedPrompt: String
    public var updatedAt: Date?

    public init(
        explicitPrompt: String = "",
        learnedPrompt: String = "",
        updatedAt: Date? = nil
    ) {
        self.explicitPrompt = explicitPrompt
        self.learnedPrompt = learnedPrompt
        self.updatedAt = updatedAt
    }
}

public struct AppSnapshot: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var tasks: [TodoTask]
    public var planDrafts: [PlanDraft]
    public var majorGoals: [MajorGoal]
    public var profile: CharacterProfile
    public var rewards: [Reward]
    public var redemptions: [Redemption]
    public var dailyRecords: [DailyRecord]
    public var lifeRoutine: LifeRoutine?
    public var usageHabit: UsageHabit?
    public var userContextProfile: UserContextProfile?
    public var pointHistory: [PointHistoryEvent]?
    public var quarterRecords: [QuarterRecord]?
    public var activeQuarterKey: String?

    public init(
        schemaVersion: Int = 1,
        tasks: [TodoTask] = [],
        planDrafts: [PlanDraft] = [],
        majorGoals: [MajorGoal] = [],
        profile: CharacterProfile = CharacterProfile(),
        rewards: [Reward] = [],
        redemptions: [Redemption] = [],
        dailyRecords: [DailyRecord] = [],
        lifeRoutine: LifeRoutine? = LifeRoutine(),
        usageHabit: UsageHabit? = UsageHabit(),
        userContextProfile: UserContextProfile? = UserContextProfile(),
        pointHistory: [PointHistoryEvent]? = [],
        quarterRecords: [QuarterRecord]? = [],
        activeQuarterKey: String? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.tasks = tasks
        self.planDrafts = planDrafts
        self.majorGoals = majorGoals
        self.profile = profile
        self.rewards = rewards
        self.redemptions = redemptions
        self.dailyRecords = dailyRecords
        self.lifeRoutine = lifeRoutine
        self.usageHabit = usageHabit
        self.userContextProfile = userContextProfile
        self.pointHistory = pointHistory
        self.quarterRecords = quarterRecords
        self.activeQuarterKey = activeQuarterKey
    }

    public static func seeded(now: Date = .now) -> AppSnapshot {
        AppSnapshot(
            majorGoals: [
                MajorGoal(
                    title: "完成 App 第一版",
                    progress: 0.18,
                    nextAction: "完成日常清单的核心交互",
                    milestones: [
                        GoalMilestone(title: "跑通 Todo 闭环", isCompleted: true),
                        GoalMilestone(title: "完成 AI 设置与任务编辑"),
                        GoalMilestone(title: "真机输入验收")
                    ]
                ),
                MajorGoal(
                    title: "建立稳定运动习惯",
                    progress: 0.35,
                    nextAction: "完成一次 30 分钟训练",
                    milestones: [
                        GoalMilestone(title: "每周至少 3 次训练", targetCount: 12, currentCount: 4),
                        GoalMilestone(title: "记录训练后状态"),
                        GoalMilestone(title: "连续 4 周复盘")
                    ]
                )
            ],
            rewards: [
                Reward(title: "喜欢的饮料", cost: 60, symbolName: "cup.and.saucer.fill", rarity: .common),
                Reward(title: "看一部电影", cost: 150, symbolName: "film.fill", rarity: .rare, cooldownDays: 2),
                Reward(title: "期待的小物件", cost: 500, symbolName: "shippingbox.fill", rarity: .epic, isWeeklyLimited: true),
                Reward(title: "短途旅行", cost: 1_000, symbolName: "airplane", rarity: .legendary, isWeeklyLimited: true)
            ]
        )
    }
}
