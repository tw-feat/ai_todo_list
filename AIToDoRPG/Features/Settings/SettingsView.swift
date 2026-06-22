import SwiftUI

private enum SettingsDestination: Hashable {
    case aiProfiles
    case userContext
}

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @AppStorage(AppTheme.visualStyleKey) private var visualStyleRaw = AppVisualStyle.phantomRed.rawValue
    @State private var navigationPath: [SettingsDestination] = []
    #if DEBUG
    @State private var debugPromptTarget: PromptEditTarget?
    @State private var debugAIProfile: AIProviderProfile?
    @State private var didDebugOpenPromptEditor = false
    @State private var didDebugOpenAIProfileEditor = false
    @State private var didDebugOpenSettingsDestination = false
    #endif

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        visualStyleCard
                        NavigationLink(value: SettingsDestination.aiProfiles) {
                            SettingsRouteCard(
                                title: "AI 配置",
                                subtitle: aiRouteSubtitle,
                                icon: "sparkles.rectangle.stack.fill",
                                accent: AppTheme.red,
                                badges: aiRouteBadges
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(value: SettingsDestination.userContext) {
                            SettingsRouteCard(
                                title: "用户画像",
                                subtitle: userContextRouteSubtitle,
                                icon: "person.text.rectangle.fill",
                                accent: AppTheme.teal,
                                badges: userContextRouteBadges
                            )
                        }
                        .buttonStyle(.plain)

                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: SettingsDestination.self) { destination in
                switch destination {
                case .aiProfiles:
                    AIProfilesListView()
                        .environmentObject(store)
                case .userContext:
                    UserContextSettingsView()
                        .environmentObject(store)
                }
            }
            #if DEBUG
            .fullScreenCover(item: $debugPromptTarget) { target in
                PromptEditorView(target: target)
                    .environmentObject(store)
            }
            .fullScreenCover(item: $debugAIProfile) { profile in
                AIProfileEditorView(profile: profile)
                    .environmentObject(store)
            }
            .task {
                openDebugSettingsDestinationIfRequested()
                openDebugPromptEditorIfRequested()
                openDebugAIProfileEditorIfRequested()
            }
            #endif
        }
    }

    #if DEBUG
    private func openDebugSettingsDestinationIfRequested() {
        guard !didDebugOpenSettingsDestination else { return }
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--ai-todo-debug-open-ai-profiles-list") {
            didDebugOpenSettingsDestination = true
            navigationPath = [.aiProfiles]
        } else if arguments.contains("--ai-todo-debug-open-user-context-list") {
            didDebugOpenSettingsDestination = true
            navigationPath = [.userContext]
        }
    }

    private func openDebugPromptEditorIfRequested() {
        guard !didDebugOpenPromptEditor else { return }
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--ai-todo-debug-open-explicit-prompt") {
            didDebugOpenPromptEditor = true
            debugPromptTarget = .explicit(store.userContextProfile.explicitPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? PromptEditTarget.explicitSample : store.userContextProfile.explicitPrompt)
        } else if arguments.contains("--ai-todo-debug-open-learned-prompt") {
            didDebugOpenPromptEditor = true
            debugPromptTarget = .learned(store.userContextProfile.learnedPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? PromptEditTarget.learnedSample : store.userContextProfile.learnedPrompt)
        }
    }

    private func openDebugAIProfileEditorIfRequested() {
        guard !didDebugOpenAIProfileEditor else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-ai-profile-editor") else { return }
        didDebugOpenAIProfileEditor = true
        debugAIProfile = AIProviderProfile(
            id: UUID(uuidString: "99999999-9999-4999-8999-999999999999") ?? UUID(),
            configuration: AIProviderPreset.deepSeek.defaultConfiguration,
            isEnabled: true,
            sortOrder: 0
        )
    }
    #endif

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionBanner(title: "设置")
            Text("首页只放入口：画风、AI 配置和用户画像。详细配置进入二级页编辑。")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(AppTheme.ivory)
    }

    private var visualStyleCard: some View {
        let selectedStyle = AppTheme.visualStyle

        return VStack(alignment: .leading, spacing: 14) {
            Label("画风选择", systemImage: "paintpalette.fill")
                .font(.title3.weight(.black))
            Text("使用原创的都市菜单语言，不复制原作素材；只借鉴节奏、对比和色彩方向。")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ForEach(AppVisualStyle.allCases) { style in
                    Button {
                        visualStyleRaw = style.rawValue
                    } label: {
                        VisualStyleOption(style: style, isSelected: selectedStyle == style)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .settingsCard()
    }

    private var aiRouteSubtitle: String {
        let enabled = store.aiProfiles.filter(\.isEnabled).count
        if store.aiProfiles.isEmpty {
            return "还没有自定义服务；AI 会使用本地规则生成。"
        }
        return "\(store.aiProfiles.count) 个服务 · \(enabled) 个启用 · 成功者优先生成"
    }

    private var aiRouteBadges: [SettingsRouteBadge] {
        let ready = store.aiProfiles.filter { $0.connectionState == .success }.count
        let enabled = store.aiProfiles.filter(\.isEnabled).count
        let accessKeys = store.aiCredentialStatuses.values.filter(\.hasAccessKey).count
        return [
            SettingsRouteBadge(title: "READY", value: "\(ready)", color: ready > 0 ? AppTheme.teal : AppTheme.black.opacity(0.38)),
            SettingsRouteBadge(title: "ON", value: "\(enabled)", color: AppTheme.red),
            SettingsRouteBadge(title: "AK", value: "\(accessKeys)", color: AppTheme.yellow, foreground: AppTheme.black)
        ]
    }

    private var userContextRouteSubtitle: String {
        let explicitReady = !store.userContextProfile.explicitPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let learnedReady = !store.userContextProfile.learnedPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        switch (explicitReady, learnedReady) {
        case (true, true):
            return "显式画像和本地学习画像都已维护。"
        case (true, false):
            return "显式画像已维护；隐式画像会随使用自动生成。"
        case (false, true):
            return "隐式画像已有记录；建议补充显式偏好。"
        case (false, false):
            return "还没有画像；可以先写作息、偏好和限制。"
        }
    }

    private var userContextRouteBadges: [SettingsRouteBadge] {
        let explicitReady = !store.userContextProfile.explicitPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let learnedReady = !store.userContextProfile.learnedPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return [
            SettingsRouteBadge(title: "EXPLICIT", value: explicitReady ? "OK" : "EMPTY", color: explicitReady ? AppTheme.red : AppTheme.black.opacity(0.38)),
            SettingsRouteBadge(title: "LEARNED", value: learnedReady ? "OK" : "EMPTY", color: learnedReady ? AppTheme.teal : AppTheme.black.opacity(0.38))
        ]
    }
}

private struct SettingsRouteBadge: Identifiable {
    let id = UUID()
    let title: String
    let value: String
    let color: Color
    var foreground: Color = AppTheme.ivory
}

private struct SettingsRouteCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color
    var badges: [SettingsRouteBadge] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 12) {
                ZStack {
                    accent
                        .clipShape(UnevenRoundedRectangle(
                            topLeadingRadius: 3,
                            bottomLeadingRadius: 12,
                            bottomTrailingRadius: 3,
                            topTrailingRadius: 12
                        ))
                        .rotationEffect(.degrees(-3))
                    Image(systemName: icon)
                        .font(.title3.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                }
                .frame(width: 42, height: 42)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline.weight(.black))
                    Text(subtitle)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.secondary)
            }

            if !badges.isEmpty {
                HStack(spacing: 7) {
                    ForEach(badges) { badge in
                        SettingsRouteBadgeView(badge: badge)
                    }
                }
            }
        }
        .foregroundStyle(AppTheme.black)
        .settingsCard()
        .overlay(alignment: .topTrailing) {
            Text("OPEN")
                .font(.caption2.weight(.black))
                .foregroundStyle(accent.opacity(0.72))
                .rotationEffect(.degrees(7))
                .padding(.top, 7)
                .padding(.trailing, 12)
        }
    }
}

private struct SettingsRouteBadgeView: View {
    let badge: SettingsRouteBadge

    var body: some View {
        HStack(spacing: 4) {
            Text(badge.title)
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle(badge.foreground)
            Text(badge.value)
                .font(.caption2.monospacedDigit().weight(.black))
                .foregroundStyle(badge.foreground)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.72)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(badge.color, in: SlantedSettingsShape(slant: 6))
        .overlay {
            SlantedSettingsShape(slant: 6)
                .stroke(AppTheme.black.opacity(0.10), lineWidth: 1)
        }
    }
}

private struct SettingsHeaderActionButton: View {
    let title: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.caption.weight(.black))
            Text(title)
                .font(.caption.monospaced().weight(.black))
        }
        .foregroundStyle(AppTheme.ivory)
        .frame(width: 88, height: 38)
        .background {
            SlantedSettingsShape(slant: 10)
                .fill(color)
                .shadow(color: .black.opacity(0.32), radius: 0, x: 4, y: 4)
        }
        .overlay {
            SlantedSettingsShape(slant: 10)
                .stroke(AppTheme.ivory.opacity(0.14), lineWidth: 1.2)
        }
        .rotationEffect(.degrees(-1.4))
    }
}

private struct SettingsCloseButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.black))
                Text(title)
                    .font(.caption.monospaced().weight(.black))
            }
            .foregroundStyle(AppTheme.black)
            .frame(width: 88, height: 38)
            .background {
                SlantedSettingsShape(slant: -10)
                    .fill(AppTheme.yellow)
                    .shadow(color: .black.opacity(0.32), radius: 0, x: 4, y: 4)
            }
            .overlay {
                SlantedSettingsShape(slant: -10)
                    .stroke(AppTheme.black, lineWidth: 2)
            }
            .rotationEffect(.degrees(1.2))
        }
        .buttonStyle(.plain)
    }
}

private struct VisualStyleOption: View {
    let style: AppVisualStyle
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(style.accentWord)
                    .font(.caption2.weight(.black))
                    .foregroundStyle(style.palette.yellow)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(style.palette.panel)
                    .clipShape(Capsule())
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? style.palette.red : .secondary)
            }
            Text(style.displayName)
                .font(.headline.weight(.black))
            Text(style.subtitle)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .lineLimit(3)
            HStack(spacing: 5) {
                Circle().fill(style.palette.black)
                Circle().fill(style.palette.red)
                Circle().fill(style.palette.yellow)
                Circle().fill(style.palette.blue)
            }
            .frame(height: 14)
        }
        .foregroundStyle(style.palette.black)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.palette.ivory)
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: 4,
            bottomLeadingRadius: 16,
            bottomTrailingRadius: 4,
            topTrailingRadius: 16
        ))
        .overlay {
            UnevenRoundedRectangle(
                topLeadingRadius: 4,
                bottomLeadingRadius: 16,
                bottomTrailingRadius: 4,
                topTrailingRadius: 16
            )
            .stroke(isSelected ? style.palette.red : .clear, lineWidth: 3)
        }
    }
}

private struct AIProfilesListView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var editingProfile: AIProviderProfile?

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    aiProfilesHeader

                    let profiles = store.aiProfiles.sortedForUse()
                    if profiles.isEmpty {
                        aiProfilesEmptyCard
                    } else {
                        ForEach(profiles) { profile in
                            Button {
                                editingProfile = profile
                            } label: {
                                AIProfileRow(
                                    profile: profile,
                                    credentialStatus: store.aiCredentialStatuses[profile.id] ?? .empty
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(18)
                .padding(.bottom, 28)
            }
        }
        .navigationBarHidden(true)
        .fullScreenCover(item: $editingProfile) { profile in
            AIProfileEditorView(profile: profile)
                .environmentObject(store)
        }
    }

    private var aiProfilesHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                SectionBanner(title: "AI SERVICES")
                Text("AI 配置")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.ivory)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                Text("生成时按可用状态依次尝试。哪个请求成功，就使用哪个服务。")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.ivory.opacity(0.66))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            VStack(spacing: 8) {
                addProfileMenu
                SettingsCloseButton(title: "CLOSE") {
                    dismiss()
                }
            }
        }
    }

    private var aiProfilesEmptyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.title2.weight(.black))
                    .foregroundStyle(AppTheme.red)
                VStack(alignment: .leading, spacing: 3) {
                    Text("还没有 AI 服务")
                        .font(.headline.weight(.black))
                    Text("点击右上 ADD，添加 DeepSeek / OpenAI-compatible / 自定义服务。")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }

            Text("不配置也可以继续用本地规则生成；配置后会按 READY 优先尝试。")
                .font(.caption.weight(.bold))
                .foregroundStyle(.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
        .settingsCard()
        .overlay(alignment: .topTrailing) {
            Text("LOCAL OK")
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle(AppTheme.red.opacity(0.36))
                .rotationEffect(.degrees(8))
                .padding(.top, 10)
                .padding(.trailing, 14)
        }
    }

    private var addProfileMenu: some View {
        Menu {
            ForEach(AIProviderPreset.allCases) { preset in
                Button {
                    var configuration = preset.defaultConfiguration
                    if preset == .custom {
                        configuration = AIProviderConfiguration.default
                    }
                    editingProfile = AIProviderProfile(
                        configuration: configuration,
                        isEnabled: true,
                        sortOrder: store.aiProfiles.count
                    )
                } label: {
                    Label(preset.displayName, systemImage: "plus.circle")
                }
            }
        } label: {
            SettingsHeaderActionButton(title: "ADD", icon: "plus", color: AppTheme.red)
        }
        .accessibilityLabel("添加 AI 配置")
    }
}

private struct UserContextSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var editingPrompt: PromptEditTarget?

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    userContextHeader

                    promptPreview(
                        title: "显式画像",
                        subtitle: "你主动描述自己的作息、偏好、限制和常见任务。",
                        text: store.userContextProfile.explicitPrompt,
                        action: { editingPrompt = .explicit(store.userContextProfile.explicitPrompt) }
                    )

                    promptPreview(
                        title: "隐式画像",
                        subtitle: "根据你生成计划和完成任务的时间自动维护，也可以手动修。",
                        text: store.userContextProfile.learnedPrompt,
                        action: { editingPrompt = .learned(store.userContextProfile.learnedPrompt) }
                    )
                }
                .padding(18)
                .padding(.bottom, 28)
            }
        }
        .navigationBarHidden(true)
        .fullScreenCover(item: $editingPrompt) { target in
            PromptEditorView(target: target)
                .environmentObject(store)
        }
    }

    private var userContextHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                SectionBanner(title: "PROFILE PROMPT", color: AppTheme.teal)
                Text("用户画像")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.ivory)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                Text("维护给 AI 用的生活偏好文本：一份你显式写，一份 App 根据使用习惯持续生成。")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.ivory.opacity(0.66))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            SettingsCloseButton(title: "CLOSE") {
                dismiss()
            }
        }
    }

    private func promptPreview(title: String, subtitle: String, text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    AppTheme.red
                        .clipShape(SlantedSettingsShape(slant: 8))
                        .shadow(color: AppTheme.black.opacity(0.22), radius: 0, x: 3, y: 3)
                    Image(systemName: title == "显式画像" ? "square.and.pencil" : "brain.head.profile")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                }
                .frame(width: 42, height: 38)
                .rotationEffect(.degrees(-3))

                VStack(alignment: .leading, spacing: 5) {
                    Text(title == "显式画像" ? "EXPLICIT" : "LEARNED")
                        .font(.caption2.monospaced().weight(.black))
                        .tracking(1.2)
                        .foregroundStyle(AppTheme.ivory)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(title == "显式画像" ? AppTheme.red : AppTheme.teal, in: SlantedSettingsShape(slant: 6))
                        .rotationEffect(.degrees(-2))
                    Text(title)
                        .font(.headline.weight(.black))
                    Text(subtitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "尚未维护，点击编辑。" : text)
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .lineLimit(5)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(AppTheme.black)
            .settingsCard()
        }
        .buttonStyle(.plain)
    }
}

private struct AIProfileRow: View {
    let profile: AIProviderProfile
    let credentialStatus: AICredentialStatus

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                profile.connectionState.color
                    .clipShape(SlantedSettingsShape(slant: 9))
                    .shadow(color: AppTheme.black.opacity(0.22), radius: 0, x: 3, y: 3)
                Image(systemName: profile.providerPreset.symbolName)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
            }
            .frame(width: 46, height: 42)
            .rotationEffect(.degrees(-3))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(profile.connectionState == .success ? "READY" : (profile.connectionState == .failed ? "FAILED" : "UNKNOWN"))
                        .font(.caption2.monospaced().weight(.black))
                        .tracking(1.1)
                        .foregroundStyle(AppTheme.ivory)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(profile.connectionState.color, in: SlantedSettingsShape(slant: 6))
                        .rotationEffect(.degrees(-2))
                    Text(profile.displayName)
                        .font(.headline.weight(.black))
                        .lineLimit(1)
                    if !profile.isEnabled {
                        Text("停用")
                            .font(.caption2.weight(.black))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.gray.opacity(0.18))
                            .clipShape(Capsule())
                    }
                }
                Text("\(profile.configuration.trimmedModel.isEmpty ? "未填模型" : profile.configuration.trimmedModel) · \(profile.connectionState.displayName)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    CredentialStatusPill(title: "AK", isSaved: credentialStatus.hasAccessKey)
                    if credentialStatus.hasSecretKey {
                        CredentialStatusPill(title: "SK", isSaved: true)
                    }
                }
            }

            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.black))
                .foregroundStyle(.secondary)
        }
        .settingsCard()
        .overlay(alignment: .topTrailing) {
            Text(profile.isEnabled ? "ENABLED" : "OFF")
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle((profile.isEnabled ? AppTheme.red : Color.gray).opacity(0.42))
                .rotationEffect(.degrees(8))
                .padding(.top, 10)
                .padding(.trailing, 14)
        }
    }
}

private struct AIProfileEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AIProviderProfile
    @State private var accessKey = ""
    @State private var secretKey = ""
    @State private var showsAdvancedHeaders = false

    init(profile: AIProviderProfile) {
        _draft = State(initialValue: profile)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        AIProfileEditorHeader(profile: draft) {
                            dismiss()
                        }
                        summaryCard
                        providerPresetMenu
                        formCard
                        credentialCard
                    }
                    .padding(18)
                    .padding(.bottom, 124)
                }
            }
            .safeAreaInset(edge: .bottom) {
                AIProfileEditorDock(
                    isTesting: store.isTestingAIConnection,
                    canTest: draft.isEnabled,
                    cancel: { dismiss() },
                    save: {
                        save()
                        dismiss()
                    },
                    test: {
                        save()
                        Task { await store.testAIConnection(profileID: draft.id) }
                    }
                )
            }
            .navigationBarHidden(true)
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(draft.displayName)
                        .font(.title2.weight(.black))
                    Text("AK/SK 只写入 Keychain，保存后不回显；留空表示不修改已保存的 Key。")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $draft.isEnabled)
                    .labelsHidden()
                    .tint(AppTheme.red)
            }

            let status = store.aiCredentialStatuses[draft.id] ?? .empty
            HStack(spacing: 8) {
                StatusBadge(state: draft.connectionState)
                CredentialStatusPill(title: "AK", isSaved: status.hasAccessKey)
                CredentialStatusPill(title: "SK", isSaved: status.hasSecretKey)
            }
        }
        .settingsCard()
    }

    private var providerPresetMenu: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("供应商预设")
                .font(.caption.weight(.black))
                .foregroundStyle(.secondary)
            Menu {
                ForEach(AIProviderPreset.allCases) { preset in
                    Button {
                        if preset == .custom {
                            draft.configuration.providerName = "自定义 AI"
                        } else {
                            draft.configuration = draft.configuration.applying(preset)
                        }
                    } label: {
                        Label(preset.displayName, systemImage: preset == draft.providerPreset ? "checkmark.circle.fill" : "circle")
                    }
                }
            } label: {
                HStack {
                    Label(draft.providerPreset.displayName, systemImage: draft.providerPreset.symbolName)
                        .font(.headline.weight(.black))
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.black))
                        .foregroundStyle(.secondary)
                }
                .foregroundStyle(AppTheme.black)
                .padding(12)
                .background(AppTheme.black.opacity(0.06))
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 12, bottomTrailingRadius: 3, topTrailingRadius: 12))
                .overlay {
                    UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 12, bottomTrailingRadius: 3, topTrailingRadius: 12)
                        .stroke(AppTheme.black.opacity(0.16), lineWidth: 1.5)
                }
            }
        }
        .settingsCard()
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SettingsTextField(title: "服务名", placeholder: "例如：DeepSeek", text: $draft.configuration.providerName)
            SettingsTextField(title: "Base URL", placeholder: "https://api.example.com/v1", text: $draft.configuration.baseURLString, keyboardType: .URL)
            SettingsTextField(title: "模型", placeholder: "例如：deepseek-v4-flash", text: $draft.configuration.model)

            DisclosureGroup(isExpanded: $showsAdvancedHeaders) {
                VStack(spacing: 12) {
                    Toggle("AK 使用 Bearer Token", isOn: $draft.configuration.sendsAccessKeyAsBearerToken)
                        .tint(AppTheme.red)
                        .font(.subheadline.weight(.bold))
                    if !draft.configuration.sendsAccessKeyAsBearerToken {
                        SettingsTextField(title: "AK Header", placeholder: "Authorization / X-API-Key", text: $draft.configuration.accessKeyHeaderName)
                    }
                    SettingsTextField(title: "SK Header", placeholder: "X-Secret-Key", text: $draft.configuration.secretKeyHeaderName)
                }
                .padding(.top, 8)
            } label: {
                Label("高级 Header 设置", systemImage: "slider.horizontal.3")
                    .font(.headline.weight(.black))
            }
        }
        .settingsCard()
    }

    private var credentialCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SecureInputField(
                title: "Access Key / AK",
                placeholder: (store.aiCredentialStatuses[draft.id]?.hasAccessKey == true) ? "AK 已保存，留空不修改" : "粘贴 AK 或 API Key",
                text: $accessKey
            )
            SecureInputField(
                title: "Secret Key / SK（可选）",
                placeholder: (store.aiCredentialStatuses[draft.id]?.hasSecretKey == true) ? "SK 已保存，留空不修改" : "如果服务需要 SK，就填这里",
                text: $secretKey
            )

            if store.aiProfiles.contains(where: { $0.id == draft.id }) {
                Button(role: .destructive) {
                    store.deleteAIProfile(draft.id)
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash")
                        Text("删除这个配置")
                    }
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AppTheme.red, in: SlantedSettingsShape(slant: -12))
                        .overlay {
                            SlantedSettingsShape(slant: -12)
                                .stroke(AppTheme.black.opacity(0.18), lineWidth: 1.5)
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .settingsCard()
    }

    private func save() {
        store.saveAIProfile(draft, accessKey: accessKey, secretKey: secretKey)
        accessKey = ""
        secretKey = ""
    }
}

private struct AIProfileEditorHeader: View {
    let profile: AIProviderProfile
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionBanner(title: "AI SERVICE EDIT", color: AppTheme.red)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("AI 配置")
                            .font(.system(size: 42, weight: .black, design: .rounded))
                            .foregroundStyle(AppTheme.ivory)
                        Text(profile.providerPreset.displayName.uppercased())
                            .font(.caption.monospaced().weight(.black))
                            .foregroundStyle(AppTheme.ivory)
                            .lineLimit(1)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(profile.connectionState.color, in: SlantedSettingsShape(slant: 7))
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
                    .background(AppTheme.panel, in: SlantedSettingsShape(slant: -8))
                    .overlay {
                        SlantedSettingsShape(slant: -8)
                            .stroke(AppTheme.ivory.opacity(0.82), lineWidth: 2)
                    }
                }
                .buttonStyle(.plain)
            }

            Text("这里只保存服务配置和凭证状态。AK/SK 写入 Keychain，保存后不回显；生成任务时按可用状态依次尝试。")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct AIProfileEditorDock: View {
    let isTesting: Bool
    let canTest: Bool
    let cancel: () -> Void
    let save: () -> Void
    let test: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: cancel) {
                    Text("取消")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                        .frame(width: 94, height: 52)
                        .background(AppTheme.panel, in: SlantedSettingsShape(slant: -12))
                        .overlay {
                            SlantedSettingsShape(slant: -12)
                                .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
                        }
                }
                .buttonStyle(.plain)

                Button(action: test) {
                    Group {
                        if isTesting {
                            ProgressView()
                                .tint(AppTheme.black)
                        } else {
                            Label("保存并测试", systemImage: "network")
                        }
                    }
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background((canTest && !isTesting) ? AppTheme.yellow : AppTheme.yellow.opacity(0.45), in: SlantedSettingsShape(slant: -12))
                }
                .buttonStyle(.plain)
                .disabled(!canTest || isTesting)

                Button(action: save) {
                    Label("保存", systemImage: "checkmark.seal.fill")
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(AppTheme.red, in: SlantedSettingsShape(slant: 14))
                }
                .buttonStyle(.plain)
            }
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
}

private enum PromptEditTarget: Identifiable {
    case explicit(String)
    case learned(String)

    var id: String {
        switch self {
        case .explicit: "explicit"
        case .learned: "learned"
        }
    }

    var title: String {
        switch self {
        case .explicit: "编辑显式画像"
        case .learned: "编辑隐式画像"
        }
    }

    var displayTitle: String {
        switch self {
        case .explicit: "显式画像"
        case .learned: "隐式画像"
        }
    }

    var kindLabel: String {
        switch self {
        case .explicit: "EXPLICIT"
        case .learned: "LEARNED"
        }
    }

    var accent: Color {
        switch self {
        case .explicit: AppTheme.red
        case .learned: AppTheme.teal
        }
    }

    var icon: String {
        switch self {
        case .explicit: "square.and.pencil"
        case .learned: "brain.head.profile"
        }
    }

    var placeholder: String {
        switch self {
        case .explicit:
            "例如：我通常 9:00 上班，18:30 下班；晚上更适合运动；不要把一天排满，给我留 20% 缓冲。"
        case .learned:
            "例如：你常在 8:30 左右生成计划；工作类任务多在下午完成；运动任务更适合晚饭前。"
        }
    }

    #if DEBUG
    static let explicitSample = "我通常 9:00 上班，18:30 下班。上午适合处理高专注工作，晚上可以安排运动或生活整理。不要把一天排满，默认保留 20% 缓冲。"
    static let learnedSample = "你常在 8:30 左右生成当天计划；工作类任务常在 14:00～17:00 完成；体魄任务在 19:00 前后更容易完成。"
    #endif

    var initialText: String {
        switch self {
        case .explicit(let text), .learned(let text):
            text
        }
    }
}

private struct PromptEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let target: PromptEditTarget
    @State private var text: String

    init(target: PromptEditTarget) {
        self.target = target
        _text = State(initialValue: target.initialText)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        PromptEditorHeader(target: target) {
                            dismiss()
                        }

                        PromptGuideCard(target: target, helpText: helpText)

                        promptTextCard
                    }
                    .padding(18)
                    .padding(.bottom, 112)
                }
            }
            .safeAreaInset(edge: .bottom) {
                PromptEditorDock(
                    canSave: true,
                    cancel: { dismiss() },
                    save: {
                        save()
                        dismiss()
                    }
                )
            }
            .navigationBarHidden(true)
        }
    }

    private var promptTextCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("PROMPT TEXT", systemImage: "text.alignleft")
                    .font(.caption.monospaced().weight(.black))
                    .tracking(1.2)
                    .foregroundStyle(AppTheme.black.opacity(0.72))
                Spacer()
                Text("\(text.trimmingCharacters(in: .whitespacesAndNewlines).count) 字")
                    .font(.caption2.monospacedDigit().weight(.black))
                    .foregroundStyle(target.accent)
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(AppTheme.black)
                    .font(.body.weight(.semibold))
                    .padding(12)
                    .frame(minHeight: 330)
                    .background(AppTheme.ivory)

                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(target.placeholder)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppTheme.black.opacity(0.35))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 20)
                        .allowsHitTesting(false)
                }
            }
            .clipShape(SlantedSettingsShape(slant: 18))
            .overlay {
                SlantedSettingsShape(slant: 18)
                    .stroke(AppTheme.black, lineWidth: 3)
            }
            .shadow(color: AppTheme.black.opacity(0.32), radius: 0, x: 6, y: 6)
        }
        .padding(16)
        .background(AppTheme.ivory, in: SlantedSettingsShape(slant: -16))
        .overlay {
            SlantedSettingsShape(slant: -16)
                .stroke(AppTheme.black, lineWidth: 3)
        }
        .shadow(color: AppTheme.black.opacity(0.34), radius: 0, x: 6, y: 6)
    }

    private var helpText: String {
        switch target {
        case .explicit:
            "写你希望 AI 长期知道的偏好，例如工作时间、运动习惯、不要排太满、常见任务。"
        case .learned:
            "这份文本由 App 基于使用习惯生成，也可以手动修正；后续完成任务时会继续更新。"
        }
    }

    private func save() {
        switch target {
        case .explicit:
            store.saveUserContext(explicitPrompt: text)
        case .learned:
            store.saveUserContext(learnedPrompt: text)
        }
    }
}

private struct PromptEditorHeader: View {
    let target: PromptEditTarget
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionBanner(title: "PROMPT EDIT", color: target.accent)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(target.displayTitle)
                            .font(.system(size: 42, weight: .black, design: .rounded))
                            .foregroundStyle(AppTheme.ivory)
                        Text(target.kindLabel)
                            .font(.caption.monospaced().weight(.black))
                            .foregroundStyle(AppTheme.black)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(target.accent, in: SlantedSettingsShape(slant: 7))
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
                    .background(AppTheme.panel, in: SlantedSettingsShape(slant: -8))
                    .overlay {
                        SlantedSettingsShape(slant: -8)
                            .stroke(AppTheme.ivory.opacity(0.82), lineWidth: 2)
                    }
                }
                .buttonStyle(.plain)
            }

            Text("这不是聊天记录，而是 AI 排程时会读取的长期背景。写得越像“生活规则”，生成计划越稳。")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PromptGuideCard: View {
    let target: PromptEditTarget
    let helpText: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                target.accent
                    .clipShape(SlantedSettingsShape(slant: 10))
                    .shadow(color: AppTheme.black.opacity(0.24), radius: 0, x: 3, y: 3)
                Image(systemName: target.icon)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
            }
            .frame(width: 48, height: 44)
            .rotationEffect(.degrees(-4))

            VStack(alignment: .leading, spacing: 5) {
                Text(target.kindLabel)
                    .font(.caption2.monospaced().weight(.black))
                    .tracking(1.4)
                    .foregroundStyle(AppTheme.ivory)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(target.accent, in: SlantedSettingsShape(slant: 7))
                    .rotationEffect(.degrees(-2))
                Text(helpText)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.black.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .settingsCard()
    }
}

private struct PromptEditorDock: View {
    let canSave: Bool
    let cancel: () -> Void
    let save: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: cancel) {
                Text("取消")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(AppTheme.panel)
                    .clipShape(SlantedSettingsShape(slant: -12))
                    .overlay {
                        SlantedSettingsShape(slant: -12)
                            .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 1.2)
                    }
            }
            .buttonStyle(.plain)

            Button(action: save) {
                Label("保存画像", systemImage: "checkmark.seal.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(canSave ? AppTheme.red : AppTheme.red.opacity(0.42))
                    .clipShape(SlantedSettingsShape(slant: 14))
                    .overlay {
                        SlantedSettingsShape(slant: 14)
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
}

private struct SettingsTextField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.black))
                .foregroundStyle(.secondary)
            ZStack(alignment: .leading) {
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(placeholder)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppTheme.black.opacity(0.32))
                        .padding(.horizontal, 12)
                        .allowsHitTesting(false)
                }
                TextField("", text: $text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(keyboardType)
                    .textFieldStyle(.plain)
                    .foregroundStyle(AppTheme.black)
                    .font(.body.weight(.semibold))
                    .padding(12)
            }
            .background(AppTheme.black.opacity(0.06))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 12, bottomTrailingRadius: 3, topTrailingRadius: 12))
            .overlay {
                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 12, bottomTrailingRadius: 3, topTrailingRadius: 12)
                    .stroke(AppTheme.black.opacity(0.16), lineWidth: 1.5)
            }
        }
    }
}

private struct SecureInputField: View {
    let title: String
    let placeholder: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.black))
                .foregroundStyle(.secondary)
            ZStack(alignment: .leading) {
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(placeholder)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppTheme.black.opacity(0.32))
                        .padding(.horizontal, 12)
                        .allowsHitTesting(false)
                }
                SecureField("", text: $text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.plain)
                    .foregroundStyle(AppTheme.black)
                    .font(.body.weight(.semibold))
                    .padding(12)
            }
            .background(AppTheme.black.opacity(0.06))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 12, bottomTrailingRadius: 3, topTrailingRadius: 12))
            .overlay {
                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 12, bottomTrailingRadius: 3, topTrailingRadius: 12)
                    .stroke(AppTheme.black.opacity(0.16), lineWidth: 1.5)
            }
        }
    }
}

private struct CredentialStatusPill: View {
    let title: String
    let isSaved: Bool

    var body: some View {
        Label(isSaved ? "\(title) 已保存" : "\(title) 未保存", systemImage: isSaved ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
            .font(.caption2.weight(.black))
            .foregroundStyle(isSaved ? AppTheme.teal : .orange)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(AppTheme.black.opacity(0.08))
            .clipShape(Capsule())
    }
}

private struct StatusBadge: View {
    let state: AIConnectionState

    var body: some View {
        Label(state.displayName, systemImage: state.symbolName)
            .font(.caption2.weight(.black))
            .foregroundStyle(state.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(state.color.opacity(0.14))
            .clipShape(Capsule())
    }
}

private extension AIConnectionState {
    var symbolName: String {
        switch self {
        case .unknown: "questionmark.circle.fill"
        case .success: "checkmark.seal.fill"
        case .failed: "xmark.octagon.fill"
        }
    }

    var color: Color {
        switch self {
        case .unknown: .gray
        case .success: AppTheme.teal
        case .failed: .orange
        }
    }
}

private extension AIProviderPreset {
    var symbolName: String {
        switch self {
        case .openAI: "sparkles"
        case .deepSeek: "wand.and.stars"
        case .qwen: "cloud.fill"
        case .zhipu: "brain.head.profile"
        case .custom: "slider.horizontal.3"
        }
    }
}

private extension View {
    func settingsCard() -> some View {
        ZStack {
            UnevenRoundedRectangle(
                topLeadingRadius: 5,
                bottomLeadingRadius: 18,
                bottomTrailingRadius: 5,
                topTrailingRadius: 18
            )
            .fill(AppTheme.black)
            .offset(x: 5, y: 5)
            .opacity(0.9)

            self
                .foregroundStyle(AppTheme.black)
                .padding(16)
                .background(AppTheme.ivory)
                .clipShape(UnevenRoundedRectangle(
                    topLeadingRadius: 5,
                    bottomLeadingRadius: 18,
                    bottomTrailingRadius: 5,
                    topTrailingRadius: 18
                ))
                .overlay {
                    UnevenRoundedRectangle(
                        topLeadingRadius: 5,
                        bottomLeadingRadius: 18,
                        bottomTrailingRadius: 5,
                        topTrailingRadius: 18
                    )
                    .stroke(AppTheme.black.opacity(0.22), lineWidth: 1.5)
                }
        }
        .padding(.bottom, 5)
    }
}

private struct SlantedSettingsShape: Shape {
    var slant: CGFloat = 8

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
