import SwiftUI

private enum TodayPanel {
    case tasks
    case records
}

struct TodayView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.rootDockBottomReserve) private var rootDockBottomReserve
    @State private var isShowingCapture = false
    @State private var captureInitialInput = ""
    @State private var shouldAutoGenerateCapture = false
    @State private var editingTask: TodoTask?
    @State private var quickTask = ""
    @State private var isShowingProgress = false
    @State private var progressDate = Date.now
    @State private var completionFeedback: CompletionFeedback?
    @State private var levelUpFeedback: LevelUpFeedback?
    @State private var pendingLevelUpFeedback: LevelUpFeedback?
    @State private var missionClearFeedback: MissionClearFeedback?
    @State private var pendingMissionClearFeedback: MissionClearFeedback?
    @State private var isCompletedTasksExpanded = false
    @State private var selectedPanel: TodayPanel = .tasks
    #if DEBUG
    @State private var didHandleDebugCaptureLaunch = false
    @State private var didHandleDebugTaskEditLaunch = false
    @State private var didHandleDebugProgressLaunch = false
    #endif

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(spacing: 0) {
                    statusHeader
                    contentPanel
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                if let feedback = displayedCompletionFeedback {
                    CompletionBurstView(feedback: feedback)
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                        .zIndex(10)
                        .task {
                            guard completionFeedback != nil else { return }
                            try? await Task.sleep(for: completionFeedbackDisplayDuration)
                            withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.34, dampingFraction: 0.78)) {
                                completionFeedback = nil
                                showNextQueuedFeedbackOrRelease()
                            }
                        }
                }

                if let feedback = displayedLevelUpFeedback {
                    LevelUpBurstView(feedback: feedback)
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                        .zIndex(11)
                        .task {
                            guard levelUpFeedback != nil else { return }
                            try? await Task.sleep(for: .milliseconds(1_850))
                            withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.34, dampingFraction: 0.78)) {
                                levelUpFeedback = nil
                                showNextQueuedFeedbackOrRelease()
                            }
                        }
                }

                if let feedback = displayedMissionClearFeedback {
                    MissionClearBurstView(feedback: feedback)
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                        .zIndex(12)
                        .task {
                            guard missionClearFeedback != nil else { return }
                            try? await Task.sleep(for: missionClearFeedbackDisplayDuration)
                            withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.34, dampingFraction: 0.78)) {
                                missionClearFeedback = nil
                                releaseCinematicOverlayIfNoFeedbackRemains()
                            }
                        }
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                if selectedPanel == .tasks && !isCinematicFeedbackVisible {
                    TodayCommandBar(
                        text: $quickTask,
                        isGenerating: store.isGenerating,
                        addAction: addQuickTask,
                        aiAction: openCaptureForAI
                    )
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 10 + rootDockBottomReserve)
                    .background(AppTheme.panel.opacity(0.92))
                }
            }
            .sheet(isPresented: $isShowingCapture, onDismiss: resetCaptureState) {
                AICaptureView(initialInput: captureInitialInput, shouldAutoGenerate: shouldAutoGenerateCapture)
                    .environmentObject(store)
            }
            .sheet(item: $editingTask) { task in
                TaskEditView(task: task)
                    .environmentObject(store)
            }
            .sheet(isPresented: $isShowingProgress) {
                ProgressTimelineView(day: progressDate)
                    .environmentObject(store)
            }
            .sensoryFeedback(.success, trigger: completionFeedback?.id)
            #if DEBUG
            .onAppear {
                openDebugCaptureIfRequested()
                openDebugTaskEditorIfRequested()
                openDebugProgressIfRequested()
            }
            .task {
                openDebugCaptureIfRequested()
                openDebugTaskEditorIfRequested()
                openDebugProgressIfRequested()
            }
            #endif
        }
    }

    private var statusHeader: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("日常")
                        .font(.system(size: 46, weight: .black, design: .rounded))
                    Text(Date.now.formatted(.dateTime.month().day().weekday(.wide)))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 5) {
                    Text("LV. \(store.level)")
                        .font(.title2.weight(.black))
                        .foregroundStyle(AppTheme.red)
                    HStack(spacing: 6) {
                        MetricPill(icon: "flame.fill", text: "第 \(store.snapshot.profile.currentStreak) 天", color: .orange)
                        MetricPill(icon: "star.fill", text: "\(store.snapshot.profile.coins)")
                    }
                }
            }

            let progress = store.levelProgress
            VStack(alignment: .leading, spacing: 5) {
                ProgressView(value: Double(progress.current), total: Double(progress.needed))
                    .tint(AppTheme.yellow)
                Text("升级进度 \(progress.current) / \(progress.needed) XP")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                TodayPanelButton(
                    title: "日常任务",
                    icon: "checklist",
                    isSelected: selectedPanel == .tasks
                ) {
                    withAnimation(.snappy) { selectedPanel = .tasks }
                }
                TodayPanelButton(
                    title: "每日记录",
                    icon: "calendar",
                    isSelected: selectedPanel == .records
                ) {
                    withAnimation(.snappy) { selectedPanel = .records }
                }
                Spacer()
                if selectedPanel == .tasks {
                    reorderMenu
                    Text("\(completedTodayCountForDisplay)/\(todayTasksForDisplay.count)完成")
                        .font(.caption.weight(.black))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
        }
        .foregroundStyle(AppTheme.ivory)
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var contentPanel: some View {
        switch selectedPanel {
        case .tasks:
            taskList
                .transition(.opacity.combined(with: .move(edge: .leading)))
        case .records:
            DailyRecordsView(editingTask: $editingTask)
                .environmentObject(store)
                .transition(.opacity.combined(with: .move(edge: .trailing)))
        }
    }

    @ViewBuilder
    private var taskList: some View {
        if store.isLoading {
            Spacer()
            ProgressView("载入今日行动…")
            Spacer()
        } else if todayTasksForDisplay.isEmpty {
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "bolt.heart.fill")
                        .font(.system(size: 44, weight: .black))
                        .foregroundStyle(AppTheme.red)
                    Text("今天还没有行动")
                        .font(.title2.weight(.black))
                    Text("写下脑子里的事，让 AI 帮你整理；\n或者先快速添加一条。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Text("底部输入框可以快速添加；右侧 AI 整理会进入确认清单。")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 18)
                .padding(.top, 36)
                .padding(.bottom, 118)
            }
            .foregroundStyle(AppTheme.ivory)
        } else {
            let pendingTasks = todayTasksForDisplay.filter { $0.status != .completed }
            let completedTasks = todayTasksForDisplay.filter { $0.status == .completed }

            ScrollView {
                LazyVStack(spacing: 10) {
                    currentProgressCard
                        .padding(.horizontal, 18)
                        .padding(.top, 4)

                ForEach(pendingTasks) { task in
                    taskRow(for: task)
                        .padding(.horizontal, 18)
                }

                if !completedTasks.isEmpty {
                    completedTasksToggle(count: completedTasks.count)
                        .padding(.horizontal, 18)
                        .padding(.top, 3)

                    if isCompletedTasksExpanded {
                        ForEach(completedTasks) { task in
                            taskRow(for: task)
                                .padding(.horizontal, 18)
                        }
                    }
                }
            }
                .padding(.bottom, 118)
            }
        }
    }

    private func taskRow(for task: TodoTask) -> some View {
        TaskRow(task: task) {
            withAnimation(.snappy) {
                let previousLevel = store.level
                let relatedGoalID = task.relatedMajorGoalID
                let wasRelatedGoalArchived = isGoalArchived(relatedGoalID)
                if let award = store.toggleTask(task.id) {
                    store.isCinematicOverlayPresented = true
                    completionFeedback = CompletionFeedback(
                        taskTitle: task.title,
                        award: award,
                        traces: completionTraces(for: task, award: award)
                    )
                    let currentLevel = store.level
                    if currentLevel > previousLevel {
                        let feedback = LevelUpFeedback(
                            previousLevel: previousLevel,
                            currentLevel: currentLevel,
                            title: store.characterTitle,
                            progress: store.levelProgress
                        )
                        pendingLevelUpFeedback = feedback
                    }
                    if let feedback = missionClearFeedbackIfNeeded(
                        goalID: relatedGoalID,
                        wasArchivedBeforeCompletion: wasRelatedGoalArchived
                    ) {
                        pendingMissionClearFeedback = feedback
                    }
                }
            }
        } edit: {
            editingTask = task
        } postpone: {
            store.postponeTask(task.id)
        } delete: {
            store.deleteTask(task.id)
        }
    }

    private var todayTasksForDisplay: [TodoTask] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-today-task-list-sample") {
            return TodoTask.todayListDebugSamples
        }
        #endif
        return store.todayTasks
    }

    private var completedTodayCountForDisplay: Int {
        todayTasksForDisplay.filter { $0.status == .completed }.count
    }

    private var completionFeedbackDisplayDuration: Duration {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-completion-burst") {
            return .milliseconds(4_200)
        }
        #endif
        return .milliseconds(1_450)
    }

    private var missionClearFeedbackDisplayDuration: Duration {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-mission-clear-burst") {
            return .milliseconds(4_200)
        }
        #endif
        return .milliseconds(1_900)
    }

    private var displayedCompletionFeedback: CompletionFeedback? {
        if let completionFeedback {
            return completionFeedback
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-completion-burst") {
            return CompletionFeedback(
                taskTitle: debugValue(environmentKey: "AI_TODO_DEBUG_COMPLETION_TITLE", argument: "--ai-todo-debug-completion-title") ?? "完成核心交互",
                award: TaskAward(
                    xp: 16,
                    coins: 8,
                    dimensionGains: [
                        DimensionGain(dimension: .execution, points: 2),
                        DimensionGain(dimension: .work, points: 2),
                        DimensionGain(dimension: .knowledge, points: 1)
                    ]
                ),
                traces: [
                    CompletionTrace(icon: "list.clipboard.fill", title: "POINT LOG", detail: "积分历史已写入", color: AppTheme.yellow),
                    CompletionTrace(icon: "calendar.badge.checkmark", title: "DAILY RECORD", detail: "每日记录同步", color: AppTheme.teal),
                    CompletionTrace(icon: "flag.checkered", title: "MISSION LINK", detail: "子任务同步推进", color: AppTheme.red)
                ]
            )
        }
        #endif
        return nil
    }

    private var displayedLevelUpFeedback: LevelUpFeedback? {
        if let levelUpFeedback {
            return levelUpFeedback
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-level-up-burst") {
            return LevelUpFeedback(
                previousLevel: 1,
                currentLevel: 2,
                title: "节奏掌控者",
                progress: (current: 18, needed: 150)
            )
        }
        #endif
        return nil
    }

    private var displayedMissionClearFeedback: MissionClearFeedback? {
        if let missionClearFeedback {
            return missionClearFeedback
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-mission-clear-burst") {
            return MissionClearFeedback(
                title: "建立稳定运动习惯",
                completedCount: 3,
                totalCount: 3,
                completedAt: .now
            )
        }
        #endif
        return nil
    }

    private var isCinematicFeedbackVisible: Bool {
        displayedCompletionFeedback != nil
            || displayedLevelUpFeedback != nil
            || displayedMissionClearFeedback != nil
            || pendingLevelUpFeedback != nil
            || pendingMissionClearFeedback != nil
    }

    private func releaseCinematicOverlayIfNoFeedbackRemains() {
        if completionFeedback == nil,
           levelUpFeedback == nil,
           pendingLevelUpFeedback == nil,
           missionClearFeedback == nil,
           pendingMissionClearFeedback == nil {
            store.isCinematicOverlayPresented = false
        }
    }

    private func showNextQueuedFeedbackOrRelease() {
        if levelUpFeedback == nil, let pendingLevelUpFeedback {
            self.pendingLevelUpFeedback = nil
            levelUpFeedback = pendingLevelUpFeedback
            return
        }

        if missionClearFeedback == nil, let pendingMissionClearFeedback {
            self.pendingMissionClearFeedback = nil
            missionClearFeedback = pendingMissionClearFeedback
            return
        }

        releaseCinematicOverlayIfNoFeedbackRemains()
    }

    private func isGoalArchived(_ goalID: UUID?) -> Bool {
        guard let goalID,
              let goal = store.snapshot.majorGoals.first(where: { $0.id == goalID }) else { return false }
        return goal.isArchived == true
    }

    private func missionClearFeedbackIfNeeded(
        goalID: UUID?,
        wasArchivedBeforeCompletion: Bool
    ) -> MissionClearFeedback? {
        guard let goalID, !wasArchivedBeforeCompletion,
              let completedGoal = store.completedMajorGoals.first(where: { $0.id == goalID }),
              completedGoal.isArchived == true else { return nil }
        let milestones = completedGoal.milestones ?? []
        return MissionClearFeedback(
            title: completedGoal.title,
            completedCount: milestones.filter(isMilestoneCompleted).count,
            totalCount: max(1, milestones.count),
            completedAt: completedGoal.completedAt ?? .now
        )
    }

    private func isMilestoneCompleted(_ milestone: GoalMilestone) -> Bool {
        let target = max(1, milestone.targetCount ?? 1)
        let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
        return current >= target
    }

    private func completionTraces(for task: TodoTask, award: TaskAward) -> [CompletionTrace] {
        var traces = [
            CompletionTrace(
                icon: "list.clipboard.fill",
                title: "POINT LOG",
                detail: "+\(award.coins) 分 · +\(award.xp) XP",
                color: AppTheme.yellow
            ),
            CompletionTrace(
                icon: "calendar.badge.checkmark",
                title: "DAILY RECORD",
                detail: "今日完成记录已同步",
                color: AppTheme.teal
            )
        ]

        if let relatedGoalID = task.relatedMajorGoalID,
           let goal = store.snapshot.majorGoals.first(where: { $0.id == relatedGoalID }) {
            let milestoneTitle = (goal.milestones ?? [])
                .first(where: { $0.id == task.relatedMilestoneID })?
                .title
            traces.append(
                CompletionTrace(
                    icon: "flag.checkered",
                    title: "MISSION LINK",
                    detail: milestoneTitle.map { "子任务：\($0)" } ?? "大事件：\(goal.title)",
                    color: AppTheme.red
                )
            )
        }

        return traces
    }

    private var dailyReviewForDisplay: DailyReview {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-today-task-list-sample") {
            return ScheduleEngine.dailyReview(tasks: todayTasksForDisplay, records: [], day: .now)
        }
        #endif
        return store.dailyReview
    }

    private func completedTasksToggle(count: Int) -> some View {
        Button {
            withAnimation(.snappy) {
                isCompletedTasksExpanded.toggle()
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isCompletedTasksExpanded ? "chevron.down.circle.fill" : "chevron.right.circle.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.teal)
                Text("已完成 \(count)")
                    .font(.headline.weight(.black))
                Spacer()
            }
            .foregroundStyle(AppTheme.black)
            .padding(14)
            .background(AppTheme.ivory.opacity(0.88))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 14, bottomTrailingRadius: 5, topTrailingRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var reorderMenu: some View {
        Menu {
            ForEach(TaskSortMode.allCases, id: \.self) { mode in
                Button {
                    store.reorderToday(mode: mode)
                } label: {
                    Label(mode.displayName, systemImage: mode == .smart ? "sparkles" : "arrow.up.arrow.down")
                }
            }
        } label: {
            Label("重排", systemImage: "calendar.badge.clock")
                .font(.caption.weight(.black))
                .foregroundStyle(AppTheme.yellow)
        }
    }

    private var currentProgressCard: some View {
        let review = dailyReviewForDisplay
        return Button {
            progressDate = .now
            isShowingProgress = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("当前进展", systemImage: "sparkles")
                        .font(.headline.weight(.black))
                    Spacer()
                    if store.comboCount >= 3 {
                        Text("COMBO \(store.comboCount)")
                            .font(.caption.weight(.black))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(AppTheme.red)
                            .clipShape(Capsule())
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.black))
                        .foregroundStyle(.secondary)
                }
                Text(review.summary)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                HStack {
                    MetricMini(title: "完成率", value: "\(Int(review.completionRate * 100))%")
                    MetricMini(title: "完成任务", value: "\(review.completedCount)/\(review.totalCount)")
                    MetricMini(title: "季度评级", value: store.overallRating)
                }
            }
            .foregroundStyle(AppTheme.black)
            .padding(14)
            .background(AppTheme.ivory)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private func addQuickTask() {
        store.addTask(title: quickTask)
        quickTask = ""
    }

    private func openCaptureForAI() {
        let trimmed = quickTask.trimmingCharacters(in: .whitespacesAndNewlines)
        captureInitialInput = trimmed
        shouldAutoGenerateCapture = !trimmed.isEmpty
        if !trimmed.isEmpty {
            quickTask = ""
        }
        isShowingCapture = true
    }

    private func resetCaptureState() {
        captureInitialInput = ""
        shouldAutoGenerateCapture = false
    }

    #if DEBUG
    private func openDebugCaptureIfRequested() {
        guard !didHandleDebugCaptureLaunch else { return }
        guard debugFlag(environmentKey: "AI_TODO_DEBUG_OPEN_AI_CAPTURE", argument: "--ai-todo-debug-open-capture") else { return }
        didHandleDebugCaptureLaunch = true
        captureInitialInput = debugValue(environmentKey: "AI_TODO_DEBUG_AI_INPUT", argument: "--ai-todo-debug-input") ?? ""
        shouldAutoGenerateCapture = debugFlag(environmentKey: "AI_TODO_DEBUG_AI_AUTOGENERATE", argument: "--ai-todo-debug-autogenerate")
        if shouldAutoGenerateCapture && captureInitialInput.isEmpty {
            captureInitialInput = "今天要完成周报，晚上健身 45 分钟，还要买牛奶"
        }
        isShowingCapture = true
    }

    private func openDebugTaskEditorIfRequested() {
        guard !didHandleDebugTaskEditLaunch else { return }
        guard debugFlag(environmentKey: "AI_TODO_DEBUG_OPEN_TASK_EDIT", argument: "--ai-todo-debug-open-task-edit") else { return }
        didHandleDebugTaskEditLaunch = true
        let start = ScheduleEngine.date(on: .now, minutes: 9 * 60 + 30)
        let sample = TodoTask(
            title: "完成今日清单的核心交互",
            notes: "检查标题、备注、五维点数、时间和大事件关联。",
            dimension: .work,
            dimensionGains: [
                DimensionGain(dimension: .execution, points: 2),
                DimensionGain(dimension: .work, points: 2)
            ],
            priority: .important,
            difficulty: .medium,
            estimatedMinutes: 30,
            scheduledDay: .now,
            plannedStart: start,
            plannedEnd: Calendar.current.date(byAdding: .minute, value: 30, to: start),
            deadline: Calendar.current.date(byAdding: .hour, value: 6, to: start),
            source: .manual
        )
        editingTask = sample
    }

    private func openDebugProgressIfRequested() {
        guard !didHandleDebugProgressLaunch else { return }
        guard debugFlag(environmentKey: "AI_TODO_DEBUG_OPEN_PROGRESS_LOG", argument: "--ai-todo-debug-open-progress-log") else { return }
        didHandleDebugProgressLaunch = true
        progressDate = .now
        isShowingProgress = true
    }

    private func debugFlag(environmentKey: String, argument: String) -> Bool {
        let processInfo = ProcessInfo.processInfo
        return processInfo.environment[environmentKey] == "1"
            || processInfo.environment["SIMCTL_CHILD_\(environmentKey)"] == "1"
            || processInfo.arguments.contains(argument)
            || processInfo.arguments.contains("\(argument)=1")
    }

    private func debugValue(environmentKey: String, argument: String) -> String? {
        let processInfo = ProcessInfo.processInfo
        if let value = processInfo.environment[environmentKey] ?? processInfo.environment["SIMCTL_CHILD_\(environmentKey)"], !value.isEmpty {
            return value
        }

        for item in processInfo.arguments {
            let prefix = "\(argument)="
            if item.hasPrefix(prefix) {
                return String(item.dropFirst(prefix.count))
            }
        }

        if let index = processInfo.arguments.firstIndex(of: argument) {
            let nextIndex = processInfo.arguments.index(after: index)
            if processInfo.arguments.indices.contains(nextIndex) {
                return processInfo.arguments[nextIndex]
            }
        }

        return nil
    }
    #endif
}

private struct TodayCommandBar: View {
    @Binding var text: String
    let isGenerating: Bool
    let addAction: () -> Void
    let aiAction: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("要做什么？")
                        .font(.caption.weight(.black))
                        .foregroundStyle(.gray)
                    ZStack(alignment: .leading) {
                        if text.isEmpty {
                            Text("输入文字，AI 整理")
                                .font(.headline.weight(.black))
                                .foregroundStyle(AppTheme.black.opacity(0.46))
                                .lineLimit(1)
                        }
                        TextField("", text: $text)
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppTheme.black)
                            .textFieldStyle(.plain)
                            .submitLabel(.done)
                            .onSubmit(addAction)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 14)
            .frame(height: 58)
            .background(AppTheme.ivory)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: 4,
                bottomLeadingRadius: 18,
                bottomTrailingRadius: 4,
                topTrailingRadius: 18
            ))

            Button(action: aiAction) {
                VStack(spacing: 1) {
                    if isGenerating {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("AI")
                            .font(.headline.weight(.black))
                        Text("整理")
                            .font(.caption.weight(.black))
                    }
                }
                .foregroundStyle(AppTheme.ivory)
                .frame(width: 92, height: 58)
                .background(AppTheme.red)
                .clipShape(UnevenRoundedRectangle(
                    topLeadingRadius: 18,
                    bottomLeadingRadius: 4,
                    bottomTrailingRadius: 18,
                    topTrailingRadius: 4
                ))
            }
            .buttonStyle(.plain)
            .disabled(isGenerating)
        }
        .padding(8)
        .background(AppTheme.panel.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .stroke(AppTheme.ivory.opacity(0.16), lineWidth: 1.4)
        }
        .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
        .accessibilityElement(children: .contain)
    }
}

private struct TaskRow: View {
    let task: TodoTask
    let toggle: () -> Void
    let edit: () -> Void
    let postpone: () -> Void
    let delete: () -> Void

    var body: some View {
        let shape = TaskRowTicketShape(slant: task.status == .completed ? -16 : 22)

        HStack(spacing: 12) {
            Button(action: toggle) {
                Image(systemName: task.status == .completed ? "checkmark.circle.fill" : "circle")
                    .font(.title.weight(.black))
                    .foregroundStyle(task.status == .completed ? AppTheme.ivory : AppTheme.black)
                    .frame(width: 44, height: 50)
                    .background(rowTint.opacity(task.status == .completed ? 1 : 0.12), in: SlantedCapsuleShape(slant: 9))
                    .overlay {
                        SlantedCapsuleShape(slant: 9)
                            .stroke(task.status == .completed ? AppTheme.ivory.opacity(0.72) : AppTheme.black, lineWidth: 2)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.status == .completed ? "撤销完成" : "标记完成")

            VStack(alignment: .leading, spacing: 8) {
                Text(displayTitle)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppTheme.black)
                    .strikethrough(task.status == .completed)
                    .opacity(task.status == .completed ? 0.58 : 1)
                    .lineLimit(1)
                    .layoutPriority(2)

                Text("\(task.priority.displayName) · \(task.difficulty.displayName) · \(task.estimatedMinutes) 分钟")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
            }
            .layoutPriority(1)
            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 8) {
                let award = ProgressEngine.award(for: task)
                Text("+\(award.coins)")
                    .font(.headline.weight(.black))
                    .monospacedDigit()
                    .foregroundStyle(task.status == .completed ? AppTheme.black : AppTheme.ivory)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(rowTint, in: SlantedCapsuleShape(slant: -7))
                    .overlay {
                        SlantedCapsuleShape(slant: -7)
                            .stroke(AppTheme.black.opacity(0.2), lineWidth: 1.2)
                    }

                HStack(spacing: 6) {
                    let gains = ProgressEngine.dimensionGains(for: task)
                    ForEach(Array(gains.prefix(2))) { gain in
                        TaskIconBadge(
                            icon: gain.dimension.symbolName,
                            color: gain.dimension.color,
                            accessibilityText: "\(gain.dimension.displayName)+\(gain.points)"
                        )
                    }
                    if gains.count > 2 {
                        TaskIconBadge(
                            icon: "ellipsis",
                            color: AppTheme.black.opacity(0.58),
                            accessibilityText: "还有 \(gains.count - 2) 个维度"
                        )
                    }
                }
            }

            TaskRowActionMenu(edit: edit, postpone: postpone, delete: delete)
        }
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .padding(.vertical, 13)
        .background {
            shape
                .fill(AppTheme.ivory)
        }
        .background {
            shape
                .fill(AppTheme.black.opacity(task.status == .completed ? 0.42 : 0.92))
                .offset(x: 5, y: 5)
        }
        .overlay {
            shape
                .stroke(task.status == .completed ? rowTint.opacity(0.7) : AppTheme.black, lineWidth: 2.4)
        }
        .overlay(alignment: .topLeading) {
            Rectangle()
                .fill(rowTint)
                .frame(width: task.status == .completed ? 82 : 64, height: 5)
                .offset(x: 18, y: 0)
        }
        .opacity(task.status == .completed ? 0.84 : 1)
        .contentShape(Rectangle())
        .onTapGesture(perform: edit)
        .accessibilityElement(children: .combine)
    }

    private var displayTitle: String {
        guard task.title.count > 5 else { return task.title }
        return "\(task.title.prefix(5))…"
    }

    private var rowTint: Color {
        task.status == .completed ? AppTheme.teal : AppTheme.red
    }
}

private struct TaskRowActionMenu: View {
    let edit: () -> Void
    let postpone: () -> Void
    let delete: () -> Void

    var body: some View {
        Menu {
            Button(action: edit) {
                Label("编辑", systemImage: "pencil")
            }
            Button(action: postpone) {
                Label("顺延到明天", systemImage: "arrow.right")
            }
            Button(role: .destructive, action: delete) {
                Label("删除", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .frame(width: 34, height: 34)
                .background(AppTheme.black, in: SlantedCapsuleShape(slant: 8))
                .overlay {
                    SlantedCapsuleShape(slant: 8)
                        .stroke(AppTheme.red.opacity(0.6), lineWidth: 1.4)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("任务操作")
    }
}

private struct TaskRowTicketShape: Shape {
    var slant: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        let forward = max(0, slant)
        let backward = max(0, -slant)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + forward, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - max(10, backward), y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - backward, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#if DEBUG
private extension TodoTask {
    static var todayListDebugSamples: [TodoTask] {
        let now = Date()
        let morning = ScheduleEngine.date(on: now, minutes: 9 * 60 + 30)
        let afternoon = ScheduleEngine.date(on: now, minutes: 14 * 60)
        let evening = ScheduleEngine.date(on: now, minutes: 19 * 60)
        return [
            TodoTask(
                id: UUID(uuidString: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1") ?? UUID(),
                title: "完成今日清单的核心交互",
                notes: "检查日常任务列表、操作菜单和完成反馈。",
                dimension: .work,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 2),
                    DimensionGain(dimension: .work, points: 3)
                ],
                priority: .important,
                difficulty: .medium,
                estimatedMinutes: 30,
                scheduledDay: now,
                plannedStart: morning,
                source: .manual
            ),
            TodoTask(
                id: UUID(uuidString: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2") ?? UUID(),
                title: "跑步 30 分钟",
                notes: "完成后记录体感。",
                dimension: .fitness,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 1),
                    DimensionGain(dimension: .fitness, points: 3),
                    DimensionGain(dimension: .life, points: 1)
                ],
                priority: .normal,
                difficulty: .medium,
                estimatedMinutes: 30,
                scheduledDay: now,
                plannedStart: evening,
                source: .manual
            ),
            TodoTask(
                id: UUID(uuidString: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3") ?? UUID(),
                title: "整理明天资料",
                notes: "把交付物和待确认点列出来。",
                dimension: .knowledge,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 2),
                    DimensionGain(dimension: .knowledge, points: 1),
                    DimensionGain(dimension: .work, points: 2)
                ],
                priority: .important,
                difficulty: .easy,
                estimatedMinutes: 20,
                scheduledDay: now,
                plannedStart: afternoon,
                source: .manual
            ),
            TodoTask(
                id: UUID(uuidString: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb4") ?? UUID(),
                title: "做饭",
                notes: "简单健康就行。",
                dimension: .life,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 1),
                    DimensionGain(dimension: .life, points: 2)
                ],
                priority: .normal,
                difficulty: .easy,
                estimatedMinutes: 40,
                scheduledDay: now,
                status: .completed,
                source: .manual,
                completedAt: now.addingTimeInterval(-1_200)
            )
        ]
    }
}
#endif

private struct TodayPanelButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.black))
                Text(title)
                    .font(.subheadline.weight(.black))
            }
                .foregroundStyle(isSelected ? AppTheme.ivory : AppTheme.yellow)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSelected ? AppTheme.red : AppTheme.panel)
                .clipShape(UnevenRoundedRectangle(
                    topLeadingRadius: 2,
                    bottomLeadingRadius: 3,
                    bottomTrailingRadius: 16,
                    topTrailingRadius: 4
                ))
                .overlay {
                    if !isSelected {
                        UnevenRoundedRectangle(
                            topLeadingRadius: 2,
                            bottomLeadingRadius: 3,
                            bottomTrailingRadius: 16,
                            topTrailingRadius: 4
                        )
                        .stroke(AppTheme.red.opacity(0.55), lineWidth: 1.5)
                    }
                }
                .rotationEffect(.degrees(isSelected ? -1 : 0.4))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct CompletionFeedback: Identifiable {
    let id = UUID()
    let taskTitle: String
    let award: TaskAward
    let traces: [CompletionTrace]
}

private struct CompletionTrace: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let detail: String
    let color: Color
}

private struct LevelUpFeedback: Identifiable {
    let id = UUID()
    let previousLevel: Int
    let currentLevel: Int
    let title: String
    let progress: (current: Int, needed: Int)
}

private struct LevelUpBurstView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let feedback: LevelUpFeedback
    @State private var isPresented = false

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width - 30, 384)
            ZStack {
                Color.black.opacity(0.60)
                    .ignoresSafeArea()

                levelSpeedLines
                    .opacity(reduceMotion ? 0.18 : (isPresented ? 0.34 : 0))
                    .scaleEffect(reduceMotion ? 1 : (isPresented ? 1 : 0.78))

                ZStack(alignment: .topLeading) {
                    CompletionPanelShape()
                        .fill(AppTheme.yellow)
                        .offset(x: reduceMotion ? 4 : 10, y: reduceMotion ? 4 : 10)

                    CompletionPanelShape()
                        .fill(AppTheme.black)

                    GeometryReader { geometry in
                        let w = geometry.size.width
                        let h = geometry.size.height
                        Path { path in
                            path.move(to: CGPoint(x: w * 0.58, y: 0))
                            path.addLine(to: CGPoint(x: w, y: 0))
                            path.addLine(to: CGPoint(x: w, y: h))
                            path.addLine(to: CGPoint(x: w * 0.68, y: h))
                            path.closeSubpath()
                        }
                        .fill(AppTheme.red.opacity(0.54))
                    }
                    .clipShape(CompletionPanelShape())

                    VStack(alignment: .leading, spacing: 13) {
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: -2) {
                                Text("LEVEL")
                                Text("UP!")
                            }
                            .font(.system(size: 35, weight: .black, design: .rounded))
                            .kerning(-1.4)
                            .foregroundStyle(AppTheme.black)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(AppTheme.yellow)
                            .clipShape(SlantedCapsuleShape(slant: 16))
                            .overlay {
                                SlantedCapsuleShape(slant: 16)
                                    .stroke(AppTheme.black, lineWidth: 3)
                            }
                            .rotationEffect(.degrees(reduceMotion ? 0 : -5))

                            Spacer(minLength: 8)

                            HStack(spacing: 8) {
                                Text("\(feedback.previousLevel)")
                                    .foregroundStyle(AppTheme.ivory.opacity(0.58))
                                Image(systemName: "arrow.right")
                                    .font(.title3.weight(.black))
                                    .foregroundStyle(AppTheme.yellow)
                                Text("\(feedback.currentLevel)")
                                    .foregroundStyle(AppTheme.black)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(AppTheme.ivory, in: SlantedCapsuleShape(slant: -8))
                            }
                            .font(.system(size: 31, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(AppTheme.red, in: SlantedCapsuleShape(slant: -12))
                            .overlay {
                                SlantedCapsuleShape(slant: -12)
                                    .stroke(AppTheme.ivory, lineWidth: 3)
                            }
                            .rotationEffect(.degrees(reduceMotion ? 0 : 3))
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text("新称号")
                                .font(.caption.weight(.black))
                                .tracking(1.6)
                                .foregroundStyle(AppTheme.yellow)
                            Text(feedback.title)
                                .font(.title2.weight(.black))
                                .foregroundStyle(AppTheme.ivory)
                                .lineLimit(1)
                                .minimumScaleFactor(0.56)
                            Rectangle()
                                .fill(AppTheme.ivory.opacity(0.82))
                                .frame(width: min(width * 0.54, 206), height: 4)
                                .rotationEffect(.degrees(reduceMotion ? 0 : -1.4))
                        }

                        HStack(spacing: 7) {
                            LevelUpBadge(icon: "bolt.fill", text: "LV \(feedback.currentLevel)", color: AppTheme.red)
                            LevelUpBadge(icon: "chart.bar.fill", text: "\(feedback.progress.current)/\(feedback.progress.needed) XP", color: AppTheme.yellow)
                            LevelUpBadge(icon: "sparkles", text: "GROWTH", color: AppTheme.teal)
                        }

                        HStack(spacing: 8) {
                            ForEach(Array(["star.fill", "sparkles", "bolt.fill", "chart.line.uptrend.xyaxis"].enumerated()), id: \.offset) { index, symbol in
                                Image(systemName: symbol)
                                    .font(.subheadline.weight(.black))
                                    .foregroundStyle(index == 1 ? AppTheme.ivory : AppTheme.yellow)
                                    .rotationEffect(.degrees(reduceMotion ? 0 : (index.isMultiple(of: 2) ? -10 : 9)))
                            }
                            Text("GROWTH UPDATED")
                                .font(.caption.weight(.black))
                                .tracking(1.2)
                                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 17)

                    CompletionPanelShape()
                        .stroke(AppTheme.ivory, lineWidth: 4)

                    CompletionPanelShape()
                        .stroke(AppTheme.black, lineWidth: 8)
                        .offset(x: reduceMotion ? 0 : -2, y: reduceMotion ? 0 : -2)
                }
                .frame(width: width, height: 228)
                .rotationEffect(.degrees(reduceMotion ? 0 : (isPresented ? -1.6 : -8)))
                .scaleEffect(reduceMotion ? 1 : (isPresented ? 1 : 0.74))
                .offset(y: reduceMotion ? 0 : (isPresented ? 0 : 24))
                .shadow(color: AppTheme.yellow.opacity(reduceMotion ? 0.18 : 0.48), radius: 0, x: reduceMotion ? 3 : 10, y: reduceMotion ? 3 : 10)
                .shadow(color: .black.opacity(0.42), radius: reduceMotion ? 8 : 18, y: reduceMotion ? 4 : 10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            guard !reduceMotion else {
                isPresented = true
                return
            }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.64)) {
                isPresented = true
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("等级提升，从 \(feedback.previousLevel) 到 \(feedback.currentLevel)，新称号 \(feedback.title)")
    }

    private var levelSpeedLines: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                Capsule()
                    .fill(index.isMultiple(of: 3) ? AppTheme.yellow : AppTheme.ivory)
                    .frame(width: index.isMultiple(of: 3) ? 6 : 3, height: CGFloat(66 + (index % 4) * 24))
                    .rotationEffect(.degrees(Double(index) * 30 + 10))
                    .offset(x: cos(CGFloat(index) * .pi / 6) * 148, y: sin(CGFloat(index) * .pi / 6) * 148)
            }
        }
    }
}

private struct LevelUpBadge: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        Label(text, systemImage: icon)
            .font(.caption.weight(.black))
            .foregroundStyle(AppTheme.black)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(color.opacity(0.94))
            .clipShape(SlantedCapsuleShape(slant: 8))
            .overlay {
                SlantedCapsuleShape(slant: 8)
                    .stroke(AppTheme.ivory, lineWidth: 2)
            }
    }
}

private struct CompletionBurstView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let feedback: CompletionFeedback
    @State private var isPresented = false

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width - 28, 382)
            ZStack {
                Color.black.opacity(0.54)
                    .ignoresSafeArea()

                completionSpeedLines
                    .opacity(reduceMotion ? 0.22 : (isPresented ? 0.34 : 0))
                    .scaleEffect(reduceMotion ? 1 : (isPresented ? 1 : 0.78))

                ZStack(alignment: .topLeading) {
                    CompletionPanelShape()
                        .fill(AppTheme.red)
                        .offset(x: reduceMotion ? 4 : 8, y: reduceMotion ? 4 : 8)

                    CompletionPanelShape()
                        .fill(AppTheme.black)

                    CompletionPanelShape()
                        .fill(.linearGradient(
                            colors: [AppTheme.red.opacity(0.76), .clear],
                            startPoint: .topTrailing,
                            endPoint: .center
                        ))

                    GeometryReader { geometry in
                        let w = geometry.size.width
                        let h = geometry.size.height
                        Path { path in
                            path.move(to: CGPoint(x: w * 0.68, y: 0))
                            path.addLine(to: CGPoint(x: w, y: 0))
                            path.addLine(to: CGPoint(x: w, y: h * 0.56))
                            path.addLine(to: CGPoint(x: w * 0.86, y: h))
                            path.addLine(to: CGPoint(x: w * 0.58, y: h))
                            path.closeSubpath()
                        }
                        .fill(AppTheme.ivory.opacity(0.10))
                    }
                    .clipShape(CompletionPanelShape())

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top, spacing: 10) {
                            clearTape
                            Spacer(minLength: 4)
                            rewardStamp
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text("完成")
                                .font(.caption.weight(.black))
                                .tracking(2)
                                .foregroundStyle(AppTheme.yellow)
                            Text(feedback.taskTitle)
                                .font(.title2.weight(.black))
                                .foregroundStyle(AppTheme.ivory)
                                .lineLimit(1)
                                .minimumScaleFactor(0.56)
                            Rectangle()
                                .fill(AppTheme.ivory.opacity(0.82))
                                .frame(width: min(width * 0.52, 190), height: 4)
                                .rotationEffect(.degrees(reduceMotion ? 0 : -1.5))
                        }

                        HStack(spacing: 7) {
                            ForEach(feedback.award.dimensionGains.prefix(3)) { gain in
                                CompletionStatBadge(gain: gain)
                            }
                            if feedback.award.dimensionGains.count > 3 {
                                CompletionMoreBadge(count: feedback.award.dimensionGains.count - 3)
                            }
                            Spacer(minLength: 0)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("TRACE")
                                .font(.caption2.monospaced().weight(.black))
                                .tracking(1.4)
                                .foregroundStyle(AppTheme.yellow)
                            VStack(spacing: 5) {
                                ForEach(feedback.traces.prefix(3)) { trace in
                                    CompletionTraceRow(trace: trace)
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            ForEach(Array(["music.note", "sparkles", "music.quarternote.3", "bolt.fill"].enumerated()), id: \.offset) { index, symbol in
                                Image(systemName: symbol)
                                    .font(.subheadline.weight(.black))
                                    .foregroundStyle(index == 1 ? AppTheme.ivory : AppTheme.yellow)
                                    .rotationEffect(.degrees(reduceMotion ? 0 : (index.isMultiple(of: 2) ? -10 : 9)))
                            }
                            Text("TASK COMPLETE")
                                .font(.caption.weight(.black))
                                .tracking(1.4)
                                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)

                    CompletionPanelShape()
                        .stroke(AppTheme.ivory, lineWidth: 4)

                    CompletionPanelShape()
                        .stroke(AppTheme.black, lineWidth: 8)
                        .offset(x: reduceMotion ? 0 : -2, y: reduceMotion ? 0 : -2)
                }
                .frame(width: width, height: 294)
                .rotationEffect(.degrees(reduceMotion ? 0 : (isPresented ? -1.4 : -8)))
                .scaleEffect(reduceMotion ? 1 : (isPresented ? 1 : 0.74))
                .offset(y: reduceMotion ? 0 : (isPresented ? 0 : 24))
                .shadow(color: AppTheme.red.opacity(reduceMotion ? 0.18 : 0.52), radius: 0, x: reduceMotion ? 3 : 10, y: reduceMotion ? 3 : 10)
                .shadow(color: .black.opacity(0.42), radius: reduceMotion ? 8 : 18, y: reduceMotion ? 4 : 10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            guard !reduceMotion else {
                isPresented = true
                return
            }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.64)) {
                isPresented = true
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("任务完成，\(feedback.taskTitle)，获得 \(feedback.award.xp) XP，\(feedback.award.coins) 分")
    }

    private var clearTape: some View {
        VStack(alignment: .leading, spacing: -2) {
            Text("CLEAR!")
                .font(.system(size: 37, weight: .black, design: .rounded))
                .kerning(-2)
            Rectangle()
                .fill(AppTheme.black)
                .frame(width: 126, height: 5)
        }
        .foregroundStyle(AppTheme.black)
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .background(AppTheme.yellow)
        .clipShape(SlantedCapsuleShape(slant: 16))
        .overlay {
            SlantedCapsuleShape(slant: 16)
                .stroke(AppTheme.black, lineWidth: 3)
        }
        .rotationEffect(.degrees(reduceMotion ? 0 : (isPresented ? -5 : -12)))
    }

    private var rewardStamp: some View {
        VStack(alignment: .trailing, spacing: 5) {
            Text("REWARD")
                .font(.caption2.weight(.black))
                .tracking(2)
                .foregroundStyle(AppTheme.ivory)
            CompletionRewardBadge(icon: "bolt.fill", text: "+\(feedback.award.xp) XP", color: AppTheme.yellow)
            CompletionRewardBadge(icon: "star.fill", text: "+\(feedback.award.coins) 分", color: AppTheme.ivory)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(AppTheme.red)
        .clipShape(SlantedCapsuleShape(slant: -13))
        .overlay {
            SlantedCapsuleShape(slant: -13)
                .stroke(AppTheme.ivory, lineWidth: 3)
        }
        .rotationEffect(.degrees(reduceMotion ? 0 : (isPresented ? 3 : 10)))
    }

    private var completionSpeedLines: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                Capsule()
                    .fill(index.isMultiple(of: 3) ? AppTheme.red : AppTheme.ivory)
                    .frame(width: index.isMultiple(of: 3) ? 6 : 3, height: CGFloat(70 + (index % 4) * 22))
                    .rotationEffect(.degrees(Double(index) * 30 + 8))
                    .offset(x: cos(CGFloat(index) * .pi / 6) * 148, y: sin(CGFloat(index) * .pi / 6) * 148)
            }
        }
    }
}

private struct CompletionTraceRow: View {
    let trace: CompletionTrace

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: trace.icon)
                .font(.caption.weight(.black))
                .foregroundStyle(AppTheme.black)
                .frame(width: 24, height: 22)
                .background(trace.color, in: SlantedCapsuleShape(slant: 5))
            Text(trace.title)
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(width: 104, alignment: .leading)
            Text(trace.detail)
                .font(.caption2.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.70))
                .lineLimit(1)
                .minimumScaleFactor(0.58)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(AppTheme.ivory.opacity(0.08), in: SlantedCapsuleShape(slant: -8))
        .overlay {
            SlantedCapsuleShape(slant: -8)
                .stroke(AppTheme.ivory.opacity(0.13), lineWidth: 1)
        }
    }
}

private struct CompletionRewardBadge: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        Label(text, systemImage: icon)
            .font(.caption.weight(.black))
            .monospacedDigit()
            .foregroundStyle(AppTheme.black)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(color)
            .clipShape(SlantedCapsuleShape(slant: 7))
            .overlay {
                SlantedCapsuleShape(slant: 7)
                    .stroke(AppTheme.black.opacity(0.18), lineWidth: 1.2)
            }
    }
}

private struct CompletionStatBadge: View {
    let gain: DimensionGain

    var body: some View {
        Label("+\(gain.points)", systemImage: gain.dimension.symbolName)
            .font(.caption.weight(.black))
            .foregroundStyle(AppTheme.black)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(gain.dimension.color.opacity(0.94))
            .clipShape(SlantedCapsuleShape(slant: 8))
            .overlay {
                SlantedCapsuleShape(slant: 8)
                    .stroke(AppTheme.ivory, lineWidth: 2)
            }
    }
}

private struct CompletionMoreBadge: View {
    let count: Int

    var body: some View {
        Text("+\(count) MORE")
            .font(.caption.weight(.black))
            .foregroundStyle(AppTheme.ivory)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(AppTheme.red)
            .clipShape(SlantedCapsuleShape(slant: 8))
            .overlay {
                SlantedCapsuleShape(slant: 8)
                    .stroke(AppTheme.ivory, lineWidth: 2)
            }
    }
}

private struct CompletionPanelShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 24, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - 10, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + 28))
        path.addLine(to: CGPoint(x: rect.maxX - 26, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + 8, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - 34))
        path.addLine(to: CGPoint(x: rect.minX + 24, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

private struct SlantedCapsuleShape: Shape {
    var slant: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + max(0, slant), y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - max(0, -slant), y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct ProgressTimelineView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let day: Date

    var body: some View {
        let events = displayedEvents
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        BattleLogHeader(day: day) {
                            dismiss()
                        }
                        ProgressTimelineSummary(events: events)
                        if events.isEmpty {
                            emptyTimeline
                        } else {
                            ForEach(events) { event in
                                ProgressTimelineCard(event: event)
                            }
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 28)
                }
            }
            .navigationBarHidden(true)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }

    private var displayedEvents: [PointHistoryEvent] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-progress-log-sample") {
            return PointHistoryEvent.battleLogDebugSamples
        }
        #endif
        return store.pointEvents(on: day)
    }

    private var emptyTimeline: some View {
        ZStack(alignment: .leading) {
            TimelineTicketShape(slant: -18)
                .fill(AppTheme.black)
                .offset(x: 5, y: 5)
                .opacity(0.88)
            TimelineTicketShape(slant: -18)
                .fill(AppTheme.ivory)
                .overlay {
                    TimelineTicketShape(slant: -18)
                        .stroke(AppTheme.black, lineWidth: 3)
                }
            VStack(alignment: .leading, spacing: 8) {
                Text("NO LOGS")
                    .font(.caption.monospaced().weight(.black))
                    .tracking(1.5)
                    .foregroundStyle(AppTheme.ivory)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(AppTheme.red, in: SlantedCapsuleShape(slant: 7))
                    .rotationEffect(.degrees(-2))
                Text("还没有完成记录")
                    .font(.headline.weight(.black))
                Text("完成任务后，这里会按时间显示做了什么、获得多少积分和五维点数。")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.black.opacity(0.64))
            }
            .foregroundStyle(AppTheme.black)
            .padding(16)
        }
        .padding(.bottom, 5)
    }
}

private struct BattleLogHeader: View {
    let day: Date
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionBanner(title: "BATTLE LOG", color: AppTheme.red)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("当前进展")
                            .font(.system(size: 42, weight: .black, design: .rounded))
                            .foregroundStyle(AppTheme.ivory)
                        Text(day.formatted(.dateTime.month().day().weekday(.wide)))
                            .font(.caption.monospacedDigit().weight(.black))
                            .foregroundStyle(AppTheme.black)
                            .lineLimit(1)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(AppTheme.yellow, in: SlantedCapsuleShape(slant: 7))
                            .rotationEffect(.degrees(-3))
                    }
                }

                Spacer()

                Button(action: close) {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark")
                        Text("CLOSE")
                    }
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(AppTheme.panel, in: SlantedCapsuleShape(slant: -8))
                    .overlay {
                        SlantedCapsuleShape(slant: -8)
                            .stroke(AppTheme.ivory.opacity(0.82), lineWidth: 2)
                    }
                }
                .buttonStyle(.plain)
            }

            Text("按完成时间追踪今天做了什么、获得多少 XP / 积分，以及推进了哪些五维。")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ProgressTimelineSummary: View {
    let events: [PointHistoryEvent]

    private var totalCoins: Int { events.reduce(0) { $0 + $1.coins } }
    private var totalXP: Int { events.reduce(0) { $0 + $1.xp } }

    var body: some View {
        HStack(spacing: 10) {
            ProgressTimelineSummaryChip(title: "LOGS", value: "\(events.count)", color: AppTheme.red)
            ProgressTimelineSummaryChip(title: "XP", value: "+\(totalXP)", color: AppTheme.yellow)
            ProgressTimelineSummaryChip(title: "积分", value: "+\(totalCoins)", color: AppTheme.teal)
        }
        .padding(14)
        .background(AppTheme.panel.opacity(0.92))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18))
        .overlay(alignment: .topTrailing) {
            Text("BATTLE LOG")
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle(AppTheme.red.opacity(0.28))
                .rotationEffect(.degrees(8))
                .padding(10)
        }
    }
}

private struct ProgressTimelineSummaryChip: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle(AppTheme.black.opacity(0.55))
            Text(value)
                .font(.headline.monospacedDigit().weight(.black))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(AppTheme.ivory)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 12, bottomTrailingRadius: 2, topTrailingRadius: 12))
    }
}

private struct ProgressTimelineCard: View {
    let event: PointHistoryEvent

    var body: some View {
        ZStack(alignment: .leading) {
            TimelineTicketShape(slant: -18)
                .fill(AppTheme.black)
                .offset(x: 5, y: 5)
                .opacity(0.9)

            TimelineTicketShape(slant: -18)
                .fill(AppTheme.ivory)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(AppTheme.red)
                        .frame(width: 13)
                        .padding(.vertical, 10)
                }
                .overlay {
                    TimelineTicketShape(slant: -18)
                        .stroke(AppTheme.black, lineWidth: 3)
                }

            HStack(alignment: .top, spacing: 13) {
                VStack(spacing: 4) {
                    Text(event.occurredAt.formatted(date: .omitted, time: .shortened))
                        .font(.headline.monospacedDigit().weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(AppTheme.red, in: SlantedCapsuleShape(slant: 8))
                        .rotationEffect(.degrees(-3))
                    Text("CLEAR")
                        .font(.caption2.monospaced().weight(.black))
                        .tracking(1)
                        .foregroundStyle(AppTheme.red)
                }
                .frame(width: 76, alignment: .leading)

                VStack(alignment: .leading, spacing: 9) {
                    Text(event.taskTitle)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.black)
                        .lineLimit(2)
                        .minimumScaleFactor(0.86)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 6)], alignment: .leading, spacing: 6) {
                        ProgressTimelineBadge(
                            icon: "bolt.fill",
                            text: "+\(event.xp) XP",
                            color: AppTheme.red
                        )
                        ProgressTimelineBadge(
                            icon: "star.fill",
                            text: "+\(event.coins) 分",
                            color: AppTheme.yellow
                        )
                        ForEach(event.dimensionGains) { gain in
                            ProgressTimelineBadge(
                                icon: gain.dimension.symbolName,
                                text: "\(gain.dimension.displayName)+\(gain.points)",
                                color: gain.dimension.color
                            )
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.leading, 20)
            .padding(.trailing, 12)
            .padding(.vertical, 15)
        }
        .padding(.bottom, 5)
        .overlay(alignment: .topTrailing) {
            Text("LOG")
                .font(.caption2.monospaced().weight(.black))
                .tracking(1.8)
                .foregroundStyle(AppTheme.red.opacity(0.22))
                .rotationEffect(.degrees(8))
                .padding(.top, 10)
                .padding(.trailing, 18)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TimelineTicketShape: Shape {
    var slant: CGFloat = -18

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let forward = max(0, slant)
        let backward = max(0, -slant)
        path.move(to: CGPoint(x: rect.minX + forward, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - backward, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct ProgressTimelineBadge: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        Label(text, systemImage: icon)
            .font(.caption2.weight(.black))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }
}

#if DEBUG
private extension PointHistoryEvent {
    static var battleLogDebugSamples: [PointHistoryEvent] {
        let now = Date()
        return [
            PointHistoryEvent(
                id: UUID(uuidString: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1") ?? UUID(),
                taskID: UUID(uuidString: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaab1") ?? UUID(),
                taskTitle: "完成今日清单的核心交互",
                coins: 18,
                xp: 24,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 2),
                    DimensionGain(dimension: .work, points: 3)
                ],
                occurredAt: now.addingTimeInterval(-720)
            ),
            PointHistoryEvent(
                id: UUID(uuidString: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2") ?? UUID(),
                taskID: UUID(uuidString: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaab2") ?? UUID(),
                taskTitle: "跑步 30 分钟",
                coins: 9,
                xp: 16,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 1),
                    DimensionGain(dimension: .fitness, points: 3),
                    DimensionGain(dimension: .life, points: 1)
                ],
                occurredAt: now.addingTimeInterval(-3_600)
            ),
            PointHistoryEvent(
                id: UUID(uuidString: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3") ?? UUID(),
                taskID: UUID(uuidString: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaab3") ?? UUID(),
                taskTitle: "整理明天要交付的资料",
                coins: 12,
                xp: 18,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 2),
                    DimensionGain(dimension: .knowledge, points: 1),
                    DimensionGain(dimension: .work, points: 2)
                ],
                occurredAt: now.addingTimeInterval(-6_900)
            )
        ]
    }
}
#endif

private struct DailyRecordsView: View {
    @EnvironmentObject private var store: AppStore
    @Binding var editingTask: TodoTask?
    @State private var selectedDay = Date.now
    @State private var quickTask = ""
    @State private var isSummaryExpanded = false
    @State private var isTasksExpanded = true
    @State private var isShowingTimeline = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                p5Header
                compactCalendar
                compactDayPanel
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 110)
        }
        .sheet(isPresented: $isShowingTimeline) {
            ProgressTimelineView(day: selectedDay)
                .environmentObject(store)
        }
    }

    private var p5Header: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: -3) {
                Text(selectedDay.formatted(.dateTime.year()))
                    .font(.caption.monospacedDigit().weight(.black))
                    .foregroundStyle(AppTheme.ivory.opacity(0.8))
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Calendar.current.component(.month, from: selectedDay))")
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.ivory)
                    Text("月")
                        .font(.title3.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(AppTheme.red)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 4, bottomTrailingRadius: 22, topTrailingRadius: 2))
            .rotationEffect(.degrees(-1.5))

            VStack(alignment: .leading, spacing: 3) {
                Text(selectedDay.formatted(.dateTime.weekday(.wide)))
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.yellow)
                Text(selectedDay.formatted(.dateTime.month().day()))
                    .font(.title2.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
            }
            Spacer()
            HStack(spacing: 8) {
                Button { shiftMonth(-1) } label: {
                    Image(systemName: "chevron.left")
                }
                Button { shiftMonth(1) } label: {
                    Image(systemName: "chevron.right")
                }
            }
            .font(.headline.weight(.black))
            .foregroundStyle(AppTheme.ivory)
        }
    }

    private var compactCalendar: some View {
        let cells = calendarCellsInCurrentMonth(containing: selectedDay)
        return VStack(spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 8) {
                ForEach(["日", "一", "二", "三", "四", "五", "六"], id: \.self) { text in
                    Text(text)
                        .font(.caption.weight(.black))
                        .foregroundStyle(text == "日" ? AppTheme.red : (text == "六" ? AppTheme.blue : AppTheme.black.opacity(0.7)))
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        P5DateCell(
                            day: day,
                            isSelected: Calendar.current.isDate(day, inSameDayAs: selectedDay),
                            isToday: Calendar.current.isDateInToday(day),
                            taskCount: store.tasks(on: day).count
                        ) {
                            selectedDay = day
                        }
                    } else {
                        Color.clear
                            .frame(maxWidth: .infinity, minHeight: 38)
                    }
                }
            }
            .padding(10)
            .background(AppTheme.ivory)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 18, bottomTrailingRadius: 3, topTrailingRadius: 18))
            .overlay(alignment: .bottomTrailing) {
                Text("CALENDAR")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppTheme.black.opacity(0.16))
                    .rotationEffect(.degrees(-8))
                    .padding(10)
            }
        }
    }

    private var compactDayPanel: some View {
        let review = store.dailyReview(for: selectedDay)
        let tasks = store.tasks(on: selectedDay)

        return VStack(alignment: .leading, spacing: 10) {
            Button {
                isShowingTimeline = true
            } label: {
                HStack(spacing: 12) {
                    Text("\(Calendar.current.component(.day, from: selectedDay))")
                        .font(.system(size: 44, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.red)
                        .frame(width: 58, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("当天概述")
                            .font(.headline.weight(.black))
                        Text("完成 \(review.completedCount)/\(review.totalCount) · 点击看时间线")
                            .font(.caption.weight(.black))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.black))
                }
                .foregroundStyle(AppTheme.black)
            }
            .buttonStyle(.plain)

            DisclosureGroup(isExpanded: $isSummaryExpanded) {
                Text(review.summary)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            } label: {
                Label("概述文本", systemImage: "text.quote")
                    .font(.caption.weight(.black))
            }

            Divider().overlay(AppTheme.black.opacity(0.18))

            DisclosureGroup(isExpanded: $isTasksExpanded) {
                VStack(spacing: 8) {
                    compactAddTask

                    if tasks.isEmpty {
                        Text("这天还没有任务。可以打字快速加一条。")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 4)
                    } else {
                        ForEach(tasks) { task in
                            CompactRecordTaskRow(task: task) {
                                editingTask = task
                            }
                        }
                    }
                }
                .padding(.top, 6)
            } label: {
                Label("当天任务", systemImage: "checklist")
                    .font(.headline.weight(.black))
            }
        }
        .foregroundStyle(AppTheme.black)
        .padding(14)
        .background(AppTheme.ivory)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 18, bottomTrailingRadius: 3, topTrailingRadius: 18))
        .overlay(alignment: .topTrailing) {
            Text("DAILY LOG")
                .font(.caption2.weight(.black))
                .foregroundStyle(AppTheme.red.opacity(0.18))
                .rotationEffect(.degrees(8))
                .padding(12)
        }
    }

    private var compactAddTask: some View {
        HStack(spacing: 8) {
            TextField("给这天加一条任务", text: $quickTask)
                .font(.subheadline.weight(.bold))
                .textFieldStyle(.plain)
                .submitLabel(.done)
                .onSubmit(addTaskForSelectedDay)

            Button(action: addTaskForSelectedDay) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppTheme.red)
            }
            .disabled(quickTask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(AppTheme.black.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func shiftMonth(_ value: Int) {
        selectedDay = Calendar.current.date(byAdding: .month, value: value, to: selectedDay) ?? selectedDay
    }

    private func addTaskForSelectedDay() {
        store.addTask(title: quickTask, scheduledDay: selectedDay)
        quickTask = ""
    }

    private func calendarCellsInCurrentMonth(containing date: Date) -> [Date?] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .month, for: date),
              let range = calendar.range(of: .day, in: .month, for: date) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: interval.start)
        let leadingEmptyCount = max(0, firstWeekday - 1)
        let days: [Date?] = range.compactMap { day in
            calendar.date(byAdding: .day, value: day - 1, to: interval.start)
        }
        let totalCount = leadingEmptyCount + days.count
        let trailingEmptyCount = (7 - (totalCount % 7)) % 7
        return Array(repeating: nil, count: leadingEmptyCount)
            + days
            + Array(repeating: nil, count: trailingEmptyCount)
        }
}

private struct P5DateCell: View {
    let day: Date
    let isSelected: Bool
    let isToday: Bool
    let taskCount: Int
    let action: () -> Void

    private var weekday: Int {
        Calendar.current.component(.weekday, from: day)
    }

    private var dayColor: Color {
        switch weekday {
        case 1: AppTheme.red
        case 7: AppTheme.blue
        default: AppTheme.black
        }
    }

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 1) {
                    Text("\(Calendar.current.component(.day, from: day))")
                        .font(.system(size: isSelected ? 27 : 17, weight: .black, design: .rounded))
                    if taskCount > 0 {
                        Text("\(taskCount)")
                            .font(.caption2.monospacedDigit().weight(.black))
                            .foregroundStyle((isSelected || isToday) ? AppTheme.black : dayColor)
                    } else {
                        Circle()
                            .fill(Color.black.opacity(0.16))
                            .frame(width: 3, height: 3)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: isSelected ? 52 : 38)
                .foregroundStyle((isSelected || isToday) ? AppTheme.black : dayColor)
                .background((isSelected || isToday) ? AppTheme.red : AppTheme.ivory)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 10, bottomTrailingRadius: 2, topTrailingRadius: 10))
                .overlay {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 9)
                            .stroke(AppTheme.black, lineWidth: 2)
                            .rotationEffect(.degrees(-2))
                    }
                }

                if isToday {
                    Text("TODAY")
                        .font(.system(size: isSelected ? 10 : 8, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.black)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .frame(width: isSelected ? 46 : 38, height: isSelected ? 17 : 14)
                        .background(AppTheme.yellow)
                        .rotationEffect(.degrees(-13))
                        .offset(x: 8, y: -5)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct CompactRecordTaskRow: View {
    let task: TodoTask
    let edit: () -> Void

    var body: some View {
        Button(action: edit) {
            HStack(spacing: 9) {
                Image(systemName: task.status == .completed ? "checkmark.circle.fill" : "circle")
                    .font(.headline.weight(.black))
                    .foregroundStyle(task.status == .completed ? AppTheme.teal : AppTheme.black)
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.title)
                        .font(.subheadline.weight(.black))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        if let start = task.plannedStart {
                            Text(start.formatted(date: .omitted, time: .shortened))
                        }
                        Text("\(task.estimatedMinutes) 分")
                        Text(task.priority.displayName)
                    }
                    .font(.caption2.weight(.black))
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "pencil")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.red)
            }
            .foregroundStyle(AppTheme.black)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(AppTheme.black.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 11))
        }
        .buttonStyle(.plain)
    }
}

private struct TaskIconBadge: View {
    let icon: String
    let color: Color
    let accessibilityText: String

    var body: some View {
        Image(systemName: icon)
            .font(.caption.weight(.black))
            .frame(width: 34, height: 24)
            .foregroundStyle(color)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
            .accessibilityLabel(accessibilityText)
    }
}

private struct MetricMini: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.black))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
