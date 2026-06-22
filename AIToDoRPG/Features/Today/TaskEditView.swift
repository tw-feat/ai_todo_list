import SwiftUI

struct TaskEditView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TodoTask
    @State private var hasPlannedTime: Bool
    @State private var hasDeadline: Bool
    @State private var isShowingDeleteConfirmation = false

    init(task: TodoTask) {
        _draft = State(initialValue: task)
        _hasPlannedTime = State(initialValue: task.plannedStart != nil)
        _hasDeadline = State(initialValue: task.deadline != nil)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topTrailing) {
                AppBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        contentCard
                        strengthCard
                        dimensionCard
                        relationCard
                        timeCard
                        deleteCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 46)
                    .padding(.bottom, 118)
                }

                closeButton
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                saveDock
            }
            .confirmationDialog("删除这个任务？", isPresented: $isShowingDeleteConfirmation, titleVisibility: .visible) {
                Button("删除任务", role: .destructive) {
                    store.deleteTask(draft.id)
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后会从日常和每日记录中移除；已经产生的历史记录不会被改写。")
            }
            .onChange(of: draft.estimatedMinutes) { _, _ in
                refreshPlannedEnd()
            }
            .onChange(of: hasPlannedTime) { _, value in
                if value {
                    draft.plannedStart = draft.plannedStart ?? ScheduleEngine.date(on: draft.scheduledDay, minutes: ScheduleEngine.minuteOfDay(for: .now) + 15)
                    refreshPlannedEnd()
                } else {
                    draft.plannedStart = nil
                    draft.plannedEnd = nil
                }
            }
            .onChange(of: hasDeadline) { _, value in
                if value {
                    draft.deadline = draft.deadline ?? draft.plannedEnd ?? draft.scheduledDay
                } else {
                    draft.deadline = nil
                }
            }
        }
        .presentationDetents([.large])
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionBanner(title: "TASK EDIT")
            HStack(alignment: .lastTextBaseline) {
                Text("编辑任务")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.ivory)
                Spacer()
                TaskEditStamp(text: draft.status == .completed ? "DONE" : "TODO", color: draft.status == .completed ? AppTheme.teal : AppTheme.yellow)
            }
            Text("调整今天的行动、时间、五维收益和大事件关联。")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.68))
        }
    }

    private var contentCard: some View {
        TaskEditTicketCard(slant: 18) {
            VStack(alignment: .leading, spacing: 14) {
                cardLabel("内容")
                TaskEditTextField(title: "任务标题", placeholder: "例如：完成周报初稿", text: $draft.title)

                VStack(alignment: .leading, spacing: 7) {
                    Text("备注")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.55))
                    TextField("补充背景、完成标准或提醒", text: $draft.notes, axis: .vertical)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.black)
                        .lineLimit(2...5)
                        .padding(12)
                        .background(AppTheme.ivory.opacity(0.74), in: RoundedRectangle(cornerRadius: 14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(AppTheme.black.opacity(0.18), lineWidth: 1.2)
                        }
                }
            }
        }
    }

    private var strengthCard: some View {
        TaskEditTicketCard(slant: -18) {
            VStack(alignment: .leading, spacing: 14) {
                cardLabel("分类与强度")

                VStack(alignment: .leading, spacing: 8) {
                    Text("优先级")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.55))
                    HStack(spacing: 8) {
                        ForEach(TaskPriority.allCases, id: \.self) { priority in
                            TaskEditChoiceChip(
                                text: priority.displayName,
                                isSelected: draft.priority == priority,
                                color: priorityColor(priority)
                            ) {
                                draft.priority = priority
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("难度")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.55))
                    HStack(spacing: 8) {
                        ForEach(TaskDifficulty.allCases, id: \.self) { difficulty in
                            TaskEditChoiceChip(
                                text: difficulty.displayName,
                                isSelected: draft.difficulty == difficulty,
                                color: difficultyColor(difficulty)
                            ) {
                                draft.difficulty = difficulty
                            }
                        }
                    }
                }

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("预计时长")
                            .font(.caption.weight(.black))
                            .foregroundStyle(AppTheme.black.opacity(0.55))
                        Text("\(draft.estimatedMinutes) 分钟")
                            .font(.title3.weight(.black))
                            .foregroundStyle(AppTheme.black)
                    }
                    Spacer()
                    TaskEditStepper(
                        value: $draft.estimatedMinutes,
                        range: 5...240,
                        step: 5,
                        tint: AppTheme.red
                    )
                }
                .padding(12)
                .background(AppTheme.ivory.opacity(0.66), in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var dimensionCard: some View {
        TaskEditTicketCard(slant: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    cardLabel("五维点数")
                    Spacer()
                    TaskEditStamp(text: "\(dimensionTotal)/5", color: dimensionTotal > 5 ? AppTheme.red : AppTheme.yellow)
                }

                Text("所有任务至少增加执行力；单维最高 3，多维总计最高 5。")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)

                VStack(spacing: 10) {
                    ForEach(LifeDimension.allCases, id: \.self) { dimension in
                        DimensionGainEditorRow(
                            dimension: dimension,
                            value: gainBinding(for: dimension),
                            isPrimary: draft.dimension == dimension
                        ) {
                            draft.dimension = dimension
                            if gainBinding(for: dimension).wrappedValue == 0 {
                                gainBinding(for: dimension).wrappedValue = 1
                            }
                        }
                    }
                }
            }
        }
    }

    private var relationCard: some View {
        TaskEditTicketCard(slant: -18) {
            VStack(alignment: .leading, spacing: 14) {
                cardLabel("大事件关联")

                Menu {
                    Button("不关联") {
                        relatedGoalBinding.wrappedValue = nil
                    }
                    ForEach(store.activeMajorGoals) { goal in
                        Button(goal.title) {
                            relatedGoalBinding.wrappedValue = goal.id
                        }
                    }
                } label: {
                    TaskEditMenuRow(
                        title: "关联大事件",
                        value: selectedGoal?.title ?? "不关联",
                        icon: "flag.checkered"
                    )
                }
                .buttonStyle(.plain)

                if let selectedGoal, let milestones = selectedGoal.milestones, !milestones.isEmpty {
                    Menu {
                        Button("仅关联大事件") {
                            relatedMilestoneBinding.wrappedValue = nil
                        }
                        ForEach(milestones) { milestone in
                            Button(milestone.title) {
                                relatedMilestoneBinding.wrappedValue = milestone.id
                            }
                        }
                    } label: {
                        TaskEditMenuRow(
                            title: "关联子任务",
                            value: selectedMilestoneTitle(in: milestones) ?? "仅关联大事件",
                            icon: "list.bullet.rectangle"
                        )
                    }
                    .buttonStyle(.plain)
                }

                if draft.relatedMajorGoalID != nil {
                    HStack(spacing: 8) {
                        Image(systemName: "link")
                        Text("完成后会同步推动关联子任务进度；取消关联不会改写已完成记录。")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.black.opacity(0.58))
                }
            }
        }
    }

    private var timeCard: some View {
        TaskEditTicketCard(slant: 18) {
            VStack(alignment: .leading, spacing: 14) {
                cardLabel("时间")

                DatePicker("任务日期", selection: $draft.scheduledDay, displayedComponents: .date)
                    .font(.headline.weight(.black))
                    .tint(AppTheme.red)
                    .padding(12)
                    .background(AppTheme.ivory.opacity(0.66), in: RoundedRectangle(cornerRadius: 14))

                TaskEditToggleRow(title: "设置计划时间", subtitle: plannedTimeSummary, isOn: $hasPlannedTime)
                if hasPlannedTime {
                    DatePicker("开始时间", selection: plannedStartBinding, displayedComponents: .hourAndMinute)
                        .font(.headline.weight(.black))
                        .tint(AppTheme.red)
                        .padding(12)
                        .background(AppTheme.ivory.opacity(0.66), in: RoundedRectangle(cornerRadius: 14))
                }

                TaskEditToggleRow(title: "设置截止时间", subtitle: deadlineSummary, isOn: $hasDeadline)
                if hasDeadline {
                    DatePicker("截止时间", selection: deadlineBinding, displayedComponents: [.date, .hourAndMinute])
                        .font(.headline.weight(.black))
                        .tint(AppTheme.red)
                        .padding(12)
                        .background(AppTheme.ivory.opacity(0.66), in: RoundedRectangle(cornerRadius: 14))
                }
            }
        }
    }

    private var deleteCard: some View {
        Button {
            isShowingDeleteConfirmation = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "trash.fill")
                    .font(.headline.weight(.black))
                VStack(alignment: .leading, spacing: 3) {
                    Text("删除任务")
                        .font(.headline.weight(.black))
                    Text("从日常列表移除这条行动")
                        .font(.caption.weight(.bold))
                        .opacity(0.76)
                }
                Spacer()
            }
            .foregroundStyle(AppTheme.red)
            .padding(16)
            .background(AppTheme.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(AppTheme.red.opacity(0.35), lineWidth: 1.4)
            }
        }
        .buttonStyle(.plain)
    }

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.black)
                .frame(width: 38, height: 38)
                .background(AppTheme.ivory, in: Circle())
                .overlay(Circle().stroke(AppTheme.black, lineWidth: 2))
                .shadow(color: .black.opacity(0.34), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .padding(.top, 12)
        .padding(.trailing, 18)
    }

    private var saveDock: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("保存后同步日常 / 每日记录")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.ivory.opacity(0.68))
                Text(saveDockTitle)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .lineLimit(1)
            }
            Spacer()
            Button(action: save) {
                Label("保存", systemImage: "checkmark.seal.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .frame(width: 104, height: 54)
            }
            .background(
                TaskEditSlantCapsule(slant: 13)
                    .fill(canSave ? AppTheme.red : AppTheme.red.opacity(0.42))
            )
            .overlay {
                TaskEditSlantCapsule(slant: 13)
                    .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
        }
        .padding(12)
        .background(AppTheme.black.opacity(0.94), in: RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .stroke(AppTheme.ivory.opacity(0.16), lineWidth: 1.2)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    private func cardLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.black))
            .foregroundStyle(AppTheme.red)
    }

    private var selectedGoal: MajorGoal? {
        guard let goalID = draft.relatedMajorGoalID else { return nil }
        return store.activeMajorGoals.first(where: { $0.id == goalID })
    }

    private func selectedMilestoneTitle(in milestones: [GoalMilestone]) -> String? {
        guard let milestoneID = draft.relatedMilestoneID else { return nil }
        return milestones.first(where: { $0.id == milestoneID })?.title
    }

    private var plannedTimeSummary: String {
        guard hasPlannedTime, let start = draft.plannedStart else { return "未设置" }
        let end = draft.plannedEnd ?? Calendar.current.date(byAdding: .minute, value: draft.estimatedMinutes, to: start)
        if let end {
            return "\(start.formatted(date: .omitted, time: .shortened)) - \(end.formatted(date: .omitted, time: .shortened))"
        }
        return start.formatted(date: .omitted, time: .shortened)
    }

    private var deadlineSummary: String {
        guard hasDeadline, let deadline = draft.deadline else { return "未设置" }
        return deadline.formatted(.dateTime.month().day().hour().minute())
    }

    private var dimensionTotal: Int {
        (draft.dimensionGains ?? ProgressEngine.dimensionGains(for: draft)).reduce(0) { $0 + $1.points }
    }

    private var canSave: Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var saveDockTitle: String {
        let trimmed = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "任务标题不能为空" : trimmed
    }

    private var plannedStartBinding: Binding<Date> {
        Binding(
            get: {
                draft.plannedStart ?? ScheduleEngine.date(on: draft.scheduledDay, minutes: 19 * 60)
            },
            set: { date in
                draft.plannedStart = date
                refreshPlannedEnd()
            }
        )
    }

    private var deadlineBinding: Binding<Date> {
        Binding(
            get: { draft.deadline ?? draft.plannedEnd ?? draft.scheduledDay },
            set: { draft.deadline = $0 }
        )
    }

    private var relatedGoalBinding: Binding<UUID?> {
        Binding(
            get: { draft.relatedMajorGoalID },
            set: { value in
                draft.relatedMajorGoalID = value
                if value == nil {
                    draft.relatedMilestoneID = nil
                    if draft.source == .majorGoal { draft.source = .manual }
                } else {
                    draft.source = .majorGoal
                    if let milestones = store.activeMajorGoals.first(where: { $0.id == value })?.milestones,
                       !milestones.contains(where: { $0.id == draft.relatedMilestoneID }) {
                        draft.relatedMilestoneID = nil
                    }
                }
            }
        )
    }

    private var relatedMilestoneBinding: Binding<UUID?> {
        Binding(
            get: { draft.relatedMilestoneID },
            set: { draft.relatedMilestoneID = $0 }
        )
    }

    private func gainBinding(for dimension: LifeDimension) -> Binding<Int> {
        Binding(
            get: {
                let gains = draft.dimensionGains ?? ProgressEngine.dimensionGains(for: draft)
                return gains.first(where: { $0.dimension == dimension })?.points ?? 0
            },
            set: { value in
                var gains = draft.dimensionGains ?? ProgressEngine.dimensionGains(for: draft)
                gains.removeAll { $0.dimension == dimension }
                if value > 0 {
                    gains.append(DimensionGain(dimension: dimension, points: value))
                }
                draft.dimensionGains = normalize(gains)
            }
        )
    }

    private func normalize(_ gains: [DimensionGain]) -> [DimensionGain] {
        var merged: [LifeDimension: Int] = [:]
        for gain in gains {
            merged[gain.dimension] = max(merged[gain.dimension, default: 0], min(gain.points, 3))
        }
        merged[.execution] = max(1, merged[.execution, default: 1])
        var result = LifeDimension.allCases.compactMap { dimension -> DimensionGain? in
            guard let points = merged[dimension], points > 0 else { return nil }
            return DimensionGain(dimension: dimension, points: points)
        }
        while result.reduce(0, { $0 + $1.points }) > 5 {
            if let index = result
                .enumerated()
                .filter({ $0.element.dimension != .execution && $0.element.points > 0 })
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

    private func refreshPlannedEnd() {
        guard let start = draft.plannedStart else {
            draft.plannedEnd = nil
            return
        }
        draft.plannedEnd = Calendar.current.date(
            byAdding: .minute,
            value: max(5, draft.estimatedMinutes),
            to: start
        )
    }

    private func save() {
        if !hasPlannedTime {
            draft.plannedStart = nil
            draft.plannedEnd = nil
        } else {
            refreshPlannedEnd()
        }
        if !hasDeadline {
            draft.deadline = nil
        }
        draft.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.dimensionGains = normalize(draft.dimensionGains ?? ProgressEngine.dimensionGains(for: draft))
        store.updateTask(draft)
        dismiss()
    }

    private func priorityColor(_ priority: TaskPriority) -> Color {
        switch priority {
        case .normal: .gray
        case .important: AppTheme.yellow
        case .urgent: AppTheme.red
        }
    }

    private func difficultyColor(_ difficulty: TaskDifficulty) -> Color {
        switch difficulty {
        case .easy: AppTheme.teal
        case .medium: AppTheme.blue
        case .hard: AppTheme.red
        case .epic: AppTheme.yellow
        }
    }
}

private struct TaskEditTicketCard<Content: View>: View {
    var slant: CGFloat = 16
    @ViewBuilder let content: Content

    var body: some View {
        content
            .foregroundStyle(AppTheme.black)
            .padding(18)
            .background {
                TaskEditTicketShape(slant: slant)
                    .fill(AppTheme.ivory)
                    .shadow(color: .black.opacity(0.34), radius: 0, x: 6, y: 6)
            }
            .overlay {
                TaskEditTicketShape(slant: slant)
                    .stroke(AppTheme.black, lineWidth: 3)
            }
    }
}

private struct TaskEditTextField: View {
    let title: String
    let placeholder: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.caption.weight(.black))
                .foregroundStyle(AppTheme.black.opacity(0.55))
            TextField(placeholder, text: $text)
                .font(.title3.weight(.black))
                .foregroundStyle(AppTheme.black)
                .textFieldStyle(.plain)
                .padding(12)
                .background(AppTheme.ivory.opacity(0.74), in: RoundedRectangle(cornerRadius: 14))
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(AppTheme.black.opacity(0.18), lineWidth: 1.2)
                }
        }
    }
}

private struct TaskEditChoiceChip: View {
    let text: String
    let isSelected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.caption.weight(.black))
                .foregroundStyle(isSelected ? AppTheme.ivory : AppTheme.black)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(isSelected ? color : color.opacity(0.18), in: TaskEditSlantCapsule(slant: 7))
                .overlay {
                    TaskEditSlantCapsule(slant: 7)
                        .stroke(isSelected ? AppTheme.black.opacity(0.18) : color.opacity(0.35), lineWidth: 1.2)
                }
        }
        .buttonStyle(.plain)
    }
}

private struct TaskEditStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Button {
                value = max(range.lowerBound, value - step)
            } label: {
                Image(systemName: "minus")
                    .frame(width: 36, height: 36)
            }
            .disabled(value <= range.lowerBound)

            Button {
                value = min(range.upperBound, value + step)
            } label: {
                Image(systemName: "plus")
                    .frame(width: 36, height: 36)
            }
            .disabled(value >= range.upperBound)
        }
        .font(.headline.weight(.black))
        .foregroundStyle(AppTheme.ivory)
        .buttonStyle(.plain)
        .background(tint, in: Capsule())
    }
}

private struct DimensionGainEditorRow: View {
    let dimension: LifeDimension
    @Binding var value: Int
    let isPrimary: Bool
    let setPrimary: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: setPrimary) {
                Image(systemName: dimension.symbolName)
                    .font(.headline.weight(.black))
                    .foregroundStyle(dimension.color)
                    .frame(width: 38, height: 38)
                    .background(dimension.color.opacity(0.14), in: Circle())
                    .overlay {
                        Circle()
                            .stroke(isPrimary ? dimension.color : AppTheme.black.opacity(0.12), lineWidth: isPrimary ? 2.4 : 1.2)
                    }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(dimension.displayName)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.black)
                Text(isPrimary ? "主维度" : "点击图标设为主维度")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            TaskEditStepper(
                value: $value,
                range: dimension == .execution ? 1...3 : 0...3,
                step: 1,
                tint: dimension.color
            )
            Text("+\(value)")
                .font(.headline.weight(.black))
                .foregroundStyle(dimension.color)
                .frame(width: 34, alignment: .trailing)
        }
        .padding(10)
        .background(dimension.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct TaskEditMenuRow: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.red)
                .frame(width: 36, height: 36)
                .background(AppTheme.red.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.black.opacity(0.55))
                Text(value)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.black)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.down")
                .font(.caption.weight(.black))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(AppTheme.ivory.opacity(0.66), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct TaskEditToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.snappy) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.seal.fill" : "circle")
                    .font(.title3.weight(.black))
                    .foregroundStyle(isOn ? AppTheme.teal : AppTheme.black.opacity(0.62))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.black)
                    Text(subtitle)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(12)
            .background(AppTheme.ivory.opacity(0.66), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

private struct TaskEditStamp: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.black))
            .foregroundStyle(color == AppTheme.yellow ? AppTheme.black : AppTheme.ivory)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color, in: TaskEditSlantCapsule(slant: 7))
            .rotationEffect(.degrees(-1.5))
    }
}

private struct TaskEditTicketShape: Shape {
    var slant: CGFloat = 14

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cut = min(abs(slant), rect.width * 0.18)
        if slant >= 0 {
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: cut, y: rect.maxY))
        } else {
            path.move(to: CGPoint(x: cut, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.maxY))
            path.addLine(to: CGPoint(x: 0, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

private struct TaskEditSlantCapsule: Shape {
    var slant: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let corner = min(rect.height * 0.46, 16)
        let cut = min(abs(slant), rect.width * 0.22)

        if slant >= 0 {
            path.move(to: CGPoint(x: corner, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - corner))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - corner, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: cut, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: corner))
            path.addQuadCurve(to: CGPoint(x: corner, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        } else {
            path.move(to: CGPoint(x: cut + corner, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.maxY))
            path.addLine(to: CGPoint(x: corner, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - corner), control: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: cut, y: corner))
            path.addQuadCurve(to: CGPoint(x: cut + corner, y: rect.minY), control: CGPoint(x: cut, y: rect.minY))
        }
        path.closeSubpath()
        return path
    }
}
