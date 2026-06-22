import Foundation

struct OpenAICompatiblePlanGenerator: PlanGenerating {
    let configuration: AIProviderConfiguration
    let credentials: AICredentials
    var userContext: String = ""

    func generatePlan(from input: String, for day: Date = .now) async throws -> PlanDraft {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw PlanGenerationError.emptyInput }

        try configuration.validate(credentials: credentials)
        guard let url = configuration.chatCompletionsURL else { throw AIConfigurationError.invalidBaseURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        applyCredentialHeaders(to: &request)

        let body = ChatCompletionRequest(
            model: configuration.trimmedModel,
            messages: [
                .init(role: "system", content: systemPrompt),
                .init(role: "user", content: userPrompt(input: trimmed, day: day))
            ],
            temperature: 0.2
        )
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw RemotePlanGenerationError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw RemotePlanGenerationError.httpStatus(httpResponse.statusCode, message: apiErrorMessage(from: data))
        }

        let completion = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let content = completion.choices.first?.message.content else {
            throw RemotePlanGenerationError.missingContent
        }

        return try makeDraft(from: content, sourceText: trimmed, day: day)
    }

    private func applyCredentialHeaders(to request: inout URLRequest) {
        let accessKey = credentials.accessKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if configuration.sendsAccessKeyAsBearerToken {
            request.setValue("Bearer \(accessKey)", forHTTPHeaderField: "Authorization")
        } else {
            request.setValue(accessKey, forHTTPHeaderField: configuration.trimmedAccessKeyHeaderName)
        }

        let secretKey = credentials.secretKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !secretKey.isEmpty {
            request.setValue(secretKey, forHTTPHeaderField: configuration.trimmedSecretKeyHeaderName)
        }
    }

    private func makeDraft(from content: String, sourceText: String, day: Date) throws -> PlanDraft {
        let data = try extractJSONData(from: content)
        let payload = try JSONDecoder().decode(AIPlanPayload.self, from: data)
        let tasks = payload.tasks.prefix(10).compactMap { payloadTask -> TodoTask? in
            let title = payloadTask.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return nil }
            let dimension = LifeDimension.fromAIValue(payloadTask.dimension)
            return TodoTask(
                title: title,
                notes: payloadTask.notes ?? "",
                dimension: dimension,
                priority: TaskPriority.fromAIValue(payloadTask.priority),
                difficulty: TaskDifficulty.fromAIValue(payloadTask.difficulty),
                estimatedMinutes: max(5, min(payloadTask.estimatedMinutes ?? 25, 240)),
                scheduledDay: day,
                source: .ai
            )
        }
        guard !tasks.isEmpty else { throw PlanGenerationError.noUsableTasks }

        let totalMinutes = tasks.reduce(0) { $0 + $1.estimatedMinutes }
        return PlanDraft(
            sourceText: sourceText,
            summary: payload.summary ?? "已由 \(configuration.displayName) 整理为 \(tasks.count) 个行动，预计 \(format(minutes: totalMinutes))。",
            tasks: tasks
        )
    }

    private func extractJSONData(from content: String) throws -> Data {
        var cleaned = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```JSON", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let data = cleaned.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data)) != nil {
            return data
        }
        guard let start = cleaned.firstIndex(of: "{"),
              let end = cleaned.lastIndex(of: "}"),
              start <= end else {
            throw RemotePlanGenerationError.invalidJSON
        }
        let json = String(cleaned[start...end])
        guard let data = json.data(using: .utf8) else { throw RemotePlanGenerationError.invalidJSON }
        return data
    }

    private func apiErrorMessage(from data: Data) -> String? {
        if let payload = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data) {
            return payload.error.message
        }
        return String(data: data.prefix(180), encoding: .utf8)
    }

    private func userPrompt(input: String, day: Date) -> String {
        """
        日期：\(day.formatted(date: .abbreviated, time: .omitted))
        用户画像与偏好：
        \(userContext.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "暂无" : userContext)

        用户输入：
        \(input)

        请把输入拆成今天可执行的任务，只返回 JSON，不要 Markdown。
        JSON 结构：
        {
          "summary": "一句中文总结",
          "tasks": [
            {
              "title": "动词开头的短任务",
              "notes": "可选补充",
              "dimension": "execution|knowledge|fitness|work|life",
              "priority": "normal|important|urgent",
              "difficulty": "easy|medium|hard|epic",
              "estimatedMinutes": 25
            }
          ]
        }
        """
    }

    private var systemPrompt: String {
        """
        你是一个中文 Todo RPG 规划器。你擅长把自然语言文本变成可勾选的今日行动清单。
        任务要具体、可执行、不过度拆碎，按照紧急度、重要度、难度和生活维度标注。
        你必须只返回可解析 JSON。
        """
    }

    private func format(minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) 分钟" }
        let hours = minutes / 60
        let remainder = minutes % 60
        return remainder == 0 ? "\(hours) 小时" : "\(hours) 小时 \(remainder) 分钟"
    }
}

private struct ChatCompletionRequest: Encodable {
    var model: String
    var messages: [ChatMessage]
    var temperature: Double
}

private struct ChatMessage: Codable {
    var role: String
    var content: String
}

private struct ChatCompletionResponse: Decodable {
    var choices: [Choice]

    struct Choice: Decodable {
        var message: ChatMessage
    }
}

private struct AIPlanPayload: Decodable {
    var summary: String?
    var tasks: [AIPlanTaskPayload]
}

private struct AIPlanTaskPayload: Decodable {
    var title: String
    var notes: String?
    var dimension: String?
    var priority: String?
    var difficulty: String?
    var estimatedMinutes: Int?
}

private struct APIErrorEnvelope: Decodable {
    var error: APIError

    struct APIError: Decodable {
        var message: String?
    }
}

private enum RemotePlanGenerationError: LocalizedError, Equatable {
    case invalidResponse
    case httpStatus(Int, message: String?)
    case missingContent
    case invalidJSON

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "AI 服务返回了无效响应。"
        case .httpStatus(let status, let message):
            if let message, !message.isEmpty {
                "AI 服务请求失败（HTTP \(status)）：\(message)"
            } else {
                "AI 服务请求失败（HTTP \(status)）。"
            }
        case .missingContent:
            "AI 服务没有返回可用内容。"
        case .invalidJSON:
            "AI 服务没有按 JSON 格式返回任务。"
        }
    }
}

private extension LifeDimension {
    static func fromAIValue(_ value: String?) -> LifeDimension {
        let normalized = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        if let dimension = LifeDimension(rawValue: normalized) { return dimension }
        if normalized.contains("学") || normalized.contains("knowledge") { return .knowledge }
        if normalized.contains("体") || normalized.contains("健") || normalized.contains("fitness") { return .fitness }
        if normalized.contains("工作") || normalized.contains("work") || normalized.contains("项目") { return .work }
        if normalized.contains("生活") || normalized.contains("life") { return .life }
        return .execution
    }
}

private extension TaskPriority {
    static func fromAIValue(_ value: String?) -> TaskPriority {
        let normalized = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        if let priority = TaskPriority(rawValue: normalized) { return priority }
        if normalized.contains("急") || normalized.contains("urgent") { return .urgent }
        if normalized.contains("重要") || normalized.contains("important") { return .important }
        return .normal
    }
}

private extension TaskDifficulty {
    static func fromAIValue(_ value: String?) -> TaskDifficulty {
        let normalized = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        switch normalized {
        case "4", "epic", "挑战":
            return .epic
        case "3", "hard", "困难":
            return .hard
        case "2", "medium", "中等":
            return .medium
        case "1", "easy", "简单":
            return .easy
        default:
            return .medium
        }
    }
}
