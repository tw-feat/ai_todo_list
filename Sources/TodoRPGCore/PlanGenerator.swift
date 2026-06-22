import Foundation

public protocol PlanGenerating: Sendable {
    func generatePlan(from input: String, for day: Date) async throws -> PlanDraft
}

public enum PlanGenerationError: LocalizedError, Equatable {
    case emptyInput
    case noUsableTasks

    public var errorDescription: String? {
        switch self {
        case .emptyInput: "请先输入今天想做的事。"
        case .noUsableTasks: "没有识别出可执行的任务，请换一种说法再试。"
        }
    }
}

public struct HeuristicPlanGenerator: PlanGenerating {
    public init() {}

    public func generatePlan(from input: String, for day: Date = .now) async throws -> PlanDraft {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw PlanGenerationError.emptyInput }

        let fragments = split(trimmed)
        let tasks = fragments.prefix(8).map { makeTask(from: $0, scheduledDay: day) }
        guard !tasks.isEmpty else { throw PlanGenerationError.noUsableTasks }

        let totalMinutes = tasks.reduce(0) { $0 + $1.estimatedMinutes }
        return PlanDraft(
            sourceText: trimmed,
            summary: "已整理为 \(tasks.count) 个行动，预计 \(format(minutes: totalMinutes))。",
            tasks: tasks
        )
    }

    private func split(_ input: String) -> [String] {
        var normalized = input
        for connector in ["然后", "另外", "还有", "还要", "以及", "顺便"] {
            normalized = normalized.replacingOccurrences(of: connector, with: "，")
        }
        let separators = CharacterSet(charactersIn: "，。；;！!？?\n")
        return normalized
            .components(separatedBy: separators)
            .map(clean)
            .filter { !$0.isEmpty }
    }

    private func clean(_ fragment: String) -> String {
        var result = fragment.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["我想", "我要", "我需要", "记得", "帮我", "请"] where result.hasPrefix(prefix) {
            result.removeFirst(prefix.count)
            result = result.trimmingCharacters(in: .whitespaces)
        }
        return result
    }

    private func makeTask(from fragment: String, scheduledDay: Date) -> TodoTask {
        let dimension = inferDimension(from: fragment)
        return TodoTask(
            title: actionTitle(from: fragment),
            dimension: dimension,
            dimensionGains: inferDimensionGains(from: fragment, primary: dimension, difficulty: inferDifficulty(from: fragment)),
            priority: inferPriority(from: fragment),
            difficulty: inferDifficulty(from: fragment),
            estimatedMinutes: inferMinutes(from: fragment),
            scheduledDay: scheduledDay,
            source: .ai
        )
    }

    private func actionTitle(from fragment: String) -> String {
        let startsWithAction = ["完成", "整理", "阅读", "学习", "练习", "购买", "买", "联系", "跑", "训练", "健身", "写", "准备", "复盘", "清理"]
            .contains { fragment.hasPrefix($0) }
        return startsWithAction ? fragment : "处理\(fragment)"
    }

    private func inferDimension(from text: String) -> LifeDimension {
        if containsAny(text, ["健身", "跑步", "训练", "运动", "睡眠", "瑜伽", "体重"]) { return .fitness }
        if containsAny(text, ["学习", "阅读", "课程", "英语", "单词", "复习", "考试"]) { return .knowledge }
        if containsAny(text, ["工作", "周报", "方案", "会议", "项目", "需求", "代码", "开发", "发布", "复盘", "客户"]) { return .work }
        if containsAny(text, ["买", "购物", "打扫", "清理", "做饭", "账单", "牛奶"]) { return .life }
        if containsAny(text, ["朋友", "家人", "约", "联系", "聚餐", "回复消息", "冥想", "创作", "画", "音乐", "写作", "兴趣"]) { return .life }
        return .execution
    }

    private func inferDimensionGains(from text: String, primary: LifeDimension, difficulty: TaskDifficulty) -> [DimensionGain] {
        var gains: [DimensionGain] = [
            DimensionGain(dimension: .execution, points: difficulty == .easy ? 1 : (difficulty == .medium ? 2 : 3))
        ]
        if primary != .execution {
            gains.append(DimensionGain(dimension: primary, points: difficulty == .epic ? 3 : (difficulty == .easy ? 1 : 2)))
        }
        if primary != .work, containsAny(text, ["工作", "周报", "会议", "项目", "代码", "需求"]) {
            gains.append(DimensionGain(dimension: .work, points: 1))
        }
        return gains
    }

    private func inferPriority(from text: String) -> TaskPriority {
        if containsAny(text, ["紧急", "马上", "立刻", "必须", "截止", "到期"]) { return .urgent }
        if containsAny(text, ["重要", "今天", "明天", "优先", "记得"]) { return .important }
        return .normal
    }

    private func inferDifficulty(from text: String) -> TaskDifficulty {
        if containsAny(text, ["原型", "项目", "方案", "报告", "考试", "长跑", "发布"]) { return .hard }
        if containsAny(text, ["完成", "学习", "阅读", "训练", "健身", "写", "准备"]) { return .medium }
        return .easy
    }

    private func inferMinutes(from text: String) -> Int {
        let pattern = #"(\d+)\s*(分钟|小时)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let numberRange = Range(match.range(at: 1), in: text),
              let unitRange = Range(match.range(at: 2), in: text),
              let value = Int(text[numberRange]) else {
            return inferDifficulty(from: text) == .easy ? 15 : (inferDifficulty(from: text) == .hard ? 60 : 30)
        }
        return text[unitRange] == "小时" ? value * 60 : value
    }

    private func containsAny(_ text: String, _ candidates: [String]) -> Bool {
        candidates.contains { text.localizedCaseInsensitiveContains($0) }
    }

    private func format(minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) 分钟" }
        let hours = minutes / 60
        let remainder = minutes % 60
        return remainder == 0 ? "\(hours) 小时" : "\(hours) 小时 \(remainder) 分钟"
    }
}
