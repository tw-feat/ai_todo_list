import SwiftUI

struct CharacterView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.rootDockBottomReserve) private var rootDockBottomReserve
    @State private var isShowingQuarterHistory = false
    @State private var isShowingGrowthRules = false
    #if DEBUG
    @State private var didDebugScrollToStats = false
    @State private var didDebugOpenRules = false
    @State private var didDebugOpenQuarterHistory = false
    #endif

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 18) {
                            growthHeader
                            ratingHeader
                            FiveStatStarView(points: store.snapshot.profile.dimensionXP)
                                .frame(height: 245)
                                .padding(14)
                                .background {
                                    GrowthReportShape()
                                        .fill(AppTheme.ivory)
                                        .shadow(color: .black.opacity(0.34), radius: 0, x: 6, y: 6)
                                }
                                .overlay {
                                    GrowthReportShape()
                                        .stroke(AppTheme.black, lineWidth: 3)
                                }
                            statPanel
                                .id("growth-social-stats")
                        }
                        .padding(18)
                        .padding(.bottom, 36 + rootDockBottomReserve)
                    }
                    #if DEBUG
                    .task {
                        await debugScrollToStatsIfRequested(proxy: proxy)
                        debugOpenRulesIfRequested()
                        debugOpenQuarterHistoryIfRequested()
                    }
                    #endif
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $isShowingQuarterHistory) {
                QuarterHistoryView()
                    .environmentObject(store)
            }
            .sheet(isPresented: $isShowingGrowthRules) {
                GrowthRulesView()
                    .environmentObject(store)
            }
        }
    }

    #if DEBUG
    @MainActor
    private func debugScrollToStatsIfRequested(proxy: ScrollViewProxy) async {
        guard !didDebugScrollToStats else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-growth-stats") else { return }
        didDebugScrollToStats = true
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.easeInOut(duration: 0.2)) {
            proxy.scrollTo("growth-social-stats", anchor: .top)
        }
    }

    @MainActor
    private func debugOpenRulesIfRequested() {
        guard !didDebugOpenRules else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-growth-rules") else { return }
        didDebugOpenRules = true
        isShowingGrowthRules = true
    }

    @MainActor
    private func debugOpenQuarterHistoryIfRequested() {
        guard !didDebugOpenQuarterHistory else { return }
        guard ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-quarter-history") else { return }
        didDebugOpenQuarterHistory = true
        isShowingQuarterHistory = true
    }
    #endif

    private var growthHeader: some View {
        HStack(alignment: .bottom, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                SectionBanner(title: "GROWTH REPORT")
                Text("成长")
                    .font(.system(size: 46, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.ivory)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
                Text("\(store.currentQuarterKey) · \(store.overallRating) RATING · 剩余 \(store.quarterDaysRemaining) 天")
                    .font(.caption.monospacedDigit().weight(.black))
                    .foregroundStyle(AppTheme.ivory.opacity(0.68))
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }

            Spacer(minLength: 4)

            VStack(spacing: 8) {
                Button {
                    isShowingGrowthRules = true
                } label: {
                    GrowthHeaderButton(title: "RULE", icon: "questionmark.circle.fill", color: AppTheme.yellow)
                }
                .buttonStyle(.plain)

                Button {
                    isShowingQuarterHistory = true
                } label: {
                    GrowthHeaderButton(title: "LOG", icon: "clock.arrow.circlepath", color: AppTheme.red)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var ratingHeader: some View {
        let rating = store.overallRatingProgress
        let progress = store.levelProgress

        return ZStack(alignment: .topTrailing) {
            GrowthReportShape()
                .fill(AppTheme.panel.opacity(0.96))

            GeometryReader { geometry in
                Path { path in
                    let w = geometry.size.width
                    let h = geometry.size.height
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.47, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.28, y: h))
                    path.addLine(to: CGPoint(x: 0, y: h))
                    path.closeSubpath()
                }
                .fill(AppTheme.red.opacity(0.92))

                Path { path in
                    let w = geometry.size.width
                    let h = geometry.size.height
                    path.move(to: CGPoint(x: w * 0.72, y: 0))
                    path.addLine(to: CGPoint(x: w, y: 0))
                    path.addLine(to: CGPoint(x: w, y: h * 0.52))
                    path.addLine(to: CGPoint(x: w * 0.82, y: h))
                    path.addLine(to: CGPoint(x: w * 0.64, y: h))
                    path.closeSubpath()
                }
                .fill(AppTheme.ivory.opacity(0.06))
            }
            .clipShape(GrowthReportShape())

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        GrowthSlantedBadgeShape(slant: 18)
                            .fill(AppTheme.ivory)
                            .shadow(color: AppTheme.black.opacity(0.36), radius: 0, x: 5, y: 5)
                        Text(store.overallRating)
                            .font(.system(size: 74, weight: .black, design: .rounded))
                            .foregroundStyle(AppTheme.red)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(width: 116, height: 94)
                    .rotationEffect(.degrees(-4))

                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            Text("QUARTER REPORT")
                                .font(.caption.monospaced().weight(.black))
                                .foregroundStyle(AppTheme.yellow)
                            Spacer(minLength: 4)
                            Text("\(Int(rating.combined * 100))%")
                                .font(.caption.monospacedDigit().weight(.black))
                                .foregroundStyle(AppTheme.black)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(AppTheme.yellow, in: GrowthSlantedBadgeShape(slant: -8))
                        }

                        Text("LV. \(store.level)")
                            .font(.system(size: 34, weight: .black, design: .rounded))
                            .foregroundStyle(AppTheme.ivory)
                            .lineLimit(1)
                        Text("\(store.currentQuarterKey) · 剩余 \(store.quarterDaysRemaining) 天")
                            .font(.caption.monospacedDigit().weight(.black))
                            .foregroundStyle(AppTheme.ivory.opacity(0.66))
                        ProgressView(value: Double(progress.current), total: Double(progress.needed))
                            .tint(AppTheme.yellow)
                        Text("评级 = 五维50% + 积分50% · 兑换不扣")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(AppTheme.ivory.opacity(0.64))
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                }

                HStack(spacing: 8) {
                    GrowthMeter(title: "五维", value: rating.dimension, color: AppTheme.red)
                    GrowthMeter(title: "积分", value: rating.coins, color: AppTheme.yellow)
                    GrowthMeter(title: "综合", value: rating.combined, color: AppTheme.blue)
                }
            }
            .padding(16)

            GrowthReportShape()
                .stroke(AppTheme.ivory.opacity(0.18), lineWidth: 2)
        }
        .frame(maxWidth: .infinity)
    }

    private var statPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .lastTextBaseline) {
                SectionBanner(title: "SOCIAL STATS")
                Spacer()
                Text("五维明细")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.ivory.opacity(0.66))
            }

            ForEach(LifeDimension.allCases, id: \.self) { dimension in
                let points = store.snapshot.profile.dimensionXP[dimension, default: 0]
                let rank = QuarterClock.rank(for: points, dimension: dimension)
                GrowthDimensionTicket(dimension: dimension, points: points, rank: rank)
            }
        }
        .padding(.top, 2)
    }
}

private struct GrowthReportShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 8, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - 24, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + 30))
        path.addLine(to: CGPoint(x: rect.maxX - 10, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + 24, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - 22))
        path.closeSubpath()
        return path
    }
}

private struct GrowthSlantedBadgeShape: Shape {
    var slant: CGFloat = 12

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

private struct GrowthHeaderButton: View {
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
        .foregroundStyle(title == "RULE" ? AppTheme.black : AppTheme.ivory)
        .frame(width: 92, height: 38)
        .background {
            GrowthSlantedBadgeShape(slant: title == "RULE" ? 10 : -10)
                .fill(color)
                .shadow(color: .black.opacity(0.32), radius: 0, x: 4, y: 4)
        }
        .overlay {
            GrowthSlantedBadgeShape(slant: title == "RULE" ? 10 : -10)
                .stroke(AppTheme.ivory.opacity(title == "RULE" ? 0.0 : 0.14), lineWidth: 1.4)
        }
        .rotationEffect(.degrees(title == "RULE" ? -1.4 : 1.2))
    }
}

private struct GrowthMeter: View {
    let title: String
    let value: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Text(title)
                Spacer(minLength: 4)
                Text("\(Int(min(1, max(0, value)) * 100))%")
                    .monospacedDigit()
            }
            .font(.caption2.weight(.black))
            ProgressView(value: min(1, max(0, value)))
                .tint(color)
        }
        .padding(10)
        .foregroundStyle(AppTheme.black)
        .background(AppTheme.ivory.opacity(0.92))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 12, bottomTrailingRadius: 2, topTrailingRadius: 12))
    }
}

private struct GrowthDimensionTicket: View {
    let dimension: LifeDimension
    let points: Int
    let rank: DimensionRank

    var body: some View {
        let profile = QuarterClock.rankProfile(for: dimension, level: rank.level)

        HStack(alignment: .center, spacing: 12) {
            ZStack {
                GrowthSlantedBadgeShape(slant: 10)
                    .fill(dimension.color)
                    .shadow(color: .black.opacity(0.28), radius: 0, x: 4, y: 4)
                VStack(spacing: -2) {
                    Text("R")
                        .font(.caption2.weight(.black))
                    Text("\(rank.level)")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(AppTheme.ivory)
            }
            .frame(width: 62, height: 66)
            .rotationEffect(.degrees(-3))

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Label(dimension.displayName, systemImage: dimension.symbolName)
                        .font(.headline.weight(.black))
                        .foregroundStyle(dimension.color)
                    Text(rank.label)
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(AppTheme.black)
                        .lineLimit(1)
                    Spacer()
                    Text("\(points)")
                        .font(.title3.monospacedDigit().weight(.black))
                        .foregroundStyle(AppTheme.black)
                        .padding(.trailing, 4)
                }

                HStack(spacing: 6) {
                    Text(profile.stage)
                        .font(.caption2.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(dimension.color, in: GrowthSlantedBadgeShape(slant: 6))
                        .rotationEffect(.degrees(-1.5))
                    Text("NEXT")
                        .font(.caption2.monospaced().weight(.black))
                        .foregroundStyle(dimension.color)
                    Text(profile.actionHint)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppTheme.black.opacity(0.58))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }

                ProgressView(value: Double(rank.current), total: Double(rank.needed))
                    .tint(dimension.color)
                    .scaleEffect(x: 1, y: 1.18, anchor: .center)

                HStack(spacing: 8) {
                    Text(rank.detail)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)
                    Spacer(minLength: 6)
                    Text(nextProgressText)
                        .font(.caption2.monospacedDigit().weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.6))
                        .lineLimit(1)
                }
            }
        }
        .padding(14)
        .foregroundStyle(AppTheme.black)
        .background {
            GrowthStatTicketShape(slant: 18)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.34), radius: 0, x: 5, y: 5)
        }
        .overlay {
            GrowthStatTicketShape(slant: 18)
                .stroke(AppTheme.black, lineWidth: 3)
        }
    }

    private var nextProgressText: String {
        if rank.current >= rank.needed {
            return "MAX"
        }
        return "\(rank.current)/\(rank.needed)"
    }
}

private struct GrowthStatTicketShape: Shape {
    var slant: CGFloat = 16

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cut = min(abs(slant), rect.width * 0.16)
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: 0))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: cut, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct GrowthRulesView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    #if DEBUG
    @State private var didDebugScrollToRankRules = false
    #endif

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            rulesHeader

                            GrowthRuleTicketCard(title: "整体评级", stamp: "\(store.overallRating) · \(Int(store.overallRatingProgress.combined * 100))%", accent: AppTheme.red) {
                                let progress = store.overallRatingProgress
                                VStack(alignment: .leading, spacing: 12) {
                                    GrowthRuleMeterLine(title: "五维进度", value: progress.dimension, color: AppTheme.red)
                                    GrowthRuleMeterLine(title: "积分进度", value: progress.coins, color: AppTheme.yellow)
                                    GrowthRuleMeterLine(title: "综合评级", value: progress.combined, color: AppTheme.blue)
                                    Text("整体评级 = 五维季度进度 50% + 本季度获得积分进度 50%。奖励兑换只扣余额，不扣评级进度。")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.secondary)
                                    VStack(spacing: 8) {
                                        RatingThresholdRow(title: "C", range: "0%～29%", detail: "刚开局，先点燃行动。", color: AppTheme.black.opacity(0.45))
                                        RatingThresholdRow(title: "B", range: "30%～59%", detail: "稳定推进，系统开始成型。", color: AppTheme.blue)
                                        RatingThresholdRow(title: "A", range: "60%～79%", detail: "多维明显成长。", color: AppTheme.yellow)
                                        RatingThresholdRow(title: "S", range: "80%+", detail: "本季度状态非常强。", color: AppTheme.red)
                                    }
                                }
                            }

                            GrowthRuleTicketCard(title: "季度上限", stamp: "90 DAYS", accent: AppTheme.yellow) {
                                VStack(alignment: .leading, spacing: 10) {
                                    GrowthRuleBullet(icon: "calendar", text: "每季度按 90 天估算。执行力每天 10 点，其它维度每天 5 点。")
                                    GrowthRuleBullet(icon: "star.circle", text: "普通积分按每天 100 分计入评级，超过后评级进度封顶。")
                                    GrowthRuleBullet(icon: "bolt.fill", text: "单个任务单维最多 3 点，多维总计最高 5 点，所有任务都会给执行力。")
                                }
                            }

                            GrowthRuleTicketCard(title: "五维称号", stamp: "RANK TEXT", accent: AppTheme.teal) {
                                VStack(alignment: .leading, spacing: 12) {
                                    ForEach(LifeDimension.allCases, id: \.self) { dimension in
                                        DimensionRankRuleRow(
                                            dimension: dimension,
                                            startsExpanded: shouldDebugOpenRankRules && dimension == .execution
                                        )
                                    }
                                }
                            }
                            .id("growth-rank-rules")
                        }
                        .padding(18)
                    }
                    #if DEBUG
                    .task {
                        await debugScrollToRankRulesIfRequested(proxy: proxy)
                    }
                    #endif
                }
            }
            .navigationBarHidden(true)
        }
    }

    private var rulesHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                SectionBanner(title: "RULE BOOK")
                Text("成长规则")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundStyle(AppTheme.ivory)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text("季度评级、每日上限和五维称号都写清楚：规则简单，行动反馈才可信。")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.ivory.opacity(0.68))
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
                    GrowthSlantedBadgeShape(slant: -8)
                        .fill(AppTheme.yellow)
                        .shadow(color: .black.opacity(0.32), radius: 0, x: 4, y: 4)
                }
                .overlay {
                    GrowthSlantedBadgeShape(slant: -8)
                        .stroke(AppTheme.black, lineWidth: 2)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var shouldDebugOpenRankRules: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-rank-rules")
        #else
        false
        #endif
    }

    #if DEBUG
    @MainActor
    private func debugScrollToRankRulesIfRequested(proxy: ScrollViewProxy) async {
        guard !didDebugScrollToRankRules else { return }
        guard shouldDebugOpenRankRules else { return }
        didDebugScrollToRankRules = true
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.easeInOut(duration: 0.2)) {
            proxy.scrollTo("growth-rank-rules", anchor: .top)
        }
    }
    #endif
}

private struct GrowthRuleTicketCard<Content: View>: View {
    let title: String
    let stamp: String
    let accent: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.title3.weight(.black))
                    .foregroundStyle(AppTheme.black)
                Spacer()
                Text(stamp)
                    .font(.caption.monospacedDigit().weight(.black))
                    .foregroundStyle(accent == AppTheme.yellow ? AppTheme.black : AppTheme.ivory)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(accent, in: GrowthSlantedBadgeShape(slant: 8))
                    .rotationEffect(.degrees(-1.5))
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(AppTheme.black)
        .background {
            GrowthStatTicketShape(slant: -18)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.34), radius: 0, x: 5, y: 5)
        }
        .overlay {
            GrowthStatTicketShape(slant: -18)
                .stroke(AppTheme.black, lineWidth: 3)
        }
    }
}

private struct GrowthRuleMeterLine: View {
    let title: String
    let value: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.caption.weight(.black))
                Spacer()
                Text("\(Int(min(1, max(0, value)) * 100))%")
                    .font(.caption.monospacedDigit().weight(.black))
            }
            ProgressView(value: min(1, max(0, value)))
                .tint(color)
        }
        .padding(10)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct GrowthRuleBullet: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.red)
                .frame(width: 28, height: 28)
                .background(AppTheme.red.opacity(0.12), in: Circle())
            Text(text)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.black)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct RatingThresholdRow: View {
    let title: String
    let range: String
    let detail: String
    let color: Color

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.title2.weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .frame(width: 44, height: 38)
                .background(color)
                .clipShape(GrowthSlantedBadgeShape(slant: 7))
            VStack(alignment: .leading, spacing: 2) {
                Text(range)
                    .font(.subheadline.monospacedDigit().weight(.black))
                Text(detail)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(10)
        .background(AppTheme.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct DimensionRankRuleRow: View {
    let dimension: LifeDimension
    @State private var isExpanded: Bool

    init(dimension: LifeDimension, startsExpanded: Bool = false) {
        self.dimension = dimension
        _isExpanded = State(initialValue: startsExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack {
                    Label(dimension.displayName, systemImage: dimension.symbolName)
                        .font(.headline.weight(.black))
                        .foregroundStyle(dimension.color)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                        .foregroundStyle(AppTheme.red)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(QuarterClock.rankProfiles(for: dimension).enumerated()), id: \.offset) { index, profile in
                        RankProfileTicket(
                            level: index + 1,
                            profile: profile,
                            dimension: dimension
                        )
                    }
                }
            }
        }
        .padding(12)
        .background(dimension.color.opacity(0.08), in: GrowthStatTicketShape(slant: 9))
        .overlay {
            GrowthStatTicketShape(slant: 9)
                .stroke(dimension.color.opacity(0.22), lineWidth: 1.2)
        }
    }
}

private struct RankProfileTicket: View {
    let level: Int
    let profile: DimensionRankProfile
    let dimension: LifeDimension

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                GrowthSlantedBadgeShape(slant: 7)
                    .fill(level == 5 ? AppTheme.red : dimension.color)
                VStack(spacing: -1) {
                    Text("R")
                        .font(.caption2.monospaced().weight(.black))
                    Text("\(level)")
                        .font(.title3.monospacedDigit().weight(.black))
                }
                .foregroundStyle(AppTheme.ivory)
            }
            .frame(width: 42, height: 50)
            .rotationEffect(.degrees(level.isMultiple(of: 2) ? 2 : -2))

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(profile.label)
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(AppTheme.black)
                    Text(profile.stage)
                        .font(.caption2.weight(.black))
                        .foregroundStyle(dimension.color)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }

                Text(profile.detail)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.black.opacity(0.67))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .top, spacing: 6) {
                    Text("NEXT")
                        .font(.caption2.monospaced().weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(AppTheme.black, in: GrowthSlantedBadgeShape(slant: 4))
                    Text(profile.actionHint)
                        .font(.caption2.weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.58))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(10)
        .background {
            GrowthStatTicketShape(slant: level.isMultiple(of: 2) ? -10 : 10)
                .fill(AppTheme.ivory.opacity(0.62))
        }
        .overlay {
            GrowthStatTicketShape(slant: level.isMultiple(of: 2) ? -10 : 10)
                .stroke(AppTheme.black.opacity(0.16), lineWidth: 1.2)
        }
    }
}

private struct FiveStatStarView: View {
    let points: [LifeDimension: Int]

    private var dimensions: [LifeDimension] { [.execution, .knowledge, .fitness, .work, .life] }

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let radius = size * 0.34
            let values = dimensions.map { dimension in
                Double(QuarterClock.rank(for: points[dimension, default: 0], dimension: dimension).level) / 5.0
            }

            ZStack {
                ForEach(1...5, id: \.self) { step in
                    StarPolygon(points: dimensions.count, values: Array(repeating: Double(step) / 5.0, count: dimensions.count))
                        .stroke(AppTheme.black.opacity(step == 5 ? 0.35 : 0.14), lineWidth: step == 5 ? 3 : 1)
                        .frame(width: radius * 2, height: radius * 2)
                        .position(center)
                }

                StarPolygon(points: dimensions.count, values: values)
                    .fill(AppTheme.red.opacity(0.18))
                    .frame(width: radius * 2, height: radius * 2)
                    .position(center)

                StarPolygon(points: dimensions.count, values: values)
                    .stroke(AppTheme.red, lineWidth: 4)
                    .frame(width: radius * 2, height: radius * 2)
                    .position(center)

                ForEach(Array(dimensions.enumerated()), id: \.element) { index, dimension in
                    let angle = -Double.pi / 2 + Double(index) * 2 * Double.pi / Double(dimensions.count)
                    let labelPoint = CGPoint(
                        x: center.x + cos(angle) * radius * 1.28,
                        y: center.y + sin(angle) * radius * 1.28
                    )
                    VStack(spacing: 3) {
                        Label(dimension.displayName, systemImage: dimension.symbolName)
                            .labelStyle(.iconOnly)
                            .foregroundStyle(dimension.color)
                        Text(dimension.displayName)
                            .font(.caption.weight(.black))
                        Text("R\(QuarterClock.rank(for: points[dimension, default: 0], dimension: dimension).level)")
                            .font(.caption2.monospacedDigit().weight(.black))
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(AppTheme.black)
                    .position(labelPoint)
                }
            }
        }
    }
}

private struct StarPolygon: Shape {
    let points: Int
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        for index in 0..<points {
            let angle = -Double.pi / 2 + Double(index) * 2 * Double.pi / Double(points)
            let value = values.indices.contains(index) ? max(0, min(values[index], 1)) : 0
            let point = CGPoint(
                x: center.x + cos(angle) * radius * value,
                y: center.y + sin(angle) * radius * value
            )
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

private struct QuarterHistoryView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header

                        if displayedRecords.isEmpty {
                            QuarterHistoryEmptyCard()
                        } else {
                            ForEach(Array(displayedRecords.enumerated()), id: \.element.id) { index, record in
                                QuarterLogCard(record: record, index: index)
                            }
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 28)
                }
            }
            .navigationBarHidden(true)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionBanner(title: "QUARTER LOG")
                    Text("季度历史")
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.ivory)
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark")
                        Text("CLOSE")
                    }
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(AppTheme.panel, in: GrowthSlantedBadgeShape(slant: -8))
                    .overlay {
                        GrowthSlantedBadgeShape(slant: -8)
                            .stroke(AppTheme.ivory.opacity(0.8), lineWidth: 2)
                    }
                }
                .buttonStyle(.plain)
            }

            Text("季度结束后会冻结评级、五维快照、完成任务数和本季度获得积分。兑换奖励只扣余额，不会倒扣这里的成长记录。")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var displayedRecords: [QuarterRecord] {
        let records = store.snapshot.quarterRecords ?? []
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-quarter-history-sample") && records.isEmpty {
            return QuarterRecord.debugSamples
        }
        #endif
        return records
    }
}

private struct QuarterLogCard: View {
    let record: QuarterRecord
    let index: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Text(record.rating.uppercased())
                    .font(.system(size: 70, weight: .black, design: .rounded))
                    .foregroundStyle(ratingColor)
                    .frame(width: 82, alignment: .leading)
                    .minimumScaleFactor(0.7)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(record.quarterKey)
                            .font(.title2.monospacedDigit().weight(.black))
                            .foregroundStyle(AppTheme.black)
                        Text("ARCHIVE")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(AppTheme.ivory)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(AppTheme.black, in: GrowthSlantedBadgeShape(slant: 6))
                            .rotationEffect(.degrees(-2))
                    }

                    Text(dateRangeText)
                        .font(.caption.monospacedDigit().weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.55))
                }

                Spacer()

                Text(String(format: "#%02d", index + 1))
                    .font(.title2.monospacedDigit().weight(.black))
                    .foregroundStyle(AppTheme.red)
            }

            HStack(spacing: 10) {
                QuarterLogMetric(icon: "checkmark.seal.fill", title: "完成", value: "\(record.completedTaskCount)")
                QuarterLogMetric(icon: "star.fill", title: "获得积分", value: "\(record.coinsEarned)")
            }

            VStack(spacing: 8) {
                ForEach(LifeDimension.allCases, id: \.self) { dimension in
                    QuarterDimensionHistoryRow(
                        dimension: dimension,
                        value: record.dimensionXP[dimension, default: 0]
                    )
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            QuarterLogTicketShape(slant: index.isMultiple(of: 2) ? 22 : -22)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.38), radius: 0, x: 7, y: 7)
        }
        .overlay {
            QuarterLogTicketShape(slant: index.isMultiple(of: 2) ? 22 : -22)
                .stroke(AppTheme.black, lineWidth: 3)
        }
        .foregroundStyle(AppTheme.black)
        .rotationEffect(.degrees(index.isMultiple(of: 2) ? -0.7 : 0.7))
    }

    private var ratingColor: Color {
        switch record.rating.uppercased() {
        case "S": AppTheme.red
        case "A": AppTheme.yellow
        case "B": AppTheme.blue
        default: AppTheme.black.opacity(0.65)
        }
    }

    private var dateRangeText: String {
        let formatter = DateFormatter()
        formatter.calendar = .current
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy.MM.dd"
        if let endedAt = record.endedAt {
            return "\(formatter.string(from: record.startedAt)) → \(formatter.string(from: endedAt))"
        }
        return "\(formatter.string(from: record.startedAt)) → 进行中"
    }
}

private struct QuarterLogMetric: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.black)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption2.weight(.black))
                    .foregroundStyle(AppTheme.black.opacity(0.55))
                Text(value)
                    .font(.headline.monospacedDigit().weight(.black))
                    .foregroundStyle(AppTheme.black)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.red.opacity(0.12), in: GrowthSlantedBadgeShape(slant: 7))
    }
}

private struct QuarterDimensionHistoryRow: View {
    let dimension: LifeDimension
    let value: Int

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: dimension.symbolName)
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .frame(width: 32, height: 32)
                .background(dimension.color, in: GrowthSlantedBadgeShape(slant: 6))

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(dimension.displayName)
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.70))
                    Spacer()
                    Text("\(value) XP")
                        .font(.caption.monospacedDigit().weight(.black))
                        .foregroundStyle(dimension.color)
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(AppTheme.black.opacity(0.14))
                        Capsule()
                            .fill(dimension.color)
                            .frame(width: geometry.size.width * progress)
                    }
                }
                .frame(height: 7)
            }
        }
        .padding(9)
        .background(AppTheme.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 13))
    }

    private var progress: CGFloat {
        let cap = dimension == .execution ? 900 : 450
        return CGFloat(min(1, max(0, Double(value) / Double(cap))))
    }
}

private struct QuarterHistoryEmptyCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("NO QUARTER DATA")
                .font(.title2.weight(.black))
                .foregroundStyle(AppTheme.red)
            Text("完成一个季度后，这里会留下评级、积分和五维快照。先把这季度打出一个漂亮记录。")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.black.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            QuarterLogTicketShape(slant: 22)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.38), radius: 0, x: 7, y: 7)
        }
        .overlay {
            QuarterLogTicketShape(slant: 22)
                .stroke(AppTheme.black, lineWidth: 3)
        }
    }
}

private struct QuarterLogTicketShape: Shape {
    var slant: CGFloat = 22

    func path(in rect: CGRect) -> Path {
        let cut = min(abs(slant), rect.width * 0.18)
        let leftBottom = slant >= 0 ? cut : 0
        let rightTop = slant >= 0 ? rect.maxX - cut : rect.maxX
        let leftTop = slant >= 0 ? 0 : cut
        let rightBottom = slant >= 0 ? rect.maxX : rect.maxX - cut

        var path = Path()
        path.move(to: CGPoint(x: leftTop, y: rect.minY))
        path.addLine(to: CGPoint(x: rightTop, y: rect.minY))
        path.addLine(to: CGPoint(x: rightBottom, y: rect.maxY))
        path.addLine(to: CGPoint(x: leftBottom, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#if DEBUG
private extension QuarterRecord {
    static var debugSamples: [QuarterRecord] {
        let calendar = Calendar(identifier: .gregorian)
        let startQ2 = calendar.date(from: DateComponents(year: 2026, month: 4, day: 1)) ?? .now
        let endQ2 = calendar.date(from: DateComponents(year: 2026, month: 6, day: 30)) ?? .now
        let startQ1 = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? .now
        let endQ1 = calendar.date(from: DateComponents(year: 2026, month: 3, day: 31)) ?? .now
        return [
            QuarterRecord(
                quarterKey: "2026-Q2",
                rating: "A",
                dimensionXP: [
                    .execution: 642,
                    .knowledge: 226,
                    .fitness: 188,
                    .work: 308,
                    .life: 244
                ],
                completedTaskCount: 84,
                coinsEarned: 5710,
                startedAt: startQ2,
                endedAt: endQ2
            ),
            QuarterRecord(
                quarterKey: "2026-Q1",
                rating: "B",
                dimensionXP: [
                    .execution: 376,
                    .knowledge: 141,
                    .fitness: 119,
                    .work: 204,
                    .life: 176
                ],
                completedTaskCount: 51,
                coinsEarned: 3180,
                startedAt: startQ1,
                endedAt: endQ1
            )
        ]
    }
}
#endif
