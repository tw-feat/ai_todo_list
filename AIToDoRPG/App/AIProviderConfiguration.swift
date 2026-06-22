import Foundation

struct AIProviderConfiguration: Codable, Equatable, Sendable {
    var isEnabled: Bool
    var providerName: String
    var baseURLString: String
    var model: String
    var sendsAccessKeyAsBearerToken: Bool
    var accessKeyHeaderName: String
    var secretKeyHeaderName: String

    init(
        isEnabled: Bool = false,
        providerName: String = "自定义 AI",
        baseURLString: String = "https://api.example.com/v1",
        model: String = "",
        sendsAccessKeyAsBearerToken: Bool = true,
        accessKeyHeaderName: String = "Authorization",
        secretKeyHeaderName: String = "X-Secret-Key"
    ) {
        self.isEnabled = isEnabled
        self.providerName = providerName
        self.baseURLString = baseURLString
        self.model = model
        self.sendsAccessKeyAsBearerToken = sendsAccessKeyAsBearerToken
        self.accessKeyHeaderName = accessKeyHeaderName
        self.secretKeyHeaderName = secretKeyHeaderName
    }

    static let defaultsKey = "ai-provider-configuration-v1"
    static let `default` = AIProviderConfiguration()

    var displayName: String {
        let cleaned = providerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "自定义 AI" : cleaned
    }

    var trimmedModel: String {
        model.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedAccessKeyHeaderName: String {
        accessKeyHeaderName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedSecretKeyHeaderName: String {
        secretKeyHeaderName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var chatCompletionsURL: URL? {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              !scheme.isEmpty,
              components.host != nil else {
            return nil
        }

        guard scheme == "https" || components.host == "localhost" || components.host == "127.0.0.1" else {
            return nil
        }

        var path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.isEmpty {
            path = "chat/completions"
        } else if !path.hasSuffix("chat/completions") {
            path += "/chat/completions"
        }
        components.path = "/" + path
        components.query = nil
        components.fragment = nil
        return components.url
    }

    func validate(credentials: AICredentials) throws {
        guard chatCompletionsURL != nil else { throw AIConfigurationError.invalidBaseURL }
        guard !trimmedModel.isEmpty else { throw AIConfigurationError.missingModel }
        guard !credentials.accessKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIConfigurationError.missingAccessKey
        }
        if !sendsAccessKeyAsBearerToken, trimmedAccessKeyHeaderName.isEmpty {
            throw AIConfigurationError.missingAccessKeyHeader
        }
        if !credentials.secretKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           trimmedSecretKeyHeaderName.isEmpty {
            throw AIConfigurationError.missingSecretKeyHeader
        }
    }
}

enum AIConnectionState: String, Codable, Equatable, Sendable {
    case unknown
    case success
    case failed

    var displayName: String {
        switch self {
        case .unknown: "未测试"
        case .success: "可用"
        case .failed: "失败"
        }
    }
}

struct AIProviderProfile: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var configuration: AIProviderConfiguration
    var isEnabled: Bool
    var sortOrder: Int
    var connectionState: AIConnectionState
    var lastTestMessage: String
    var lastTestedAt: Date?
    var lastSuccessfulAt: Date?

    init(
        id: UUID = UUID(),
        configuration: AIProviderConfiguration,
        isEnabled: Bool = true,
        sortOrder: Int = 0,
        connectionState: AIConnectionState = .unknown,
        lastTestMessage: String = "",
        lastTestedAt: Date? = nil,
        lastSuccessfulAt: Date? = nil
    ) {
        self.id = id
        self.configuration = configuration
        self.isEnabled = isEnabled
        self.sortOrder = sortOrder
        self.connectionState = connectionState
        self.lastTestMessage = lastTestMessage
        self.lastTestedAt = lastTestedAt
        self.lastSuccessfulAt = lastSuccessfulAt
    }

    static let defaultsKey = "ai-provider-profiles-v1"

    var displayName: String {
        configuration.displayName
    }

    var providerPreset: AIProviderPreset {
        AIProviderPreset.matching(configuration)
    }

    var supportRank: Int {
        switch connectionState {
        case .success: 0
        case .unknown: 1
        case .failed: 2
        }
    }
}

extension Array where Element == AIProviderProfile {
    func sortedForUse() -> [AIProviderProfile] {
        sorted { lhs, rhs in
            if lhs.isEnabled != rhs.isEnabled { return lhs.isEnabled && !rhs.isEnabled }
            if lhs.supportRank != rhs.supportRank { return lhs.supportRank < rhs.supportRank }
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
            return lhs.displayName < rhs.displayName
        }
    }
}

enum AIProviderPreset: String, CaseIterable, Identifiable, Sendable {
    case openAI
    case deepSeek
    case qwen
    case zhipu
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI: "OpenAI"
        case .deepSeek: "DeepSeek"
        case .qwen: "通义千问"
        case .zhipu: "智谱 GLM"
        case .custom: "自定义"
        }
    }

    var subtitle: String {
        switch self {
        case .openAI:
            "官方 API，默认走 Bearer Token。"
        case .deepSeek:
            "OpenAI-compatible，默认使用 deepseek-v4-flash。"
        case .qwen:
            "阿里云百炼北京地域，可手动改成其它地域。"
        case .zhipu:
            "智谱开放平台通用端点。"
        case .custom:
            "保留当前填写，适合私有网关或代理服务。"
        }
    }

    var defaultConfiguration: AIProviderConfiguration {
        switch self {
        case .openAI:
            AIProviderConfiguration(
                isEnabled: true,
                providerName: "OpenAI",
                baseURLString: "https://api.openai.com/v1",
                model: "gpt-5.4-mini",
                sendsAccessKeyAsBearerToken: true,
                accessKeyHeaderName: "Authorization",
                secretKeyHeaderName: "X-Secret-Key"
            )
        case .deepSeek:
            AIProviderConfiguration(
                isEnabled: true,
                providerName: "DeepSeek",
                baseURLString: "https://api.deepseek.com",
                model: "deepseek-v4-flash",
                sendsAccessKeyAsBearerToken: true,
                accessKeyHeaderName: "Authorization",
                secretKeyHeaderName: "X-Secret-Key"
            )
        case .qwen:
            AIProviderConfiguration(
                isEnabled: true,
                providerName: "通义千问",
                baseURLString: "https://dashscope.aliyuncs.com/compatible-mode/v1",
                model: "qwen-plus",
                sendsAccessKeyAsBearerToken: true,
                accessKeyHeaderName: "Authorization",
                secretKeyHeaderName: "X-Secret-Key"
            )
        case .zhipu:
            AIProviderConfiguration(
                isEnabled: true,
                providerName: "智谱 GLM",
                baseURLString: "https://open.bigmodel.cn/api/paas/v4",
                model: "glm-5.2",
                sendsAccessKeyAsBearerToken: true,
                accessKeyHeaderName: "Authorization",
                secretKeyHeaderName: "X-Secret-Key"
            )
        case .custom:
            .default
        }
    }

    static func matching(_ configuration: AIProviderConfiguration) -> AIProviderPreset {
        let baseURL = configuration.baseURLString.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let providerName = configuration.providerName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if baseURL.contains("api.openai.com") || providerName == "openai" {
            return .openAI
        }
        if baseURL.contains("api.deepseek.com") || providerName == "deepseek" {
            return .deepSeek
        }
        if baseURL.contains("dashscope") || providerName.contains("通义") || providerName.contains("qwen") {
            return .qwen
        }
        if baseURL.contains("bigmodel.cn") || providerName.contains("智谱") || providerName.contains("glm") {
            return .zhipu
        }
        return .custom
    }
}

extension AIProviderConfiguration {
    func applying(_ preset: AIProviderPreset) -> AIProviderConfiguration {
        guard preset != .custom else { return self }
        var value = preset.defaultConfiguration
        value.isEnabled = isEnabled || value.isEnabled
        return value
    }
}

struct AICredentials: Equatable, Sendable {
    var accessKey: String
    var secretKey: String
}

struct AICredentialStatus: Equatable, Sendable {
    var hasAccessKey: Bool
    var hasSecretKey: Bool

    static let empty = AICredentialStatus(hasAccessKey: false, hasSecretKey: false)
}

enum AIConfigurationError: LocalizedError, Equatable {
    case invalidBaseURL
    case missingModel
    case missingAccessKey
    case missingAccessKeyHeader
    case missingSecretKeyHeader

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            "请填写有效的 HTTPS Base URL，例如 https://api.example.com/v1。"
        case .missingModel:
            "请填写模型名称。"
        case .missingAccessKey:
            "请填写 Access Key / API Key。"
        case .missingAccessKeyHeader:
            "请填写 AK Header 名称，或开启 Bearer Token。"
        case .missingSecretKeyHeader:
            "请填写 SK Header 名称，或清空 Secret Key。"
        }
    }
}
