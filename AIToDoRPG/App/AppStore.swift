import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var snapshot: AppSnapshot
    @Published private(set) var aiProfiles: [AIProviderProfile]
    @Published private(set) var aiCredentialStatuses: [UUID: AICredentialStatus]
    @Published var activeDraft: PlanDraft?
    @Published var isGenerating = false
    @Published var isTestingAIConnection = false
    @Published var isLoading = true
    @Published var errorMessage: String?
    @Published var toastMessage: String?
    @Published var isCinematicOverlayPresented = false

    private let persistence: any SnapshotPersisting
    private let localPlanGenerator: any PlanGenerating
    private let aiConfigurationStore: AIConfigurationStore

    init(
        persistence: (any SnapshotPersisting)? = nil,
        planGenerator: any PlanGenerating = HeuristicPlanGenerator(),
        aiConfigurationStore: AIConfigurationStore = AIConfigurationStore()
    ) {
        snapshot = .seeded()
        let profiles = aiConfigurationStore.loadProfiles()
        aiProfiles = profiles
        aiCredentialStatuses = aiConfigurationStore.credentialStatuses(for: profiles)
        self.persistence = persistence ?? JSONSnapshotStore(fileURL: Self.defaultSnapshotURL)
        self.localPlanGenerator = planGenerator
        self.aiConfigurationStore = aiConfigurationStore
        Task { await load() }
    }

    var todayTasks: [TodoTask] {
        tasks(on: .now)
    }

    var completedTodayCount: Int {
        todayTasks.filter { $0.status == .completed }.count
    }

    var lifeRoutine: LifeRoutine {
        snapshot.lifeRoutine ?? LifeRoutine()
    }

    var usageHabit: UsageHabit {
        snapshot.usageHabit ?? UsageHabit()
    }

    var userContextProfile: UserContextProfile {
        snapshot.userContextProfile ?? UserContextProfile()
    }

    var userContextPrompt: String {
        [userContextProfile.explicitPrompt, userContextProfile.learnedPrompt]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    var dailyReview: DailyReview {
        dailyReview(for: .now)
    }

    func tasks(on day: Date) -> [TodoTask] {
        ScheduleEngine.sorted(
            snapshot.tasks.filter { Calendar.current.isDate($0.scheduledDay, inSameDayAs: day) },
            mode: .smart
        )
    }

    func dailyReview(for day: Date) -> DailyReview {
        ScheduleEngine.dailyReview(
            tasks: snapshot.tasks,
            records: snapshot.dailyRecords,
            day: day
        )
    }

    func pointEvents(on day: Date) -> [PointHistoryEvent] {
        pointHistory.filter { Calendar.current.isDate($0.occurredAt, inSameDayAs: day) }
    }

    var pointHistory: [PointHistoryEvent] {
        snapshot.pointHistory ?? []
    }

    var activeMajorGoals: [MajorGoal] {
        snapshot.majorGoals.filter { $0.isArchived != true }
    }

    var completedMajorGoals: [MajorGoal] {
        snapshot.majorGoals.filter { $0.isArchived == true }
    }

    var currentQuarterKey: String {
        QuarterClock.key(for: .now)
    }

    var quarterDaysRemaining: Int {
        QuarterClock.daysRemaining(in: .now)
    }

    var overallRating: String {
        QuarterClock.rating(
            for: snapshot.profile.dimensionXP,
            coinsEarned: currentQuarterEarnedCoins
        )
    }

    var overallRatingProgress: (dimension: Double, coins: Double, combined: Double) {
        QuarterClock.ratingProgress(
            for: snapshot.profile.dimensionXP,
            coinsEarned: currentQuarterEarnedCoins
        )
    }

    var currentQuarterEarnedCoins: Int {
        earnedCoins(in: currentQuarterKey)
    }

    var comboCount: Int {
        completedTodayCount
    }

    var characterTitle: String {
        switch level {
        case 1..<3: "新手执行者"
        case 3..<6: "节奏掌控者"
        case 6..<10: "日常战术家"
        case 10..<16: "生活改造师"
        default: "传奇清单使"
        }
    }

    var todayStateName: String {
        "整体评级 \(overallRating)"
    }

    var characterLine: String {
        if completedTodayCount == 0 {
            return "先完成一个 15 分钟以内的小行动，今天就算开局。"
        }
        if completedTodayCount >= 5 {
            return "今天火力很足，别忘了收尾和休息。"
        }
        if let dimension = dailyReview.strongestDimension {
            return "今天的 \(dimension.displayName) 正在升级，继续稳住。"
        }
        return "清单不用完美，能推进就赢。"
    }

    var level: Int { LevelingEngine.level(for: snapshot.profile.totalXP) }

    var levelProgress: (current: Int, needed: Int) {
        LevelingEngine.progress(for: snapshot.profile.totalXP)
    }

    func addTask(
        title: String,
        dimension: LifeDimension = .execution,
        priority: TaskPriority = .normal,
        difficulty: TaskDifficulty = .medium,
        estimatedMinutes: Int = 25,
        scheduledDay: Date = .now,
        source: TaskSource = .manual,
        relatedMajorGoalID: UUID? = nil,
        relatedMilestoneID: UUID? = nil
    ) {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        snapshot.tasks.append(
            TodoTask(
                title: cleaned,
                dimension: dimension,
                priority: priority,
                difficulty: difficulty,
                estimatedMinutes: estimatedMinutes,
                scheduledDay: scheduledDay,
                source: source,
                relatedMajorGoalID: relatedMajorGoalID,
                relatedMilestoneID: relatedMilestoneID
            )
        )
        if Calendar.current.isDateInToday(scheduledDay) {
            rescheduleToday(mode: .smart, shouldPersist: false)
        }
        persist()
    }

    func updateTask(_ task: TodoTask) {
        guard let index = snapshot.tasks.firstIndex(where: { $0.id == task.id }) else { return }
        let previous = snapshot.tasks[index]
        snapshot.tasks[index] = task
        ProgressEngine.syncMilestoneProgressForUpdatedTask(previous: previous, updated: task, snapshot: &snapshot)
        persist()
        toastMessage = "任务已更新"
    }

    @discardableResult
    func toggleTask(_ taskID: UUID) -> TaskAward? {
        rollQuarterIfNeeded()
        guard let task = snapshot.tasks.first(where: { $0.id == taskID }) else { return nil }
        if task.status == .completed {
            if ProgressEngine.undoCompletion(taskID: taskID, snapshot: &snapshot) {
                toastMessage = "已撤销完成"
            }
        } else if let award = ProgressEngine.complete(taskID: taskID, snapshot: &snapshot) {
            recordCompletionHabit(for: task)
            let combo = completedTodayCount
            if combo >= 3 {
                toastMessage = "COMBO \(combo)!  +\(award.xp) XP  ·  +\(award.coins) 分"
            } else {
                toastMessage = "+\(award.xp) XP  ·  +\(award.coins) 分"
            }
            persist()
            return award
        }
        persist()
        return nil
    }

    func deleteTask(_ taskID: UUID) {
        if snapshot.tasks.first(where: { $0.id == taskID })?.status == .completed {
            _ = ProgressEngine.undoCompletion(taskID: taskID, snapshot: &snapshot)
        }
        snapshot.tasks.removeAll { $0.id == taskID }
        persist()
    }

    func postponeTask(_ taskID: UUID) {
        guard let index = snapshot.tasks.firstIndex(where: { $0.id == taskID }),
              let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) else { return }
        snapshot.tasks[index].scheduledDay = tomorrow
        snapshot.tasks[index].plannedStart = nil
        snapshot.tasks[index].plannedEnd = nil
        persist()
        toastMessage = "已顺延到明天"
    }

    func reorderToday(mode: TaskSortMode) {
        rescheduleToday(mode: mode, shouldPersist: true)
        toastMessage = "已按「\(mode.displayName)」重排"
    }

    func generatePlan(from input: String) async {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }
        do {
            recordPlanningHabit()
            #if DEBUG
            let debugProcessInfo = ProcessInfo.processInfo
            let forceLocalGenerator =
                debugProcessInfo.environment["AI_TODO_DEBUG_FORCE_LOCAL_GENERATOR"] == "1"
                || debugProcessInfo.environment["SIMCTL_CHILD_AI_TODO_DEBUG_FORCE_LOCAL_GENERATOR"] == "1"
                || debugProcessInfo.arguments.contains("--ai-todo-debug-force-local-generator")
            #else
            let forceLocalGenerator = false
            #endif

            if !forceLocalGenerator {
                for profile in aiProfiles.sortedForUse() where profile.isEnabled {
                    do {
                        let credentials = try aiConfigurationStore.loadCredentials(profileID: profile.id)
                        let remoteGenerator = OpenAICompatiblePlanGenerator(
                            configuration: profile.configuration,
                            credentials: credentials,
                            userContext: userContextPrompt
                        )
                        activeDraft = prepareDraft(try await remoteGenerator.generatePlan(from: input, for: .now))
                        markAIProfile(profile.id, state: .success, message: "生成成功")
                        toastMessage = "已使用 \(profile.displayName) 生成"
                        return
                    } catch {
                        markAIProfile(profile.id, state: .failed, message: error.localizedDescription)
                        continue
                    }
                }
            }

            activeDraft = prepareDraft(try await localPlanGenerator.generatePlan(from: input, for: .now))
            if aiProfiles.contains(where: \.isEnabled) && !forceLocalGenerator {
                toastMessage = "AI 配置暂不可用，已用本地规则生成"
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func testAIConnection(profileID: UUID) async {
        isTestingAIConnection = true
        errorMessage = nil
        defer { isTestingAIConnection = false }

        do {
            guard let profile = aiProfiles.first(where: { $0.id == profileID }) else { return }
            guard profile.isEnabled else {
                errorMessage = "请先开启自定义 AI。"
                return
            }
            let credentials = try aiConfigurationStore.loadCredentials(profileID: profile.id)
            let remoteGenerator = OpenAICompatiblePlanGenerator(
                configuration: profile.configuration,
                credentials: credentials,
                userContext: userContextPrompt
            )
            _ = try await remoteGenerator.generatePlan(from: "测试连接：今天喝一杯水", for: .now)
            markAIProfile(profile.id, state: .success, message: "连接可用")
            toastMessage = "\(profile.displayName) 连接可用"
        } catch {
            markAIProfile(profileID, state: .failed, message: error.localizedDescription)
            errorMessage = "AI 连接测试失败：\(error.localizedDescription)"
        }
    }

    func removeTaskFromDraft(_ taskID: UUID) {
        activeDraft?.tasks.removeAll { $0.id == taskID }
    }

    func confirmActiveDraft() {
        guard let draft = activeDraft, !draft.tasks.isEmpty else { return }
        snapshot.tasks.append(contentsOf: draft.tasks)
        snapshot.planDrafts.insert(draft, at: 0)
        activeDraft = nil
        persist()
        toastMessage = "今日行动已生成"
    }

    func cancelActiveDraft() {
        activeDraft = nil
    }

    func addReward(
        title: String,
        cost: Int,
        rarity: RewardRarity = .common,
        cooldownDays: Int? = nil,
        isWeeklyLimited: Bool = false,
        stock: Int? = nil
    ) {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, cost > 0 else { return }
        snapshot.rewards.append(
            Reward(
                title: cleaned,
                cost: cost,
                rarity: rarity,
                cooldownDays: cooldownDays,
                isWeeklyLimited: isWeeklyLimited,
                stock: stock
            )
        )
        persist()
    }

    func updateReward(_ reward: Reward) {
        guard let index = snapshot.rewards.firstIndex(where: { $0.id == reward.id }) else { return }
        snapshot.rewards[index] = reward
        persist()
        toastMessage = "奖励已更新"
    }

    func deleteReward(_ rewardID: UUID) {
        snapshot.rewards.removeAll { $0.id == rewardID }
        persist()
        toastMessage = "奖励已删除"
    }

    func rewardAvailability(_ reward: Reward) -> RewardAvailability {
        ProgressEngine.availability(for: reward, in: snapshot)
    }

    @discardableResult
    func redeem(_ rewardID: UUID) -> Redemption? {
        guard let reward = snapshot.rewards.first(where: { $0.id == rewardID }) else { return nil }
        let availability = ProgressEngine.availability(for: reward, in: snapshot)
        if let redemption = ProgressEngine.redeem(rewardID: rewardID, snapshot: &snapshot) {
            toastMessage = "已兑换：\(redemption.rewardTitle)"
            persist()
            return redemption
        } else {
            errorMessage = availability.reason ?? "暂时不能兑换这个奖励。"
            return nil
        }
    }

    func saveAIProfile(_ profile: AIProviderProfile, accessKey: String, secretKey: String) {
        do {
            var profiles = aiProfiles
            var value = profile
            value.configuration.isEnabled = value.isEnabled
            if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
                profiles[index] = value
            } else {
                value.sortOrder = profiles.count
                profiles.append(value)
            }
            try aiConfigurationStore.saveProfiles(profiles)
            try aiConfigurationStore.updateCredentials(profileID: value.id, accessKey: accessKey, secretKey: secretKey)
            aiProfiles = aiConfigurationStore.loadProfiles()
            aiCredentialStatuses = aiConfigurationStore.credentialStatuses(for: aiProfiles)
            toastMessage = value.isEnabled ? "AI 配置已保存" : "AI 配置已停用"
        } catch {
            errorMessage = "AI 设置保存失败：\(error.localizedDescription)"
        }
    }

    func deleteAIProfile(_ profileID: UUID) {
        aiProfiles.removeAll { $0.id == profileID }
        do {
            try aiConfigurationStore.saveProfiles(aiProfiles)
            try aiConfigurationStore.clearCredentials(profileID: profileID)
            aiCredentialStatuses = aiConfigurationStore.credentialStatuses(for: aiProfiles)
            toastMessage = "AI 配置已删除"
        } catch {
            errorMessage = "AI 配置删除失败：\(error.localizedDescription)"
        }
    }

    func clearAICredentials(profileID: UUID) {
        do {
            try aiConfigurationStore.clearCredentials(profileID: profileID)
            aiCredentialStatuses = aiConfigurationStore.credentialStatuses(for: aiProfiles)
            toastMessage = "已清除 AK/SK"
        } catch {
            errorMessage = "AK/SK 清除失败：\(error.localizedDescription)"
        }
    }

    func saveUserContext(explicitPrompt: String? = nil, learnedPrompt: String? = nil) {
        var profile = userContextProfile
        if let explicitPrompt { profile.explicitPrompt = explicitPrompt.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let learnedPrompt { profile.learnedPrompt = learnedPrompt.trimmingCharacters(in: .whitespacesAndNewlines) }
        profile.updatedAt = .now
        snapshot.userContextProfile = profile
        rescheduleToday(mode: .smart, shouldPersist: false)
        persist()
        toastMessage = "用户画像已保存"
    }

    func addMajorGoal(
        title: String,
        nextAction: String,
        deadline: Date?,
        milestoneTitles: [String]
    ) {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty else { return }

        let cleanedAction = nextAction.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedMilestones = milestoneTitles
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(5)
            .map { GoalMilestone(title: $0) }

        let milestones: [GoalMilestone]
        if cleanedMilestones.isEmpty {
            milestones = [
                GoalMilestone(title: "明确 \(cleanedTitle) 的完成标准"),
                GoalMilestone(title: cleanedAction.isEmpty ? "完成一个 30 分钟推进动作" : cleanedAction)
            ]
        } else {
            milestones = Array(cleanedMilestones)
        }

        snapshot.majorGoals.insert(
            MajorGoal(
                title: cleanedTitle,
                deadline: deadline,
                nextAction: cleanedAction,
                milestones: milestones
            ),
            at: 0
        )
        persist()
        toastMessage = "大事件已新增"
    }

    func updateMajorGoal(_ goal: MajorGoal) {
        guard let index = snapshot.majorGoals.firstIndex(where: { $0.id == goal.id }) else { return }
        let cleanedTitle = goal.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty else { return }

        snapshot.majorGoals[index].title = cleanedTitle
        snapshot.majorGoals[index].nextAction = goal.nextAction.trimmingCharacters(in: .whitespacesAndNewlines)
        snapshot.majorGoals[index].deadline = goal.deadline
        persist()
        toastMessage = "大事件已保存"
    }

    func addMilestone(goalID: UUID, title: String, targetCount: Int? = nil) {
        guard let goalIndex = snapshot.majorGoals.firstIndex(where: { $0.id == goalID }) else { return }
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty else { return }

        let milestone = GoalMilestone(
            title: cleanedTitle,
            targetCount: targetCount.map { max(2, $0) },
            currentCount: 0
        )
        var milestones = snapshot.majorGoals[goalIndex].milestones ?? []
        milestones.append(milestone)
        snapshot.majorGoals[goalIndex].milestones = milestones
        snapshot.majorGoals[goalIndex].isArchived = false
        snapshot.majorGoals[goalIndex].completedAt = nil
        ProgressEngine.refreshMajorGoalProgress(at: goalIndex, snapshot: &snapshot)
        persist()
        toastMessage = "子任务已新增"
    }

    func addNextActionFromGoal(_ goalID: UUID) {
        guard let goal = snapshot.majorGoals.first(where: { $0.id == goalID }) else { return }
        let todayTaskMilestoneIDs = Set(
            snapshot.tasks
                .filter { Calendar.current.isDateInToday($0.scheduledDay) && $0.relatedMajorGoalID == goalID }
                .compactMap(\.relatedMilestoneID)
        )

        if let milestone = goal.milestones?
            .first(where: { milestone in
                let target = max(1, milestone.targetCount ?? 1)
                let current = milestone.currentCount ?? (milestone.isCompleted ? target : 0)
                return current < target && !todayTaskMilestoneIDs.contains(milestone.id)
            }) {
            let task = TodoTask(
                title: milestone.title,
                notes: "关联大事件：\(goal.title)",
                dimension: inferGoalDimension(goalTitle: goal.title, milestoneTitle: milestone.title),
                priority: .important,
                difficulty: .medium,
                estimatedMinutes: 30,
                source: .majorGoal,
                relatedMajorGoalID: goal.id,
                relatedMilestoneID: milestone.id
            )
            snapshot.tasks.append(task)
            rescheduleToday(mode: .smart, shouldPersist: false)
            persist()
            toastMessage = "已加入日常任务"
            return
        }

        let alreadyAddedFallback = snapshot.tasks.contains {
            Calendar.current.isDateInToday($0.scheduledDay)
                && $0.relatedMajorGoalID == goalID
                && $0.relatedMilestoneID == nil
        }
        guard !alreadyAddedFallback else {
            toastMessage = "今天已经加入过这个大事件"
            return
        }

        addTask(
            title: goal.nextAction.isEmpty ? "推进\(goal.title)" : goal.nextAction,
            dimension: inferGoalDimension(goalTitle: goal.title, milestoneTitle: goal.nextAction),
            priority: .important,
            difficulty: .medium,
            estimatedMinutes: 30,
            source: .majorGoal,
            relatedMajorGoalID: goal.id
        )
        toastMessage = "已加入日常任务"
    }

    @discardableResult
    func addMilestonesFromGoal(_ goalID: UUID, milestoneIDs: Set<UUID>, scheduledDay: Date) -> Int {
        let importedCount = ProgressEngine.importMilestonesFromGoal(
            goalID: goalID,
            milestoneIDs: milestoneIDs,
            scheduledDay: scheduledDay,
            snapshot: &snapshot,
            calendar: Calendar.current
        ) { goal, milestone in
            inferGoalDimension(goalTitle: goal.title, milestoneTitle: milestone.title)
        }

        if Calendar.current.isDateInToday(scheduledDay) {
            rescheduleToday(mode: .smart, shouldPersist: false)
        }
        persist()
        toastMessage = importedCount > 0 ? "已导入 \(importedCount) 个子任务" : "没有可导入的子任务"
        return importedCount
    }

    func isMilestoneScheduled(goalID: UUID, milestoneID: UUID, on day: Date) -> Bool {
        snapshot.tasks.contains {
            Calendar.current.isDate($0.scheduledDay, inSameDayAs: day)
                && $0.relatedMajorGoalID == goalID
                && $0.relatedMilestoneID == milestoneID
        }
    }

    func milestoneHasLinkedTaskProgress(goalID: UUID, milestoneID: UUID) -> Bool {
        guard let goal = snapshot.majorGoals.first(where: { $0.id == goalID }),
              let milestone = goal.milestones?.first(where: { $0.id == milestoneID }) else { return false }
        return milestone.progressEvents?.contains(where: { $0.taskID != nil }) == true
    }

    func breakdownMajorGoal(_ goalID: UUID) {
        guard let index = snapshot.majorGoals.firstIndex(where: { $0.id == goalID }) else { return }
        let goal = snapshot.majorGoals[index]
        snapshot.majorGoals[index].milestones = [
            GoalMilestone(title: "明确 \(goal.title) 的完成标准"),
            GoalMilestone(title: "拆出本周最小可交付"),
            GoalMilestone(title: goal.nextAction.isEmpty ? "完成一个 30 分钟推进动作" : goal.nextAction)
        ]
        persist()
        toastMessage = "已拆成 3 个子任务"
    }

    func completeMilestone(goalID: UUID, milestoneID: UUID) {
        let didChange = ProgressEngine.completeMilestone(goalID: goalID, milestoneID: milestoneID, snapshot: &snapshot)
        persist()
        toastMessage = didChange ? "子任务已完成" : "子任务已是完成状态"
    }

    func cancelMilestoneCompletion(goalID: UUID, milestoneID: UUID, unlinkRelatedTasks: Bool = false) {
        let unlinkedTaskIDs = ProgressEngine.cancelMilestoneCompletion(
            goalID: goalID,
            milestoneID: milestoneID,
            snapshot: &snapshot,
            unlinkRelatedTasks: unlinkRelatedTasks
        )
        persist()
        if unlinkRelatedTasks, !unlinkedTaskIDs.isEmpty {
            toastMessage = "已取消完成，并解除 \(unlinkedTaskIDs.count) 个任务关联"
        } else {
            toastMessage = "已取消子任务完成"
        }
    }

    func updateMilestone(goalID: UUID, milestone: GoalMilestone) {
        guard let goalIndex = snapshot.majorGoals.firstIndex(where: { $0.id == goalID }),
              let milestoneIndex = snapshot.majorGoals[goalIndex].milestones?.firstIndex(where: { $0.id == milestone.id }) else { return }
        let cleanedTitle = milestone.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty else { return }

        var updatedMilestone = milestone
        updatedMilestone.title = cleanedTitle
        snapshot.majorGoals[goalIndex].milestones?[milestoneIndex] = updatedMilestone
        ProgressEngine.refreshMajorGoalProgress(at: goalIndex, snapshot: &snapshot)
        persist()
        toastMessage = "子任务已保存"
    }

    func deleteMilestone(goalID: UUID, milestoneID: UUID) {
        let unlinkedTaskIDs = ProgressEngine.deleteMilestone(
            goalID: goalID,
            milestoneID: milestoneID,
            snapshot: &snapshot
        )
        persist()
        if unlinkedTaskIDs.isEmpty {
            toastMessage = "子任务已删除"
        } else {
            toastMessage = "子任务已删除，并解除 \(unlinkedTaskIDs.count) 个任务关联"
        }
    }

    func deleteMajorGoal(_ goalID: UUID) {
        guard snapshot.majorGoals.contains(where: { $0.id == goalID }) else { return }
        snapshot.majorGoals.removeAll { $0.id == goalID }
        persist()
        toastMessage = "大事件已删除"
    }

    func dismissError() {
        errorMessage = nil
    }

    private func load() async {
        defer { isLoading = false }
        do {
            snapshot = try await persistence.load(default: .seeded())
            snapshot.lifeRoutine = snapshot.lifeRoutine ?? LifeRoutine()
            snapshot.usageHabit = snapshot.usageHabit ?? UsageHabit()
            snapshot.userContextProfile = snapshot.userContextProfile ?? UserContextProfile()
            snapshot.pointHistory = snapshot.pointHistory ?? []
            snapshot.quarterRecords = snapshot.quarterRecords ?? []
            rollQuarterIfNeeded()
        } catch {
            errorMessage = "本地数据读取失败：\(error.localizedDescription)"
        }
    }

    private func persist() {
        let value = snapshot
        Task {
            do {
                try await persistence.save(value)
            } catch {
                errorMessage = "保存失败：\(error.localizedDescription)"
            }
        }
    }

    private func prepareDraft(_ draft: PlanDraft) -> PlanDraft {
        var result = draft
        result.tasks = ScheduleEngine.scheduled(
            sanitized(tasks: draft.tasks),
            mode: .smart,
            routine: lifeRoutine,
            habit: usageHabit,
            day: .now
        )
        return result
    }

    private func sanitized(tasks: [TodoTask]) -> [TodoTask] {
        tasks.prefix(10).compactMap { task in
            let cleanedTitle = task.title
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
            guard !cleanedTitle.isEmpty else { return nil }
            var value = task
            value.title = String(cleanedTitle.prefix(80))
            value.estimatedMinutes = max(5, min(value.estimatedMinutes, 240))
            return value
        }
    }

    private func rescheduleToday(mode: TaskSortMode, shouldPersist: Bool) {
        let today = snapshot.tasks.filter { Calendar.current.isDateInToday($0.scheduledDay) }
        let scheduled = ScheduleEngine.scheduled(
            today,
            mode: mode,
            routine: lifeRoutine,
            habit: usageHabit,
            day: .now
        )
        for task in scheduled {
            if let index = snapshot.tasks.firstIndex(where: { $0.id == task.id }) {
                snapshot.tasks[index] = task
            }
        }
        if shouldPersist { persist() }
    }

    private func recordPlanningHabit() {
        var habit = usageHabit
        ScheduleEngine.recordPlanningHabit(&habit)
        snapshot.usageHabit = habit
        refreshLearnedPrompt(from: habit)
    }

    private func recordCompletionHabit(for task: TodoTask) {
        var habit = usageHabit
        ScheduleEngine.recordCompletionHabit(&habit, task: task)
        snapshot.usageHabit = habit
        refreshLearnedPrompt(from: habit)
    }

    private func refreshLearnedPrompt(from habit: UsageHabit) {
        var lines: [String] = []
        if let minute = habit.preferredPlanningMinutes {
            lines.append("用户通常在 \(ScheduleEngine.timeString(minutes: minute)) 左右生成当天计划。")
        }
        for (dimension, minute) in habit.completionMinutesByDimension.sorted(by: { $0.key.displayName < $1.key.displayName }) {
            lines.append("用户的「\(dimension.displayName)」任务常在 \(ScheduleEngine.timeString(minutes: minute)) 左右完成。")
        }
        var profile = userContextProfile
        profile.learnedPrompt = lines.joined(separator: "\n")
        profile.updatedAt = .now
        snapshot.userContextProfile = profile
    }

    private func markAIProfile(_ profileID: UUID, state: AIConnectionState, message: String) {
        guard let index = aiProfiles.firstIndex(where: { $0.id == profileID }) else { return }
        aiProfiles[index].connectionState = state
        aiProfiles[index].lastTestMessage = message
        aiProfiles[index].lastTestedAt = .now
        if state == .success {
            aiProfiles[index].lastSuccessfulAt = .now
        }
        do {
            try aiConfigurationStore.saveProfiles(aiProfiles)
        } catch {
            errorMessage = "AI 状态保存失败：\(error.localizedDescription)"
        }
    }

    private func rollQuarterIfNeeded(now: Date = .now) {
        let currentKey = QuarterClock.key(for: now)
        snapshot.quarterRecords = snapshot.quarterRecords ?? []
        guard let activeKey = snapshot.activeQuarterKey else {
            snapshot.activeQuarterKey = currentKey
            return
        }
        guard activeKey != currentKey else { return }

        if !(snapshot.quarterRecords ?? []).contains(where: { $0.quarterKey == activeKey }) {
            let completedTaskCount = snapshot.tasks.filter { $0.status == .completed }.count
            let coinsEarned = earnedCoins(in: activeKey)
            snapshot.quarterRecords?.insert(
                QuarterRecord(
                    quarterKey: activeKey,
                    rating: QuarterClock.rating(
                        for: snapshot.profile.dimensionXP,
                        coinsEarned: coinsEarned
                    ),
                    dimensionXP: snapshot.profile.dimensionXP,
                    completedTaskCount: completedTaskCount,
                    coinsEarned: coinsEarned,
                    startedAt: QuarterClock.startDate(for: activeKey) ?? now,
                    endedAt: now
                ),
                at: 0
            )
        }
        snapshot.profile.dimensionXP = [:]
        snapshot.activeQuarterKey = currentKey
    }

    private func inferGoalDimension(goalTitle: String, milestoneTitle: String) -> LifeDimension {
        let text = "\(goalTitle) \(milestoneTitle)"
        if text.localizedCaseInsensitiveContains("运动") || text.localizedCaseInsensitiveContains("训练") || text.localizedCaseInsensitiveContains("健身") {
            return .fitness
        }
        if text.localizedCaseInsensitiveContains("工作") || text.localizedCaseInsensitiveContains("App") || text.localizedCaseInsensitiveContains("项目") || text.localizedCaseInsensitiveContains("开发") {
            return .work
        }
        if text.localizedCaseInsensitiveContains("学习") || text.localizedCaseInsensitiveContains("阅读") {
            return .knowledge
        }
        if text.localizedCaseInsensitiveContains("生活") || text.localizedCaseInsensitiveContains("习惯") {
            return .life
        }
        return .execution
    }

    private func earnedCoins(in quarterKey: String, calendar: Calendar = .current) -> Int {
        guard let start = QuarterClock.startDate(for: quarterKey, calendar: calendar),
              let end = calendar.date(byAdding: .month, value: 3, to: start) else { return 0 }
        return pointHistory
            .filter { $0.occurredAt >= start && $0.occurredAt < end }
            .reduce(0) { $0 + max(0, $1.coins) }
    }

    private static var defaultSnapshotURL: URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("AIToDoRPG", isDirectory: true)
            .appendingPathComponent("snapshot-v1.json")
    }
}
