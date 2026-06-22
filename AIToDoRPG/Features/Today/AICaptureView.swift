import SwiftUI

struct AICaptureView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    private let shouldAutoGenerate: Bool
    @State private var input: String
    @State private var didAutoGenerate = false

    init(initialInput: String = "", shouldAutoGenerate: Bool = false) {
        self.shouldAutoGenerate = shouldAutoGenerate
        _input = State(initialValue: initialInput)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topTrailing) {
                AppBackground()
                if let draft = store.activeDraft {
                    PlanConfirmationView(draft: draft) {
                        store.confirmActiveDraft()
                        dismiss()
                    }
                } else {
                    captureForm
                }

                Button {
                    store.cancelActiveDraft()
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
            .navigationBarHidden(true)
            .task {
                await autoGenerateIfNeeded()
            }
        }
        .presentationDetents([.large])
    }

    private func autoGenerateIfNeeded() async {
        #if DEBUG
        let debugAutoGenerate = debugFlag(environmentKey: "AI_TODO_DEBUG_AI_AUTOGENERATE", argument: "--ai-todo-debug-autogenerate")
        if debugAutoGenerate && input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            input = debugValue(environmentKey: "AI_TODO_DEBUG_AI_INPUT", argument: "--ai-todo-debug-input") ?? "今天要完成周报，晚上健身 45 分钟，还要买牛奶"
        }
        #else
        let debugAutoGenerate = false
        #endif

        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (shouldAutoGenerate || debugAutoGenerate),
              !didAutoGenerate,
              !trimmed.isEmpty,
              store.activeDraft == nil else { return }
        didAutoGenerate = true
        await store.generatePlan(from: trimmed)
    }

    #if DEBUG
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

    private var captureForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                aiCaptureHeader
                aiInputTicket
            }
            .padding(.horizontal, 20)
            .padding(.top, 46)
            .padding(.bottom, 118)
        }
        .safeAreaInset(edge: .bottom) {
            generateDock
        }
    }

    private var aiCaptureHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionBanner(title: "AI 整理")
            Text("把零散想法\n切成今日行动")
                .font(.system(size: 36, weight: .black, design: .rounded))
                .foregroundStyle(AppTheme.ivory)
                .lineSpacing(-3)
            HStack(spacing: 8) {
                AICaptureStamp(text: "TEXT ONLY", color: AppTheme.yellow, foreground: AppTheme.black)
                Text("只整理你输入框里的文字，AI 不会直接接管你的任务。")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.ivory.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var aiInputTicket: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("COMMAND")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.red)
                Spacer()
                Text("\(input.trimmingCharacters(in: .whitespacesAndNewlines).count) 字")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.secondary)
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $input)
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(AppTheme.black)
                    .font(.headline.weight(.bold))
                    .frame(minHeight: 190)
                    .padding(12)
                    .background(AppTheme.ivory.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(AppTheme.black.opacity(0.18), lineWidth: 1.4)
                    }

                if input.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("例如：今天要完成周报，晚上健身 45 分钟，还要买牛奶…")
                            .font(.headline.weight(.black))
                        Text("写成一段也可以，AI 会拆成可勾选的任务。")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(.gray)
                    .padding(20)
                    .allowsHitTesting(false)
                }
            }

            HStack(spacing: 8) {
                AICaptureStamp(text: "周报", color: AppTheme.red)
                AICaptureStamp(text: "健身", color: AppTheme.teal)
                AICaptureStamp(text: "买牛奶", color: AppTheme.yellow, foreground: AppTheme.black)
            }
        }
        .padding(18)
        .background {
            AICaptureTicketShape(slant: 18)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.34), radius: 0, x: 6, y: 6)
        }
        .overlay {
            AICaptureTicketShape(slant: 18)
                .stroke(AppTheme.black, lineWidth: 3)
        }
    }

    private var generateDock: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("READY?")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppTheme.yellow)
                Text("生成行动清单")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
            }
            Spacer()
            Button {
                Task { await store.generatePlan(from: input) }
            } label: {
                if store.isGenerating {
                    ProgressView()
                        .tint(AppTheme.ivory)
                        .frame(width: 108, height: 54)
                } else {
                    Label("AI 整理", systemImage: "sparkles")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                        .frame(width: 108, height: 54)
                }
            }
            .background(
                AICaptureSlantCapsule(slant: 13)
                    .fill(canGenerate ? AppTheme.red : AppTheme.red.opacity(0.42))
            )
            .overlay {
                AICaptureSlantCapsule(slant: 13)
                    .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
            }
            .buttonStyle(.plain)
            .disabled(!canGenerate || store.isGenerating)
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

    private var canGenerate: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

private struct PlanConfirmationView: View {
    @EnvironmentObject private var store: AppStore
    let draft: PlanDraft
    let confirm: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                planHeader
                planStats

                if draft.tasks.isEmpty {
                    emptyDraftCard
                } else {
                    ForEach(Array(draft.tasks.enumerated()), id: \.element.id) { index, task in
                        DraftTaskTicketRow(index: index, task: task) {
                            store.removeTaskFromDraft(task.id)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 46)
            .padding(.bottom, 118)
        }
        .safeAreaInset(edge: .bottom) {
            confirmDock
        }
    }

    private var planHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionBanner(title: "PLAN READY")
            HStack(alignment: .lastTextBaseline) {
                Text("AI 行动清单")
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.ivory)
                Spacer()
                Text("REVIEW")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(AppTheme.yellow, in: AICaptureSlantCapsule(slant: -7))
            }
            Text(draft.summary)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var planStats: some View {
        HStack(spacing: 10) {
            AIPlanStatCard(title: "任务", value: "\(draft.tasks.count)")
            AIPlanStatCard(title: "预计", value: "\(totalMinutes) 分")
            AIPlanStatCard(title: "重点", value: "\(focusCount)")
        }
    }

    private var emptyDraftCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("没有可确认的任务")
                .font(.title3.weight(.black))
            Text("可以关闭后重新输入，或者检查 AI 配置。")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(AppTheme.black)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.ivory, in: AICaptureTicketShape(slant: 16))
        .overlay {
            AICaptureTicketShape(slant: 16)
                .stroke(AppTheme.black, lineWidth: 3)
        }
    }

    private var confirmDock: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("确认后进入日常")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.ivory.opacity(0.72))
                Text("\(draft.tasks.count) 条行动待入队")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
            }
            Spacer()
            Button(action: confirm) {
                Label("确认", systemImage: "checkmark.seal.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .frame(width: 104, height: 54)
            }
            .background(
                AICaptureSlantCapsule(slant: 13)
                    .fill(draft.tasks.isEmpty ? AppTheme.red.opacity(0.42) : AppTheme.red)
            )
            .overlay {
                AICaptureSlantCapsule(slant: 13)
                    .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
            }
            .buttonStyle(.plain)
            .disabled(draft.tasks.isEmpty)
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

    private var totalMinutes: Int {
        draft.tasks.reduce(0) { $0 + $1.estimatedMinutes }
    }

    private var focusCount: Int {
        draft.tasks.filter { $0.priority != .normal || $0.difficulty.rawValue >= TaskDifficulty.hard.rawValue }.count
    }
}

private struct AIPlanStatCard: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppTheme.black.opacity(0.56))
            Text(value)
                .font(.title3.weight(.black))
                .foregroundStyle(AppTheme.black)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.ivory, in: AICaptureTicketShape(slant: 10))
        .overlay {
            AICaptureTicketShape(slant: 10)
                .stroke(AppTheme.black, lineWidth: 2.4)
        }
    }
}

private struct DraftTaskTicketRow: View {
    let index: Int
    let task: TodoTask
    let remove: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(format: "%02d", index + 1))
                .font(.system(size: 42, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(AppTheme.red)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(width: 76, alignment: .leading)

            VStack(alignment: .leading, spacing: 9) {
                Text(task.title)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppTheme.black)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                HStack(spacing: 7) {
                    DraftMetaTag(text: task.priority.displayName, color: priorityColor)
                    DraftMetaTag(text: task.difficulty.displayName, color: difficultyColor)
                    DraftMetaTag(text: "\(task.estimatedMinutes) 分", color: AppTheme.black.opacity(0.74))
                }

                if let plannedStart = task.plannedStart {
                    Label(plannedStart.formatted(date: .omitted, time: .shortened), systemImage: "clock.fill")
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.42))
                }

                HStack(spacing: 6) {
                    ForEach(displayGains.prefix(3)) { gain in
                        DraftDimensionChip(gain: gain)
                    }
                    if displayGains.count > 3 {
                        Text("+")
                            .font(.caption.weight(.black))
                            .foregroundStyle(AppTheme.black)
                            .frame(width: 26, height: 26)
                            .background(AppTheme.ivory.opacity(0.7), in: Circle())
                            .overlay(Circle().stroke(AppTheme.black.opacity(0.2), lineWidth: 1))
                    }
                }
            }

            Spacer(minLength: 4)

            Button(action: remove) {
                Image(systemName: "trash.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.red)
                    .frame(width: 42, height: 42)
                    .background(AppTheme.red.opacity(0.13), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background {
            AICaptureTicketShape(slant: -18)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.34), radius: 0, x: 5, y: 5)
        }
        .overlay {
            AICaptureTicketShape(slant: -18)
                .stroke(AppTheme.black, lineWidth: 3)
        }
    }

    private var displayGains: [DimensionGain] {
        let gains = task.dimensionGains?.filter { $0.points > 0 } ?? []
        if gains.isEmpty {
            return [DimensionGain(dimension: task.dimension, points: 1)]
        }
        return gains
    }

    private var priorityColor: Color {
        switch task.priority {
        case .normal: .gray
        case .important: AppTheme.yellow
        case .urgent: AppTheme.red
        }
    }

    private var difficultyColor: Color {
        switch task.difficulty {
        case .easy: AppTheme.teal
        case .medium: AppTheme.blue
        case .hard: AppTheme.red
        case .epic: AppTheme.yellow
        }
    }
}

private struct DraftMetaTag: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.black))
            .foregroundStyle(AppTheme.black)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(color.opacity(0.22), in: Capsule())
    }
}

private struct DraftDimensionChip: View {
    let gain: DimensionGain

    var body: some View {
        Label("+\(gain.points)", systemImage: gain.dimension.symbolName)
            .font(.caption.weight(.black))
            .foregroundStyle(gain.dimension.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(gain.dimension.color.opacity(0.13), in: Capsule())
    }
}

private struct AICaptureStamp: View {
    let text: String
    let color: Color
    var foreground: Color = AppTheme.ivory

    var body: some View {
        Text(text)
            .font(.caption.weight(.black))
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(color, in: AICaptureSlantCapsule(slant: 7))
            .rotationEffect(.degrees(-1.5))
    }
}

private struct AICaptureTicketShape: Shape {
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

private struct AICaptureSlantCapsule: Shape {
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
