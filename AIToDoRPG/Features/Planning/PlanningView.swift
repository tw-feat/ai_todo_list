import SwiftUI

struct PlanningView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var goalPendingDeletion: MajorGoal?
    @State private var goalPendingBreakdown: MajorGoal?
    @State private var goalPendingImport: MajorGoal?
    @State private var milestonePendingCancel: MilestoneToggleRequest?
    @State private var milestonePendingDeletion: MilestoneDeleteRequest?
    @State private var isShowingHistory = false
    @State private var isShowingGoalEditor = false
    @State private var editingGoal: MajorGoal?
    @State private var addingMilestoneToGoal: MajorGoal?
    @State private var editingMilestone: MilestoneEditRequest?
    @State private var expandedSubtaskGoalIDs: Set<UUID> = []
    @State private var missionClearFeedback: MissionClearFeedback?
    #if DEBUG
    @State private var didDebugOpenHistory = false
    @State private var didDebugOpenGoalEditor = false
    @State private var didDebugOpenImport = false
    @State private var didDebugOpenMilestoneCreate = false
    @State private var didDebugOpenMilestoneEdit = false
    #endif

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                VStack(spacing: 0) {
                    planningHeader
                    planningContent
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                if let feedback = displayedMissionClearFeedback {
                    MissionClearBurstView(feedback: feedback)
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                        .zIndex(10)
                        .task {
                            guard missionClearFeedback != nil else { return }
                            try? await Task.sleep(for: .milliseconds(1_900))
                            withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.34, dampingFraction: 0.78)) {
                                missionClearFeedback = nil
                                store.isCinematicOverlayPresented = false
                            }
                        }
                }
            }
            .navigationBarHidden(true)
            .alert("删除大事件？", isPresented: deleteAlertBinding) {
                Button("删除", role: .destructive) {
                    if let goal = goalPendingDeletion {
                        store.deleteMajorGoal(goal.id)
                    }
                    goalPendingDeletion = nil
                }
                Button("取消", role: .cancel) { goalPendingDeletion = nil }
            } message: {
                Text("这个大事件会从列表移除；已经加入日常的任务会保留。")
            }
            .alert("重新拆解？", isPresented: breakdownAlertBinding) {
                Button("重新拆解", role: .destructive) {
                    if let goal = goalPendingBreakdown {
                        store.breakdownMajorGoal(goal.id)
                    }
                    goalPendingBreakdown = nil
                }
                Button("取消", role: .cancel) { goalPendingBreakdown = nil }
            } message: {
                Text("重新拆解会清空这个大事件已有子任务的完成情况。")
            }
            .alert("取消子任务完成？", isPresented: cancelMilestoneAlertBinding) {
                Button("取消完成并解除关联", role: .destructive) {
                    if let request = milestonePendingCancel {
                        store.cancelMilestoneCompletion(
                            goalID: request.goalID,
                            milestoneID: request.milestoneID,
                            unlinkRelatedTasks: true
                        )
                    }
                    milestonePendingCancel = nil
                }
                Button("保持不变", role: .cancel) { milestonePendingCancel = nil }
            } message: {
                Text("关联任务仍会保持完成，积分和五维照常统计；这里只会移除它们和该子任务的关联。之后可以在任务编辑页重新关联，重新同步进度。")
            }
            .alert("删除子任务？", isPresented: deleteMilestoneAlertBinding) {
                Button("删除", role: .destructive) {
                    if let request = milestonePendingDeletion {
                        store.deleteMilestone(goalID: request.goalID, milestoneID: request.milestoneID)
                    }
                    milestonePendingDeletion = nil
                }
                Button("取消", role: .cancel) { milestonePendingDeletion = nil }
            } message: {
                if let request = milestonePendingDeletion {
                    Text("会删除「\(request.title)」和它的进度记录；已经生成的日常任务会保留，但会解除与这个子任务的关联。")
                } else {
                    Text("会删除这个子任务和它的进度记录。")
                }
            }
            .sheet(isPresented: $isShowingHistory) {
                MajorGoalHistoryView()
                    .environmentObject(store)
            }
            .sheet(item: $goalPendingImport) { goal in
                ImportMilestonesView(goal: goal)
                    .environmentObject(store)
            }
            .sheet(isPresented: $isShowingGoalEditor) {
                MajorGoalEditorView()
                    .environmentObject(store)
            }
            .sheet(item: $editingGoal) { goal in
                MajorGoalEditorView(goal: goal)
                    .environmentObject(store)
            }
            .sheet(item: $addingMilestoneToGoal) { goal in
                MilestoneCreateView(goal: goal)
                    .environmentObject(store)
            }
            .sheet(item: $editingMilestone) { request in
                MilestoneEditorView(request: request)
                    .environmentObject(store)
            }
            #if DEBUG
            .task {
                openDebugHistoryIfRequested()
                openDebugGoalEditorIfRequested()
                openDebugImportIfRequested()
                openDebugMilestoneCreateIfRequested()
                openDebugMilestoneEditIfRequested()
            }
            #endif
        }
    }

    private var planningHeader: some View {
        HStack(alignment: .bottom, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                SectionBanner(title: "MISSION BOARD")
                Text("大事件")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.ivory)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                Text("\(store.activeMajorGoals.count) ACTIVE · \(store.completedMajorGoals.count) LOG · 日常联动")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.ivory.opacity(0.66))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Spacer(minLength: 4)

            VStack(spacing: 8) {
                Button {
                    isShowingGoalEditor = true
                } label: {
                    PlanningHeaderButton(title: "NEW", icon: "plus")
                }
                .buttonStyle(.plain)

                Button {
                    isShowingHistory = true
                } label: {
                    PlanningHeaderButton(title: "LOG", icon: "clock.arrow.circlepath")
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var planningContent: some View {
        if store.activeMajorGoals.isEmpty {
            emptyState
        } else {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(Array(store.activeMajorGoals.enumerated()), id: \.element.id) { index, goal in
                        goalCard(goal, number: index + 1)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 4)
                .padding(.bottom, 116)
            }
        }
    }

    private var deleteAlertBinding: Binding<Bool> {
        Binding(get: { goalPendingDeletion != nil }, set: { if !$0 { goalPendingDeletion = nil } })
    }

    private var breakdownAlertBinding: Binding<Bool> {
        Binding(get: { goalPendingBreakdown != nil }, set: { if !$0 { goalPendingBreakdown = nil } })
    }

    private var cancelMilestoneAlertBinding: Binding<Bool> {
        Binding(get: { milestonePendingCancel != nil }, set: { if !$0 { milestonePendingCancel = nil } })
    }

    private var deleteMilestoneAlertBinding: Binding<Bool> {
        Binding(get: { milestonePendingDeletion != nil }, set: { if !$0 { milestonePendingDeletion = nil } })
    }

    #if DEBUG
    private func openDebugHistoryIfRequested() {
        guard !didDebugOpenHistory else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-major-goal-history") else { return }
        didDebugOpenHistory = true
        isShowingHistory = true
    }

    private func openDebugGoalEditorIfRequested() {
        guard !didDebugOpenGoalEditor else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-major-goal-editor") else { return }
        didDebugOpenGoalEditor = true
        isShowingGoalEditor = true
    }

    private func openDebugImportIfRequested() {
        guard !didDebugOpenImport else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-import") else { return }
        didDebugOpenImport = true
        goalPendingImport = store.activeMajorGoals.first ?? debugMilestoneGoal
    }

    private func openDebugMilestoneCreateIfRequested() {
        guard !didDebugOpenMilestoneCreate else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-milestone-create") else { return }
        didDebugOpenMilestoneCreate = true
        addingMilestoneToGoal = debugMilestoneGoal
    }

    private func openDebugMilestoneEditIfRequested() {
        guard !didDebugOpenMilestoneEdit else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-milestone-edit") else { return }
        didDebugOpenMilestoneEdit = true
        editingMilestone = MilestoneEditRequest(goalID: debugMilestoneGoal.id, milestone: debugSampleMilestone)
    }

    private var debugMilestoneGoal: MajorGoal {
        MajorGoal(
            id: UUID(uuidString: "44444444-4444-4444-8444-444444444444") ?? UUID(),
            title: "建立稳定运动习惯",
            progress: 0.35,
            nextAction: "完成一次 30 分钟训练",
            milestones: [debugSampleMilestone]
        )
    }

    private var debugSampleMilestone: GoalMilestone {
        GoalMilestone(
            id: UUID(uuidString: "55555555-5555-4555-8555-555555555555") ?? UUID(),
            title: "每周至少 3 次训练",
            isCompleted: false,
            targetCount: 12,
            currentCount: 4,
            progressEvents: [
                MilestoneProgressEvent(title: "完成 30 分钟训练", occurredAt: .now.addingTimeInterval(-3_600))
            ]
        )
    }
    #endif

    private var displayedMissionClearFeedback: MissionClearFeedback? {
        if let missionClearFeedback {
            return missionClearFeedback
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-mission-clear-burst") {
            return MissionClearFeedback(
                title: "完成 App 第一版",
                completedCount: 3,
                totalCount: 3,
                completedAt: .now
            )
        }
        #endif
        return nil
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "flag.slash.fill")
                .font(.system(size: 44, weight: .black))
                .foregroundStyle(AppTheme.red)
            Text("还没有大事件")
                .font(.title2.weight(.black))
            Text("完成的大事件会进入历史；新的长期目标之后可以从 AI 或手动创建。")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Button {
                isShowingGoalEditor = true
            } label: {
                Label("新增大事件", systemImage: "plus.circle.fill")
                    .font(.headline.weight(.black))
            }
            .buttonStyle(SlashButtonStyle())
            .padding(.top, 6)
        }
        .foregroundStyle(AppTheme.ivory)
        .multilineTextAlignment(.center)
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func goalCard(_ goal: MajorGoal, number: Int) -> some View {
        let milestones = goal.milestones ?? []
        let pendingMilestones = milestones.filter { !isMilestoneCompleted($0) }
        let sortedMilestones = milestones.sorted { lhs, rhs in
            if isMilestoneCompleted(lhs) == isMilestoneCompleted(rhs) {
                return lhs.title < rhs.title
            }
            return !isMilestoneCompleted(lhs) && isMilestoneCompleted(rhs)
        }
        let isSubtasksExpanded = expandedSubtaskGoalIDs.contains(goal.id)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    MajorGoalSlantShape(slant: 14)
                        .fill(number.isMultiple(of: 2) ? AppTheme.teal : AppTheme.red)
                        .shadow(color: AppTheme.black.opacity(0.25), radius: 0, x: 4, y: 4)
                    Text(String(format: "%02d", number))
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.ivory)
                        .monospacedDigit()
                }
                .frame(width: 82, height: 66)
                .rotationEffect(.degrees(-2))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text("MISSION")
                            .font(.caption2.monospaced().weight(.black))
                            .tracking(1.2)
                            .foregroundStyle(AppTheme.yellow)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(AppTheme.black)
                            .clipShape(MajorGoalSlantShape(slant: 8))
                        Text("\(Int(goal.progress * 100))%")
                            .font(.caption.monospacedDigit().weight(.black))
                            .foregroundStyle(AppTheme.ivory)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(AppTheme.black)
                            .clipShape(MajorGoalSlantShape(slant: -8))
                    }
                    Text(goal.title)
                        .font(.title2.weight(.black))
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                    HStack(spacing: 6) {
                        Text("NEXT")
                            .font(.caption2.monospaced().weight(.black))
                            .foregroundStyle(AppTheme.red)
                        Text(goal.nextAction.isEmpty ? "还没设定" : goal.nextAction)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                VStack(spacing: 8) {
                    Button {
                        editingGoal = goal
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppTheme.black)
                            .padding(8)
                            .background(AppTheme.black.opacity(0.08), in: Circle())
                    }
                    .buttonStyle(.plain)
                    Button {
                        goalPendingDeletion = goal
                    } label: {
                        Image(systemName: "trash.fill")
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppTheme.red)
                            .padding(8)
                            .background(AppTheme.red.opacity(0.1), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            ProgressView(value: goal.progress)
                .tint(number.isMultiple(of: 2) ? AppTheme.teal : AppTheme.red)

            VStack(alignment: .leading, spacing: 10) {
                Button {
                    withAnimation(.snappy) {
                        toggle(goal.id, in: &expandedSubtaskGoalIDs)
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isSubtasksExpanded ? "chevron.down.circle.fill" : "chevron.right.circle.fill")
                            .font(.headline.weight(.black))
                            .foregroundStyle(isSubtasksExpanded ? AppTheme.red : AppTheme.black)
                        Text("子任务")
                            .font(.headline.weight(.black))
                        if !milestones.isEmpty {
                            Text("\(pendingMilestones.count) 未完成")
                                .font(.caption.weight(.black))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isSubtasksExpanded {
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            addingMilestoneToGoal = goal
                        } label: {
                            Label("新增子任务", systemImage: "plus.circle.fill")
                                .font(.subheadline.weight(.black))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.red)

                        if milestones.isEmpty {
                            Text("还没有子任务，可以新增一条，或点击下方“拆解”生成。")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(sortedMilestones) { milestone in
                                milestoneRow(goal: goal, milestone: milestone)
                                    .opacity(isMilestoneCompleted(milestone) ? 0.78 : 1)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
            }

            HStack(spacing: 10) {
                Button {
                    goalPendingImport = goal
                } label: {
                    Label("加入日常", systemImage: "plus.circle.fill")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(MajorGoalActionButtonStyle(color: AppTheme.red, foreground: AppTheme.ivory))

                Button {
                    goalPendingBreakdown = goal
                } label: {
                    Label("拆解", systemImage: "list.bullet.indent")
                        .font(.headline.weight(.black))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(MajorGoalActionButtonStyle(
                    color: AppTheme.black.opacity(0.12),
                    foreground: AppTheme.black,
                    stroke: AppTheme.black.opacity(0.16)
                ))
            }
            .padding(.top, 2)
        }
        .foregroundStyle(AppTheme.black)
        .padding(18)
        .background(AppTheme.ivory)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18))
        .overlay(alignment: .topTrailing) {
            Text("ONGOING")
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle((number.isMultiple(of: 2) ? AppTheme.teal : AppTheme.red).opacity(0.24))
                .rotationEffect(.degrees(8))
                .padding(.top, 10)
                .padding(.trailing, 74)
        }
    }

    private func toggle(_ goalID: UUID, in set: inout Set<UUID>) {
        if set.contains(goalID) {
            set.remove(goalID)
        } else {
            set.insert(goalID)
        }
    }

    private func isMilestoneCompleted(_ milestone: GoalMilestone) -> Bool {
        let target = max(1, milestone.targetCount ?? 1)
        let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
        return current >= target
    }

    private func milestoneRow(goal: MajorGoal, milestone: GoalMilestone) -> some View {
        let target = max(1, milestone.targetCount ?? 1)
        let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Button {
                    if current >= target {
                        if store.milestoneHasLinkedTaskProgress(goalID: goal.id, milestoneID: milestone.id) {
                            milestonePendingCancel = MilestoneToggleRequest(goalID: goal.id, milestoneID: milestone.id)
                        } else {
                            store.cancelMilestoneCompletion(goalID: goal.id, milestoneID: milestone.id)
                        }
                    } else {
                        let wasArchived = goal.isArchived == true
                        store.completeMilestone(goalID: goal.id, milestoneID: milestone.id)
                        if !wasArchived,
                           let completedGoal = store.completedMajorGoals.first(where: { $0.id == goal.id }),
                           completedGoal.isArchived == true {
                            let milestones = completedGoal.milestones ?? []
                            missionClearFeedback = MissionClearFeedback(
                                title: completedGoal.title,
                                completedCount: milestones.filter(isMilestoneCompleted).count,
                                totalCount: max(1, milestones.count),
                                completedAt: completedGoal.completedAt ?? .now
                            )
                            store.isCinematicOverlayPresented = true
                        }
                    }
                } label: {
                    Image(systemName: current >= target ? "checkmark.circle.fill" : "circle")
                        .font(.title3.weight(.black))
                        .foregroundStyle(current >= target ? AppTheme.teal : AppTheme.black)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 5) {
                    Text(milestone.title)
                        .font(.subheadline.weight(.black))
                    if target > 1 {
                        ProgressView(value: Double(current), total: Double(target))
                            .tint(AppTheme.teal)
                        Text("\(current)/\(target)")
                            .font(.caption.monospacedDigit().weight(.black))
                            .foregroundStyle(.secondary)
                    }
                    if let events = milestone.progressEvents, !events.isEmpty {
                        ForEach(events.suffix(3)) { event in
                            Text("\(event.occurredAt.formatted(date: .omitted, time: .shortened)) · \(event.title)")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
                HStack(spacing: 14) {
                    Button {
                        editingMilestone = MilestoneEditRequest(goalID: goal.id, milestone: milestone)
                    } label: {
                        Image(systemName: "pencil")
                            .font(.headline.weight(.black))
                    }
                    .buttonStyle(.plain)

                    Button {
                        milestonePendingDeletion = MilestoneDeleteRequest(
                            goalID: goal.id,
                            milestoneID: milestone.id,
                            title: milestone.title
                        )
                    } label: {
                        Image(systemName: "trash.fill")
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppTheme.red)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .background(AppTheme.black.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

private struct MajorGoalSlantShape: Shape {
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

private struct PlanningHeaderButton: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.caption.weight(.black))
            Text(title)
                .font(.caption.weight(.black))
        }
        .foregroundStyle(AppTheme.black)
        .frame(width: 78, height: 34)
        .background(AppTheme.yellow, in: MajorGoalSlantShape(slant: title == "NEW" ? 12 : -12))
        .overlay {
            MajorGoalSlantShape(slant: title == "NEW" ? 12 : -12)
                .stroke(AppTheme.black, lineWidth: 2)
        }
        .shadow(color: AppTheme.black.opacity(0.45), radius: 0, x: 3, y: 3)
        .accessibilityLabel(title == "NEW" ? "新增大事件" : "查看历史大事件")
    }
}

private struct MajorGoalActionButtonStyle: ButtonStyle {
    let color: Color
    let foreground: Color
    var stroke: Color = .clear

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .padding(.vertical, 13)
            .background(color.opacity(configuration.isPressed ? 0.72 : 1))
            .clipShape(MajorGoalSlantShape(slant: 14))
            .overlay {
                MajorGoalSlantShape(slant: 14)
                    .stroke(stroke, lineWidth: 2)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .rotationEffect(.degrees(configuration.isPressed ? 0 : -0.4))
    }
}

private struct MajorGoalEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let goal: MajorGoal?
    @State private var title: String
    @State private var nextAction: String
    @State private var hasDeadline: Bool
    @State private var deadline: Date
    @State private var milestoneText: String

    init(goal: MajorGoal? = nil) {
        self.goal = goal
        _title = State(initialValue: goal?.title ?? "")
        _nextAction = State(initialValue: goal?.nextAction ?? "")
        _hasDeadline = State(initialValue: goal?.deadline != nil)
        _deadline = State(initialValue: goal?.deadline ?? .now)
        _milestoneText = State(initialValue: "")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        editorHeader
                        coreInfoTicket
                        deadlineTicket
                        if isEditing {
                            editingMilestoneNotice
                        } else {
                            initialMilestonesTicket
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 110)
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                editorDock
            }
        }
        .presentationDetents([.large])
    }

    private var isEditing: Bool {
        goal != nil
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var parsedMilestones: [String] {
        milestoneText
            .components(separatedBy: .newlines)
    }

    private var editorHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                SectionBanner(title: isEditing ? "MISSION EDIT" : "NEW MISSION")
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.black)
                        .frame(width: 42, height: 42)
                        .background(AppTheme.ivory)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(AppTheme.black, lineWidth: 2))
                        .shadow(color: .black.opacity(0.34), radius: 0, x: 4, y: 4)
                }
                .buttonStyle(.plain)
            }
            Text(isEditing ? "编辑大事件" : "新增大事件")
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundStyle(AppTheme.ivory)
            Text(isEditing ? "只修改目标信息；子任务新增、删除和进度记录在大事件卡片内完成。" : "把长期目标写成一张 MISSION 档案，再拆成可以进入日常的子任务。")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var coreInfoTicket: some View {
        MajorGoalEditorTicket(stamp: "01", title: "核心信息", icon: "flag.checkered") {
            VStack(alignment: .leading, spacing: 12) {
                editorFieldLabel("大事件标题")
                ZStack(alignment: .leading) {
                    if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("例如：完成 App 第一版")
                            .font(.headline.weight(.black))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 13)
                            .allowsHitTesting(false)
                    }
                    TextField("", text: $title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.black)
                        .textFieldStyle(.plain)
                        .padding(13)
                }
                .background(AppTheme.black.opacity(0.055))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(canSave ? AppTheme.red.opacity(0.45) : AppTheme.black.opacity(0.12), lineWidth: 1.4)
                }

                editorFieldLabel("下一步行动")
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $nextAction)
                        .scrollContentBackground(.hidden)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.black)
                        .frame(minHeight: 92)
                        .padding(9)
                        .background(AppTheme.black.opacity(0.055))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(AppTheme.black.opacity(0.12), lineWidth: 1.2)
                        }

                    if nextAction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("例如：完成今天清单交互")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.secondary)
                            .padding(.top, 18)
                            .padding(.leading, 14)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
    }

    private var deadlineTicket: some View {
        MajorGoalEditorTicket(stamp: "02", title: "截止日期", icon: "calendar.badge.clock") {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    withAnimation(.snappy) { hasDeadline.toggle() }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: hasDeadline ? "checkmark.circle.fill" : "circle")
                            .font(.title3.weight(.black))
                            .foregroundStyle(hasDeadline ? AppTheme.red : AppTheme.black)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(hasDeadline ? "已设置期限" : "暂不设置期限")
                                .font(.headline.weight(.black))
                            Text(hasDeadline ? deadline.formatted(.dateTime.year().month().day().weekday(.wide)) : "没有截止日期时，App 会按近期可推进动作排序。")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .foregroundStyle(AppTheme.black)
                    .padding(12)
                    .background(hasDeadline ? AppTheme.red.opacity(0.10) : AppTheme.black.opacity(0.055))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)

                if hasDeadline {
                    DatePicker("截止日期", selection: $deadline, displayedComponents: .date)
                        .font(.subheadline.weight(.black))
                        .tint(AppTheme.red)
                        .padding(12)
                        .background(AppTheme.black.opacity(0.055))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private var initialMilestonesTicket: some View {
        MajorGoalEditorTicket(stamp: "03", title: "初始子任务", icon: "list.bullet.rectangle") {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $milestoneText)
                        .scrollContentBackground(.hidden)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.black)
                        .frame(minHeight: 140)
                        .padding(10)
                        .background(AppTheme.black.opacity(0.055))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(AppTheme.black.opacity(0.12), lineWidth: 1.2)
                        }

                    if milestoneText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("每行一个子任务，最多保存 5 条\n跑通 Todo 闭环\n完成 AI 设置\n真机输入验收")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.secondary)
                            .padding(.top, 18)
                            .padding(.leading, 16)
                            .allowsHitTesting(false)
                    }
                }

                Text("不填写时，App 会自动生成“明确完成标准”和“下一步行动”两个基础子任务。")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var editingMilestoneNotice: some View {
        MajorGoalEditorTicket(stamp: "03", title: "子任务管理", icon: "point.3.connected.trianglepath.dotted") {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "info.circle.fill")
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppTheme.red)
                VStack(alignment: .leading, spacing: 5) {
                    Text("子任务保留在大事件卡片内编辑")
                        .font(.headline.weight(.black))
                    Text("这样不会误伤已经完成的进度记录，也能让日常任务关联保持可追溯。")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .padding(12)
            .background(AppTheme.black.opacity(0.055))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private var editorDock: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Text("取消")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .frame(width: 92, height: 54)
                    .background(AppTheme.panel)
                    .clipShape(MajorGoalSlantShape(slant: -12))
                    .overlay {
                        MajorGoalSlantShape(slant: -12)
                            .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
                    }
            }
            .buttonStyle(.plain)

            Button {
                save()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                    Text(isEditing ? "保存修改" : "创建 MISSION")
                }
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(canSave ? AppTheme.red : AppTheme.red.opacity(0.42))
                .clipShape(MajorGoalSlantShape(slant: 14))
                .overlay {
                    MajorGoalSlantShape(slant: 14)
                        .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
                }
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
        }
        .padding(10)
        .background(AppTheme.black.opacity(0.94), in: RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .stroke(AppTheme.ivory.opacity(0.16), lineWidth: 1.2)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 8)
    }

    private func editorFieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.black))
            .foregroundStyle(AppTheme.red)
    }

    private func save() {
        if var goal {
            goal.title = title
            goal.nextAction = nextAction
            goal.deadline = hasDeadline ? deadline : nil
            store.updateMajorGoal(goal)
        } else {
            store.addMajorGoal(
                title: title,
                nextAction: nextAction,
                deadline: hasDeadline ? deadline : nil,
                milestoneTitles: parsedMilestones
            )
        }
        dismiss()
    }
}

private struct MajorGoalEditorTicket<Content: View>: View {
    let stamp: String
    let title: String
    let icon: String
    let content: Content

    init(stamp: String, title: String, icon: String, @ViewBuilder content: () -> Content) {
        self.stamp = stamp
        self.title = title
        self.icon = icon
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(stamp)
                    .font(.title.weight(.black))
                    .foregroundStyle(AppTheme.red)
                    .monospacedDigit()
                Label(title, systemImage: icon)
                    .font(.headline.weight(.black))
                Spacer()
            }
            content
        }
        .foregroundStyle(AppTheme.black)
        .padding(16)
        .background {
            MajorGoalSlantShape(slant: 18)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.32), radius: 0, x: 6, y: 6)
        }
        .overlay {
            MajorGoalSlantShape(slant: 18)
                .stroke(AppTheme.black.opacity(0.92), lineWidth: 3)
        }
    }
}

private struct ImportMilestonesView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let goal: MajorGoal
    @State private var scheduledDay = Date()
    @State private var selectedIDs: Set<UUID>

    init(goal: MajorGoal) {
        self.goal = goal
        let initial = goal.milestones?
            .filter { milestone in
                let target = max(1, milestone.targetCount ?? 1)
                let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
                return current < target
            }
            .map(\.id) ?? []
        _selectedIDs = State(initialValue: Set(initial))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        importHeader
                        importDateCard
                        importSelectionCard
                    }
                    .padding(18)
                    .padding(.bottom, 96)
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                Button {
                    _ = store.addMilestonesFromGoal(goal.id, milestoneIDs: selectedIDs, scheduledDay: scheduledDay)
                    dismiss()
                } label: {
                    Label("导入 \(selectedIDs.count) 个子任务", systemImage: "plus.circle.fill")
                }
                .buttonStyle(SlashButtonStyle())
                .disabled(selectedIDs.isEmpty)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(AppTheme.panel.opacity(0.94))
            }
        }
        .presentationDetents([.large])
        .onChange(of: scheduledDay) { _, _ in
            selectedIDs = selectedIDs.intersection(Set(importableMilestones.map(\.id)))
        }
        .onAppear {
            selectedIDs = selectedIDs.intersection(Set(importableMilestones.map(\.id)))
        }
    }

    private var importHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                SectionBanner(title: "IMPORT")
                Text("加入日常")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.ivory)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(goal.title)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppTheme.ivory.opacity(0.86))
                    .lineLimit(2)
                Text("选择要导入的子任务和日期；已完成或目标日期已导入过的子任务会自动锁定。")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.ivory.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            Button {
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "xmark")
                    Text("CLOSE")
                }
                .font(.caption.monospaced().weight(.black))
                .foregroundStyle(AppTheme.black)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background {
                    MajorGoalSlantShape(slant: -8)
                        .fill(AppTheme.yellow)
                        .shadow(color: .black.opacity(0.32), radius: 0, x: 4, y: 4)
                }
                .overlay {
                    MajorGoalSlantShape(slant: -8)
                        .stroke(AppTheme.black, lineWidth: 2)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var importDateCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("导入日期", systemImage: "calendar.badge.plus")
                    .font(.headline.weight(.black))
                Spacer()
                Text(scheduledDay.formatted(.dateTime.month().day().weekday(.wide)))
                    .font(.caption.monospacedDigit().weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(AppTheme.red, in: MajorGoalSlantShape(slant: 7))
                    .rotationEffect(.degrees(-2))
            }

            DatePicker("加入到哪一天", selection: $scheduledDay, displayedComponents: .date)
                .font(.subheadline.weight(.bold))
                .tint(AppTheme.red)
                .datePickerStyle(.compact)
                .environment(\.colorScheme, .light)
        }
        .foregroundStyle(AppTheme.black)
        .padding(16)
        .background(AppTheme.ivory)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18))
        .overlay {
            UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18)
                .stroke(AppTheme.black.opacity(0.16), lineWidth: 1.5)
        }
        .shadow(color: AppTheme.black.opacity(0.28), radius: 0, x: 5, y: 5)
    }

    private var importSelectionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("选择子任务", systemImage: "checklist.checked")
                    .font(.headline.weight(.black))
                Spacer()
                Button {
                    selectedIDs = Set(importableMilestones.map(\.id))
                } label: {
                    Text("全选可导入")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppTheme.red)
                }
                .disabled(importableMilestones.isEmpty)
            }

            if milestones.isEmpty {
                Text("还没有子任务。可以先回到大事件页点击“拆解”。")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 10) {
                    ForEach(milestones) { milestone in
                        ImportMilestoneSelectionRow(
                            milestone: milestone,
                            isSelected: selectedIDs.contains(milestone.id),
                            isCompleted: isCompleted(milestone),
                            isAlreadyScheduled: store.isMilestoneScheduled(goalID: goal.id, milestoneID: milestone.id, on: scheduledDay)
                        ) {
                            toggleSelection(for: milestone)
                        }
                    }
                }
            }
        }
        .foregroundStyle(AppTheme.black)
        .padding(16)
        .background(AppTheme.ivory)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18))
        .overlay(alignment: .topTrailing) {
            Text("IMPORT")
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle(AppTheme.red.opacity(0.22))
                .rotationEffect(.degrees(8))
                .padding(12)
        }
        .shadow(color: AppTheme.black.opacity(0.28), radius: 0, x: 5, y: 5)
    }

    private var milestones: [GoalMilestone] {
        goal.milestones ?? []
    }

    private var importableMilestones: [GoalMilestone] {
        milestones.filter { milestone in
            !isCompleted(milestone)
                && !store.isMilestoneScheduled(goalID: goal.id, milestoneID: milestone.id, on: scheduledDay)
        }
    }

    private func toggleSelection(for milestone: GoalMilestone) {
        let completed = isCompleted(milestone)
        let alreadyScheduled = store.isMilestoneScheduled(goalID: goal.id, milestoneID: milestone.id, on: scheduledDay)
        guard !completed, !alreadyScheduled else { return }
        if selectedIDs.contains(milestone.id) {
            selectedIDs.remove(milestone.id)
        } else {
            selectedIDs.insert(milestone.id)
        }
    }

    private func isCompleted(_ milestone: GoalMilestone) -> Bool {
        let target = max(1, milestone.targetCount ?? 1)
        let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
        return current >= target
    }
}

private struct ImportMilestoneSelectionRow: View {
    let milestone: GoalMilestone
    let isSelected: Bool
    let isCompleted: Bool
    let isAlreadyScheduled: Bool
    let action: () -> Void

    private var isDisabled: Bool { isCompleted || isAlreadyScheduled }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : (isDisabled ? "lock.circle.fill" : "circle"))
                    .font(.title3.weight(.black))
                    .foregroundStyle(isSelected ? AppTheme.red : (isDisabled ? .gray : AppTheme.black))

                VStack(alignment: .leading, spacing: 4) {
                    Text(milestone.title)
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(isDisabled ? AppTheme.black.opacity(0.45) : AppTheme.black)
                        .lineLimit(2)
                    HStack(spacing: 6) {
                        ImportStatusStamp(text: statusText, color: statusColor)
                        if let target = milestone.targetCount, target > 1 {
                            Text("\(milestone.currentCount ?? 0)/\(target)")
                                .font(.caption2.monospacedDigit().weight(.black))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
            }
            .padding(12)
            .background(isSelected ? AppTheme.red.opacity(0.12) : AppTheme.black.opacity(0.06))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 12, bottomTrailingRadius: 3, topTrailingRadius: 12))
            .overlay {
                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 12, bottomTrailingRadius: 3, topTrailingRadius: 12)
                    .stroke(isSelected ? AppTheme.red : AppTheme.black.opacity(0.12), lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }

    private var statusText: String {
        if isCompleted { return "已完成" }
        if isAlreadyScheduled { return "已导入" }
        if isSelected { return "已选择" }
        return "可导入"
    }

    private var statusColor: Color {
        if isCompleted || isAlreadyScheduled { return .gray }
        return isSelected ? AppTheme.red : AppTheme.teal
    }
}

private struct ImportStatusStamp: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.black))
            .foregroundStyle(AppTheme.ivory)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(color, in: MajorGoalSlantShape(slant: 6))
            .rotationEffect(.degrees(-1.5))
    }
}

private struct MilestoneToggleRequest: Identifiable {
    let goalID: UUID
    let milestoneID: UUID
    var id: String { "\(goalID.uuidString)-\(milestoneID.uuidString)" }
}

private struct MilestoneEditRequest: Identifiable {
    var id: UUID { milestone.id }
    let goalID: UUID
    let milestone: GoalMilestone
}

private struct MilestoneDeleteRequest: Identifiable {
    let goalID: UUID
    let milestoneID: UUID
    let title: String
    var id: String { "\(goalID.uuidString)-\(milestoneID.uuidString)" }
}

private struct MilestoneCreateView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let goal: MajorGoal
    @State private var title = ""
    @State private var usesProgress = false
    @State private var targetCount = 2

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        milestoneHeader(title: "新增子任务", banner: "SUB TASK")
                        milestoneGoalTicket(goal.title)
                        milestoneTitleTicket(title: $title)
                        progressModeTicket
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 110)
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                milestoneDock(saveTitle: "新增子任务", canSave: canSave, cancel: {
                    dismiss()
                }) {
                    store.addMilestone(
                        goalID: goal.id,
                        title: title,
                        targetCount: usesProgress ? targetCount : nil
                    )
                    dismiss()
                }
            }
        }
        .presentationDetents([.large])
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var progressModeTicket: some View {
        MilestoneTicket(stamp: "03", title: "进度方式", icon: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 12) {
                MilestoneSwitchRow(
                    isOn: $usesProgress,
                    title: usesProgress ? "进度型子任务" : "一次完成",
                    subtitle: usesProgress ? "适合每周训练、累计阅读、连续复盘这类目标。" : "完成一次动作后，这个子任务就会进入完成状态。"
                )
                if usesProgress {
                    MilestoneCounterControl(title: "目标次数", value: $targetCount, range: 2...100)
                }
            }
        }
    }

    private func milestoneHeader(title: String, banner: String) -> some View {
        MilestoneEditorHeader(title: title, banner: banner, subtitle: "子任务会和日常任务关联，完成日常后可同步推进大事件。") {
            dismiss()
        }
    }

    private func milestoneGoalTicket(_ title: String) -> some View {
        MilestoneTicket(stamp: "01", title: "所属大事件", icon: "flag.checkered") {
            Text(title)
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.black)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(AppTheme.black.opacity(0.055))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private func milestoneTitleTicket(title: Binding<String>) -> some View {
        MilestoneTicket(stamp: "02", title: "子任务名称", icon: "text.badge.plus") {
            MilestoneTitleField(text: title, placeholder: "例如：完成一次 30 分钟训练")
        }
    }
}

private struct MilestoneEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let request: MilestoneEditRequest
    @State private var draft: GoalMilestone
    @State private var usesProgress: Bool

    init(request: MilestoneEditRequest) {
        self.request = request
        _draft = State(initialValue: request.milestone)
        _usesProgress = State(initialValue: (request.milestone.targetCount ?? 1) > 1)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        MilestoneEditorHeader(
                            title: "编辑子任务",
                            banner: "SUB TASK EDIT",
                            subtitle: "修改标题、进度方式和完成状态；历史推进事件会继续保留。"
                        ) {
                            dismiss()
                        }
                        MilestoneTicket(stamp: "01", title: "子任务名称", icon: "pencil.line") {
                            MilestoneTitleField(text: $draft.title, placeholder: "子任务名称")
                        }
                        editProgressTicket
                        completionStatusTicket
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 110)
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                milestoneDock(saveTitle: "保存子任务", canSave: canSave, cancel: {
                    dismiss()
                }) {
                    save()
                }
            }
        }
        .presentationDetents([.large])
    }

    private var canSave: Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var editProgressTicket: some View {
        MilestoneTicket(stamp: "02", title: "进度方式", icon: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 12) {
                MilestoneSwitchRow(
                    isOn: progressModeBinding,
                    title: usesProgress ? "进度型子任务" : "一次完成",
                    subtitle: usesProgress ? "当前进度会随关联日常任务完成而累加。" : "适合明确的一次性动作。"
                )
                if usesProgress {
                    MilestoneCounterControl(title: "目标次数", value: targetBinding, range: 2...100)
                    MilestoneCounterControl(title: "当前进度", value: currentBinding, range: 0...max(2, draft.targetCount ?? 2))
                }
            }
        }
    }

    private var completionStatusTicket: some View {
        MilestoneTicket(stamp: "03", title: "完成状态", icon: "checkmark.seal") {
            Button {
                withAnimation(.snappy) {
                    draft.isCompleted.toggle()
                    if usesProgress {
                        let target = max(2, draft.targetCount ?? 2)
                        draft.currentCount = draft.isCompleted ? target : min(draft.currentCount ?? 0, max(0, target - 1))
                    } else {
                        draft.currentCount = draft.isCompleted ? 1 : 0
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: draft.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.title2.weight(.black))
                        .foregroundStyle(draft.isCompleted ? AppTheme.teal : AppTheme.black)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(draft.isCompleted ? "已完成" : "未完成")
                            .font(.headline.weight(.black))
                        Text(draft.isCompleted ? "这个子任务会计入大事件进度。" : "保持未完成，等待日常任务推进。")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .foregroundStyle(AppTheme.black)
                .padding(12)
                .background(draft.isCompleted ? AppTheme.teal.opacity(0.12) : AppTheme.black.opacity(0.055))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
    }

    private var progressModeBinding: Binding<Bool> {
        Binding(
            get: { usesProgress },
            set: { newValue in
                usesProgress = newValue
                if newValue {
                    draft.targetCount = max(2, draft.targetCount ?? 2)
                    draft.currentCount = min(draft.currentCount ?? 0, draft.targetCount ?? 2)
                }
            }
        )
    }

    private func save() {
        if !usesProgress {
            draft.targetCount = nil
            draft.currentCount = draft.isCompleted ? 1 : 0
        }
        store.updateMilestone(goalID: request.goalID, milestone: draft)
        dismiss()
    }

    private var targetBinding: Binding<Int> {
        Binding(
            get: { max(2, draft.targetCount ?? 2) },
            set: {
                draft.targetCount = max(2, $0)
                draft.currentCount = min(draft.currentCount ?? 0, draft.targetCount ?? 2)
                draft.isCompleted = (draft.currentCount ?? 0) >= max(1, draft.targetCount ?? 1)
            }
        )
    }

    private var currentBinding: Binding<Int> {
        Binding(
            get: { draft.currentCount ?? 0 },
            set: {
                draft.currentCount = $0
                draft.isCompleted = $0 >= max(1, draft.targetCount ?? 1)
            }
        )
    }
}

private struct MilestoneEditorHeader: View {
    let title: String
    let banner: String
    let subtitle: String
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                SectionBanner(title: banner)
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.black)
                        .frame(width: 42, height: 42)
                        .background(AppTheme.ivory)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(AppTheme.black, lineWidth: 2))
                        .shadow(color: .black.opacity(0.34), radius: 0, x: 4, y: 4)
                }
                .buttonStyle(.plain)
            }
            Text(title)
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundStyle(AppTheme.ivory)
            Text(subtitle)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct MilestoneTicket<Content: View>: View {
    let stamp: String
    let title: String
    let icon: String
    let content: Content

    init(stamp: String, title: String, icon: String, @ViewBuilder content: () -> Content) {
        self.stamp = stamp
        self.title = title
        self.icon = icon
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(stamp)
                    .font(.title.weight(.black))
                    .foregroundStyle(AppTheme.red)
                    .monospacedDigit()
                Label(title, systemImage: icon)
                    .font(.headline.weight(.black))
                Spacer()
            }
            content
        }
        .foregroundStyle(AppTheme.black)
        .padding(16)
        .background {
            MajorGoalSlantShape(slant: 18)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.32), radius: 0, x: 6, y: 6)
        }
        .overlay {
            MajorGoalSlantShape(slant: 18)
                .stroke(AppTheme.black.opacity(0.92), lineWidth: 3)
        }
    }
}

private struct MilestoneTitleField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        ZStack(alignment: .leading) {
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(placeholder)
                    .font(.headline.weight(.black))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 13)
                    .allowsHitTesting(false)
            }
            TextField("", text: $text)
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.black)
                .textFieldStyle(.plain)
                .padding(13)
        }
        .background(AppTheme.black.opacity(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? AppTheme.black.opacity(0.12) : AppTheme.red.opacity(0.45), lineWidth: 1.4)
        }
    }
}

private struct MilestoneSwitchRow: View {
    @Binding var isOn: Bool
    let title: String
    let subtitle: String

    var body: some View {
        Button {
            withAnimation(.snappy) { isOn.toggle() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title2.weight(.black))
                    .foregroundStyle(isOn ? AppTheme.red : AppTheme.black)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline.weight(.black))
                    Text(subtitle)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .foregroundStyle(AppTheme.black)
            .padding(12)
            .background(isOn ? AppTheme.red.opacity(0.10) : AppTheme.black.opacity(0.055))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

private struct MilestoneCounterControl: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.red)
                Text("\(value)")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .monospacedDigit()
            }
            Spacer()
            counterButton(icon: "minus") {
                value = max(range.lowerBound, value - 1)
            }
            .disabled(value <= range.lowerBound)
            counterButton(icon: "plus") {
                value = min(range.upperBound, value + 1)
            }
            .disabled(value >= range.upperBound)
        }
        .foregroundStyle(AppTheme.black)
        .padding(12)
        .background(AppTheme.black.opacity(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func counterButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .frame(width: 42, height: 38)
                .background(AppTheme.red)
                .clipShape(MajorGoalSlantShape(slant: icon == "plus" ? 9 : -9))
        }
        .buttonStyle(.plain)
    }
}

private func milestoneDock(saveTitle: String, canSave: Bool, cancel: @escaping () -> Void, save: @escaping () -> Void) -> some View {
    HStack(spacing: 10) {
        Button(action: cancel) {
            Text("取消")
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .frame(width: 92, height: 54)
                .background(AppTheme.panel)
                .clipShape(MajorGoalSlantShape(slant: -12))
                .overlay {
                    MajorGoalSlantShape(slant: -12)
                        .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
                }
        }
        .buttonStyle(.plain)

        Button(action: save) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                Text(saveTitle)
            }
            .font(.headline.weight(.black))
            .foregroundStyle(AppTheme.ivory)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(canSave ? AppTheme.red : AppTheme.red.opacity(0.42))
            .clipShape(MajorGoalSlantShape(slant: 14))
            .overlay {
                MajorGoalSlantShape(slant: 14)
                    .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
            }
        }
        .buttonStyle(.plain)
        .disabled(!canSave)
    }
    .padding(10)
    .background(AppTheme.black.opacity(0.94), in: RoundedRectangle(cornerRadius: 24))
    .overlay {
        RoundedRectangle(cornerRadius: 24)
            .stroke(AppTheme.ivory.opacity(0.16), lineWidth: 1.2)
    }
    .padding(.horizontal, 18)
    .padding(.bottom, 8)
}

private struct MajorGoalHistoryView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var goalPendingDeletion: MajorGoal?
    @State private var expandedGoalIDs: Set<UUID> = []
    #if DEBUG
    @State private var didDebugExpandGoals = false
    #endif

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        historyHeader
                        if displayedGoals.isEmpty {
                            emptyHistoryTicket
                        } else {
                            ForEach(Array(displayedGoals.enumerated()), id: \.element.id) { index, goal in
                                historyCard(goal, number: index + 1)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 32)
                }
            }
            .navigationBarHidden(true)
            .alert("删除历史大事件？", isPresented: deleteAlertBinding) {
                Button("删除", role: .destructive) {
                    if let goal = goalPendingDeletion {
                        store.deleteMajorGoal(goal.id)
                    }
                    goalPendingDeletion = nil
                }
                Button("取消", role: .cancel) { goalPendingDeletion = nil }
            } message: {
                Text("只删除这条历史记录；已经生成过的日常任务不会被连带删除。")
            }
            #if DEBUG
            .task {
                expandDebugGoalsIfRequested()
            }
            #endif
        }
    }

    private var displayedGoals: [MajorGoal] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-major-goal-history-sample") {
            return debugSampleGoals + store.completedMajorGoals
        }
        #endif
        return store.completedMajorGoals
    }

    #if DEBUG
    private func expandDebugGoalsIfRequested() {
        guard !didDebugExpandGoals else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-major-goal-history-expanded") else { return }
        didDebugExpandGoals = true
        expandedGoalIDs = Set(displayedGoals.map(\.id))
    }
    #endif

    private var historyHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                SectionBanner(title: "MISSION LOG")
                Spacer()
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.black))
                        Text("CLOSE")
                            .font(.caption.weight(.black))
                    }
                    .foregroundStyle(AppTheme.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(AppTheme.ivory)
                    .clipShape(MajorGoalSlantShape(slant: -10))
                    .overlay {
                        MajorGoalSlantShape(slant: -10)
                            .stroke(AppTheme.black, lineWidth: 2)
                    }
                    .shadow(color: .black.opacity(0.34), radius: 0, x: 4, y: 4)
                }
                .buttonStyle(.plain)
            }
            Text("历史大事件")
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundStyle(AppTheme.ivory)
            Text("完成过的长期目标会留在这里。删除历史只移除档案，不影响已经生成过的日常任务。")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var emptyHistoryTicket: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NO CLEAR DATA")
                .font(.caption.weight(.black))
                .foregroundStyle(AppTheme.red)
            Text("还没有完成过的大事件。")
                .font(.title3.weight(.black))
                .foregroundStyle(AppTheme.black)
            Text("完成一个长期目标后，这里会记录它的子任务、完成时间和推进事件。")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background {
            MajorGoalSlantShape(slant: 18)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.34), radius: 0, x: 6, y: 6)
        }
        .overlay {
            MajorGoalSlantShape(slant: 18)
                .stroke(AppTheme.black, lineWidth: 3)
        }
    }

    private var deleteAlertBinding: Binding<Bool> {
        Binding(get: { goalPendingDeletion != nil }, set: { if !$0 { goalPendingDeletion = nil } })
    }

    private func historyCard(_ goal: MajorGoal, number: Int) -> some View {
        let isExpanded = expandedGoalIDs.contains(goal.id)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    Text(String(format: "%02d", number))
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.red)
                        .monospacedDigit()

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(goal.title)
                                .font(.title3.weight(.black))
                                .foregroundStyle(AppTheme.black)
                                .lineLimit(2)
                            Spacer(minLength: 8)
                            Text("CLEAR")
                                .font(.caption.weight(.black))
                                .foregroundStyle(AppTheme.ivory)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(AppTheme.red)
                                .clipShape(MajorGoalSlantShape(slant: 8))
                                .rotationEffect(.degrees(-2))
                        }

                        Text(goal.completedAt?.formatted(date: .abbreviated, time: .shortened) ?? "已完成")
                            .font(.caption.weight(.black))
                            .foregroundStyle(.secondary)

                        if !goal.nextAction.isEmpty {
                            Text("FINAL：\(goal.nextAction)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }

                HStack(spacing: 10) {
                    Label("\(Int(goal.progress * 100))%", systemImage: "checkmark.seal.fill")
                    Label("\((goal.milestones ?? []).count) 子任务", systemImage: "list.bullet.rectangle.fill")
                    Spacer()
                    Button {
                        withAnimation(.snappy) {
                            toggleExpanded(goal.id)
                        }
                    } label: {
                        Image(systemName: isExpanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                            .font(.title2.weight(.black))
                            .foregroundStyle(AppTheme.black.opacity(0.72))
                            .frame(width: 38, height: 38)
                    }
                    .buttonStyle(.plain)

                    Button {
                        goalPendingDeletion = goal
                    } label: {
                        Image(systemName: "trash.fill")
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppTheme.red)
                            .frame(width: 38, height: 38)
                            .background(AppTheme.red.opacity(0.12), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .font(.caption.weight(.black))
                .foregroundStyle(.secondary)
            }

            if isExpanded {
                milestoneLog(for: goal)
                    .padding(.top, 14)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .foregroundStyle(AppTheme.black)
        .padding(16)
        .background {
            ZStack(alignment: .bottomTrailing) {
                MajorGoalSlantShape(slant: 20)
                    .fill(AppTheme.ivory)
                    .shadow(color: .black.opacity(0.34), radius: 0, x: 6, y: 6)
                Text("ARCHIVE")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.black.opacity(0.08))
                    .rotationEffect(.degrees(-8))
                    .padding(.trailing, 14)
                    .padding(.bottom, 10)
            }
        }
        .overlay {
            MajorGoalSlantShape(slant: 20)
                .stroke(AppTheme.black, lineWidth: 3)
        }
    }

    private func toggleExpanded(_ goalID: UUID) {
        if expandedGoalIDs.contains(goalID) {
            expandedGoalIDs.remove(goalID)
        } else {
            expandedGoalIDs.insert(goalID)
        }
    }

    private func milestoneLog(for goal: MajorGoal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "text.badge.checkmark")
                    .font(.headline.weight(.black))
                Text("子任务记录")
                    .font(.headline.weight(.black))
                Spacer()
            }

            if (goal.milestones ?? []).isEmpty {
                Text("这个大事件没有留下子任务记录。")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.black.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                ForEach(Array((goal.milestones ?? []).enumerated()), id: \.element.id) { index, milestone in
                    milestoneLogRow(milestone, number: index + 1)
                }
            }
        }
    }

    private func milestoneLogRow(_ milestone: GoalMilestone, number: Int) -> some View {
        let target = max(1, milestone.targetCount ?? 1)
        let current = min(target, milestone.currentCount ?? (milestone.isCompleted ? target : 0))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Text(String(format: "%02d", number))
                    .font(.caption.monospacedDigit().weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .frame(width: 34, height: 26)
                    .background(milestone.isCompleted ? AppTheme.teal : AppTheme.black)
                    .clipShape(MajorGoalSlantShape(slant: 7))

                VStack(alignment: .leading, spacing: 5) {
                    Text(milestone.title)
                        .font(.subheadline.weight(.black))
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        Text(milestone.isCompleted ? "DONE" : "\(current)/\(target)")
                            .font(.caption.weight(.black))
                            .foregroundStyle(milestone.isCompleted ? AppTheme.teal : AppTheme.red)
                        if let completedAt = milestone.completedAt {
                            Text(completedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
            }

            if target > 1 {
                ProgressView(value: Double(current), total: Double(target))
                    .tint(AppTheme.teal)
            }

            ForEach(milestone.progressEvents ?? []) { event in
                Text("\(event.occurredAt.formatted(date: .abbreviated, time: .shortened)) · \(event.title)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 44)
            }
        }
        .padding(12)
        .background(AppTheme.black.opacity(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }

    #if DEBUG
    private var debugSampleGoals: [MajorGoal] {
        let now = Date()
        let earlier = now.addingTimeInterval(-2_700)
        return [
            MajorGoal(
                id: UUID(uuidString: "22222222-2222-4222-8222-222222222222") ?? UUID(),
                title: "完成 App 第一版",
                progress: 1,
                deadline: now,
                nextAction: "整理验收记录并准备下一轮 UI 打磨",
                milestones: [
                    GoalMilestone(
                        id: UUID(uuidString: "33333333-3333-4333-8333-333333333331") ?? UUID(),
                        title: "跑通 Todo 闭环",
                        isCompleted: true,
                        completedAt: earlier,
                        progressEvents: [
                            MilestoneProgressEvent(title: "完成今日清单核心交互", occurredAt: earlier)
                        ]
                    ),
                    GoalMilestone(
                        id: UUID(uuidString: "33333333-3333-4333-8333-333333333332") ?? UUID(),
                        title: "完成 AI 设置与任务编辑",
                        isCompleted: true,
                        completedAt: now.addingTimeInterval(-1_800),
                        progressEvents: [
                            MilestoneProgressEvent(title: "确认 AI 配置列表与任务编辑页", occurredAt: now.addingTimeInterval(-1_800))
                        ]
                    ),
                    GoalMilestone(
                        id: UUID(uuidString: "33333333-3333-4333-8333-333333333333") ?? UUID(),
                        title: "输入入口改为纯文本",
                        isCompleted: true,
                        completedAt: now.addingTimeInterval(-900),
                        progressEvents: [
                            MilestoneProgressEvent(title: "确认 TEXT ONLY 输入入口", occurredAt: now.addingTimeInterval(-900))
                        ]
                    )
                ],
                isArchived: true,
                completedAt: now
            )
        ]
    }
    #endif
}
