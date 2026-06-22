import SwiftUI

struct RewardsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.rootDockBottomReserve) private var rootDockBottomReserve
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAddingReward = false
    @State private var editingReward: Reward?
    @State private var isShowingRedemptionHistory = false
    @State private var isShowingPointHistory = false
    @State private var redeemPulseID: UUID?
    @State private var redemptionFeedback: RewardRedemptionFeedback?
    #if DEBUG
    @State private var didDebugOpenAddReward = false
    @State private var didDebugOpenEditReward = false
    @State private var didDebugOpenRedemptionHistory = false
    @State private var didDebugOpenPointHistory = false
    #endif

    private let columns = [GridItem(.adaptive(minimum: 158), spacing: 14)]

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        rewardSummaryHeader

                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(store.snapshot.rewards) { reward in
                                rewardCard(reward)
                            }
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 88 + rootDockBottomReserve)
                }

                if let feedback = displayedRedemptionFeedback {
                    RewardRedemptionBurstView(feedback: feedback)
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                        .zIndex(10)
                        .task {
                            guard redemptionFeedback != nil else { return }
                            try? await Task.sleep(for: .milliseconds(1_650))
                            withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.34, dampingFraction: 0.78)) {
                                redemptionFeedback = nil
                                store.isCinematicOverlayPresented = false
                            }
                        }
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                if displayedRedemptionFeedback == nil {
                    Button { isAddingReward = true } label: {
                        Label("添加奖励", systemImage: "plus")
                    }
                    .buttonStyle(SlashButtonStyle(color: AppTheme.yellow))
                    .foregroundStyle(AppTheme.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .padding(.bottom, rootDockBottomReserve)
                    .background(AppTheme.panel.opacity(0.92))
                }
            }
            .sheet(isPresented: $isAddingReward) {
                AddRewardView()
                    .environmentObject(store)
            }
            .sheet(item: $editingReward) { reward in
                EditRewardView(reward: reward)
                    .environmentObject(store)
            }
            .sheet(isPresented: $isShowingRedemptionHistory) {
                RedemptionHistoryView()
                    .environmentObject(store)
            }
            .sheet(isPresented: $isShowingPointHistory) {
                RewardPointHistoryView()
                    .environmentObject(store)
            }
            .sensoryFeedback(.success, trigger: redeemPulseID)
            #if DEBUG
            .task {
                openDebugRewardSheetsIfRequested()
            }
            #endif
        }
    }

    #if DEBUG
    private func openDebugRewardSheetsIfRequested() {
        if !didDebugOpenAddReward,
           ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-reward-add") {
            didDebugOpenAddReward = true
            isAddingReward = true
        }

        if !didDebugOpenEditReward,
           ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-reward-edit") {
            didDebugOpenEditReward = true
            editingReward = store.snapshot.rewards.first ?? Reward(
                id: UUID(uuidString: "66666666-6666-4666-8666-666666666666") ?? UUID(),
                title: "看一部电影",
                cost: 150,
                symbolName: "film.fill",
                rarity: .rare,
                cooldownDays: 2,
                isWeeklyLimited: false,
                stock: 3
            )
        }

        if !didDebugOpenRedemptionHistory,
           ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-redemption-history") {
            didDebugOpenRedemptionHistory = true
            isShowingRedemptionHistory = true
        }

        if !didDebugOpenPointHistory,
           ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-open-point-history") {
            didDebugOpenPointHistory = true
            isShowingPointHistory = true
        }
    }
    #endif

    private var displayedRedemptionFeedback: RewardRedemptionFeedback? {
        if let redemptionFeedback {
            return redemptionFeedback
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-reward-redeem-burst") {
            let redemption = Redemption(
                    rewardID: UUID(uuidString: "99999999-9999-4999-8999-999999999999") ?? UUID(),
                    rewardTitle: debugValue(argument: "--ai-todo-debug-reward-redeem-title") ?? "周末咖啡基金",
                    cost: 80,
                    redeemedAt: .now
                )
            return RewardRedemptionFeedback(
                redemption: redemption,
                traces: [
                    RewardRedemptionTrace(icon: "gift.fill", title: "REDEMPTION LOG", detail: "兑换历史 +1", color: AppTheme.teal),
                    RewardRedemptionTrace(icon: "star.fill", title: "POINT BALANCE", detail: "320 → 240", color: AppTheme.yellow),
                    RewardRedemptionTrace(icon: "shippingbox.fill", title: "STOCK", detail: "剩余 2", color: AppTheme.red)
                ]
            )
        }
        #endif
        return nil
    }

    #if DEBUG
    private func debugValue(argument: String) -> String? {
        for item in ProcessInfo.processInfo.arguments {
            let prefix = "\(argument)="
            if item.hasPrefix(prefix) {
                return String(item.dropFirst(prefix.count))
            }
        }

        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: argument) {
            let nextIndex = ProcessInfo.processInfo.arguments.index(after: index)
            if ProcessInfo.processInfo.arguments.indices.contains(nextIndex) {
                return ProcessInfo.processInfo.arguments[nextIndex]
            }
        }

        return nil
    }
    #endif

    private var rewardSummaryHeader: some View {
        let rewards = store.snapshot.rewards
        let redeemableCount = rewards.filter { store.rewardAvailability($0).canRedeem }.count
        let totalStock = rewards.compactMap(\.stock).reduce(0, +)
        let earnedCoins = store.currentQuarterEarnedCoins

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("REWARD POOL")
                        .font(.caption.monospaced().weight(.black))
                        .foregroundStyle(AppTheme.yellow)
                    Text("奖励池")
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.ivory)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(store.snapshot.profile.coins)")
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.yellow)
                    Text("当前积分")
                        .font(.caption.weight(.black))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                RewardSummaryChip(title: "可兑换", value: "\(redeemableCount)", color: AppTheme.red)
                RewardSummaryChip(title: "本季获得", value: "\(earnedCoins)", color: AppTheme.yellow)
                RewardSummaryChip(title: "库存", value: "\(totalStock)", color: AppTheme.teal)
            }

            HStack(spacing: 10) {
                Button {
                    isShowingRedemptionHistory = true
                } label: {
                    RewardPoolActionButton(
                        title: "REDEEM LOG",
                        icon: "gift.fill",
                        color: AppTheme.teal
                    )
                }
                .buttonStyle(.plain)

                Button {
                    isShowingPointHistory = true
                } label: {
                    RewardPoolActionButton(
                        title: "POINT LOG",
                        icon: "star.fill",
                        color: AppTheme.yellow
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(AppTheme.panel.opacity(0.92))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 22, bottomTrailingRadius: 4, topTrailingRadius: 22))
        .overlay(alignment: .topTrailing) {
            Text(AppTheme.visualStyle.accentWord)
                .font(.caption.monospaced().weight(.black))
                .foregroundStyle(AppTheme.red.opacity(0.32))
                .rotationEffect(.degrees(-8))
                .padding(14)
        }
    }

    private func rewardCard(_ reward: Reward) -> some View {
        let availability = store.rewardAvailability(reward)
        let canRedeem = availability.canRedeem
        let rarity = reward.rarity ?? .common
        let redemptions = store.snapshot.redemptions.filter { $0.rewardID == reward.id }
        let isPulsing = redeemPulseID == reward.id

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                ZStack {
                    UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 14, bottomTrailingRadius: 4, topTrailingRadius: 14)
                        .fill(canRedeem ? rarity.color.opacity(0.18) : AppTheme.black.opacity(0.06))
                    Image(systemName: reward.symbolName)
                        .font(.system(size: 30, weight: .black))
                        .foregroundStyle(canRedeem ? rarity.color : .gray)
                }
                .frame(width: 56, height: 56)

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    RewardTicketStamp(
                        text: canRedeem ? "READY" : "LOCKED",
                        color: canRedeem ? AppTheme.red : AppTheme.black.opacity(0.48),
                        foreground: canRedeem ? AppTheme.ivory : AppTheme.ivory.opacity(0.92)
                    )
                    Text(rarity.displayName)
                        .font(.caption2.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(rarity.color)
                        .clipShape(Capsule())
                    Label("\(reward.cost)", systemImage: "star.fill")
                        .font(.headline.monospacedDigit().weight(.black))
                        .foregroundStyle(AppTheme.yellow)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(reward.title)
                    .font(.title3.weight(.black))
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
                Text(rewardSubtitle(reward: reward, availability: availability, redemptions: redemptions))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canRedeem ? AppTheme.red : AppTheme.black.opacity(0.58))
                    .lineLimit(2)
            }

            HStack(spacing: 6) {
                RewardStatusPill(icon: "arrow.triangle.2.circlepath", text: "已兑 \(redemptions.count)", color: AppTheme.blue)
                if let stock = reward.stock {
                    RewardStatusPill(icon: "shippingbox.fill", text: "\(stock)", color: stock > 0 ? AppTheme.teal : .gray)
                }
                if reward.isWeeklyLimited == true {
                    RewardStatusPill(icon: "calendar", text: "周限", color: AppTheme.yellow)
                }
                if let cooldown = reward.cooldownDays, cooldown > 0 {
                    RewardStatusPill(icon: "timer", text: "\(cooldown)天", color: .purple)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                let beforeCoins = store.snapshot.profile.coins
                let beforeStock = reward.stock
                guard let redemption = store.redeem(reward.id), canRedeem else { return }
                let updatedReward = store.snapshot.rewards.first(where: { $0.id == reward.id }) ?? reward
                store.isCinematicOverlayPresented = true
                redemptionFeedback = RewardRedemptionFeedback(
                    redemption: redemption,
                    traces: redemptionTraces(
                        redemption: redemption,
                        beforeCoins: beforeCoins,
                        beforeStock: beforeStock,
                        afterReward: updatedReward
                    )
                )
                withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) {
                    redeemPulseID = reward.id
                }
                Task {
                    try? await Task.sleep(for: .milliseconds(520))
                    await MainActor.run {
                        if redeemPulseID == reward.id {
                            withAnimation(.easeOut(duration: 0.2)) {
                                redeemPulseID = nil
                            }
                        }
                    }
                }
            } label: {
                HStack {
                    Image(systemName: canRedeem ? "sparkles" : "lock.fill")
                    Text(canRedeem ? "兑换" : "未解锁")
                }
            }
            .font(.headline.weight(.black))
            .foregroundStyle(canRedeem ? AppTheme.ivory : AppTheme.black.opacity(0.42))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(canRedeem ? AppTheme.red : AppTheme.black.opacity(0.13))
            .clipShape(RewardTicketShape(slant: 18))
            .overlay {
                RewardTicketShape(slant: 18)
                    .stroke(canRedeem ? AppTheme.black.opacity(0.10) : AppTheme.black.opacity(0.16), lineWidth: 2)
            }
            .disabled(!canRedeem)

            HStack(spacing: 10) {
                Button { editingReward = reward } label: {
                    Label("编辑", systemImage: "pencil")
                }
                .font(.caption.weight(.black))

                Spacer()

                Button(role: .destructive) {
                    store.deleteReward(reward.id)
                } label: {
                    Label("删除", systemImage: "trash")
                }
                .font(.caption.weight(.black))
            }
            .labelStyle(.titleAndIcon)
        }
        .padding(15)
        .foregroundStyle(AppTheme.black)
        .background(AppTheme.ivory)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18))
        .overlay {
            UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18)
                .stroke(isPulsing ? AppTheme.yellow : AppTheme.black.opacity(0.08), lineWidth: isPulsing ? 3 : 1)
        }
        .rotationEffect(.degrees(isPulsing ? -1.2 : 0))
        .scaleEffect(isPulsing ? 1.025 : 1)
        .accessibilityElement(children: .combine)
    }

    private func rewardSubtitle(reward: Reward, availability: RewardAvailability, redemptions: [Redemption]) -> String {
        if let reason = availability.reason {
            return reason
        }
        if let latest = redemptions.first?.redeemedAt {
            return "最近兑换 \(latest.formatted(date: .omitted, time: .shortened))"
        }
        if reward.isWeeklyLimited == true {
            return "本周还没兑换，可以作为阶段奖励。"
        }
        return "条件满足，可以兑换。"
    }

    private func redemptionTraces(
        redemption: Redemption,
        beforeCoins: Int,
        beforeStock: Int?,
        afterReward: Reward
    ) -> [RewardRedemptionTrace] {
        let afterCoins = max(0, beforeCoins - redemption.cost)
        let stockDetail: String
        if let stock = afterReward.stock {
            let beforeText = beforeStock.map { "\($0)" } ?? "?"
            stockDetail = "\(beforeText) → \(stock)"
        } else {
            stockDetail = "无限库存"
        }

        return [
            RewardRedemptionTrace(
                icon: "gift.fill",
                title: "REDEMPTION LOG",
                detail: "兑换历史 +1",
                color: AppTheme.teal
            ),
            RewardRedemptionTrace(
                icon: "star.fill",
                title: "POINT BALANCE",
                detail: "\(beforeCoins) → \(afterCoins)",
                color: AppTheme.yellow
            ),
            RewardRedemptionTrace(
                icon: "shippingbox.fill",
                title: "STOCK",
                detail: stockDetail,
                color: AppTheme.red
            )
        ]
    }
}

private struct RewardRedemptionFeedback: Identifiable {
    let id = UUID()
    let redemption: Redemption
    let traces: [RewardRedemptionTrace]
}

private struct RewardRedemptionTrace: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let detail: String
    let color: Color
}

private struct RewardRedemptionBurstView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let feedback: RewardRedemptionFeedback
    @State private var isPresented = false

    private var redemption: Redemption {
        feedback.redemption
    }

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width - 28, 390)
            ZStack {
                Color.black.opacity(0.58)
                    .ignoresSafeArea()

                rewardBurstSpeedLines
                    .opacity(reduceMotion ? 0.18 : (isPresented ? 0.36 : 0))
                    .scaleEffect(reduceMotion ? 1 : (isPresented ? 1 : 0.78))

                ZStack(alignment: .topLeading) {
                    RewardTicketShape(slant: -24)
                        .fill(AppTheme.red)
                        .offset(x: reduceMotion ? 4 : 10, y: reduceMotion ? 4 : 10)

                    RewardTicketShape(slant: -24)
                        .fill(AppTheme.black)

                    GeometryReader { geometry in
                        let w = geometry.size.width
                        let h = geometry.size.height
                        Path { path in
                            path.move(to: CGPoint(x: w * 0.66, y: 0))
                            path.addLine(to: CGPoint(x: w, y: 0))
                            path.addLine(to: CGPoint(x: w, y: h))
                            path.addLine(to: CGPoint(x: w * 0.50, y: h))
                            path.closeSubpath()
                        }
                        .fill(AppTheme.red.opacity(0.48))
                    }
                    .clipShape(RewardTicketShape(slant: -24))

                    VStack(alignment: .leading, spacing: 13) {
                        HStack(alignment: .top) {
                            Text("REDEEMED!")
                                .font(.system(size: 33, weight: .black, design: .rounded))
                                .kerning(-1.6)
                                .foregroundStyle(AppTheme.black)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(AppTheme.yellow)
                                .clipShape(RewardTicketShape(slant: 13))
                                .overlay {
                                    RewardTicketShape(slant: 13)
                                        .stroke(AppTheme.black, lineWidth: 3)
                                }
                                .rotationEffect(.degrees(reduceMotion ? 0 : -4))

                            Spacer(minLength: 8)

                            VStack(spacing: -1) {
                                Text("-\(redemption.cost)")
                                    .font(.system(size: 30, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                Text("POINT")
                                    .font(.caption2.weight(.black))
                                    .tracking(1.6)
                            }
                            .foregroundStyle(AppTheme.black)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background(AppTheme.ivory)
                            .clipShape(RewardTicketShape(slant: -10))
                            .overlay {
                                RewardTicketShape(slant: -10)
                                    .stroke(AppTheme.yellow, lineWidth: 3)
                            }
                            .rotationEffect(.degrees(reduceMotion ? 0 : 3))
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Label("奖励入手", systemImage: "gift.fill")
                                .font(.caption.weight(.black))
                                .tracking(1.2)
                                .foregroundStyle(AppTheme.yellow)
                            Text(redemption.rewardTitle)
                                .font(.title2.weight(.black))
                                .foregroundStyle(AppTheme.ivory)
                                .lineLimit(1)
                                .minimumScaleFactor(0.56)
                            Rectangle()
                                .fill(AppTheme.ivory.opacity(0.82))
                                .frame(width: min(width * 0.54, 202), height: 4)
                                .rotationEffect(.degrees(reduceMotion ? 0 : -1.4))
                        }

                        HStack(spacing: 7) {
                            RewardBurstBadge(icon: "clock.fill", text: redemption.redeemedAt.formatted(date: .omitted, time: .shortened), color: AppTheme.blue)
                            RewardBurstBadge(icon: "sparkles", text: "CLAIMED", color: AppTheme.red)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("TRACE")
                                .font(.caption2.monospaced().weight(.black))
                                .tracking(1.4)
                                .foregroundStyle(AppTheme.yellow)
                            VStack(spacing: 5) {
                                ForEach(feedback.traces.prefix(3)) { trace in
                                    RewardRedemptionTraceRow(trace: trace)
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            ForEach(Array(["sparkles", "gift.fill", "star.fill", "bolt.fill"].enumerated()), id: \.offset) { index, symbol in
                                Image(systemName: symbol)
                                    .font(.subheadline.weight(.black))
                                    .foregroundStyle(index == 1 ? AppTheme.ivory : AppTheme.yellow)
                                    .rotationEffect(.degrees(reduceMotion ? 0 : (index.isMultiple(of: 2) ? -10 : 9)))
                            }
                            Text("REDEMPTION LOGGED")
                                .font(.caption.weight(.black))
                                .tracking(1.2)
                                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                        }
                    }
                    .padding(.horizontal, 19)
                    .padding(.vertical, 18)

                    RewardTicketShape(slant: -24)
                        .stroke(AppTheme.ivory, lineWidth: 4)

                    RewardTicketShape(slant: -24)
                        .stroke(AppTheme.black, lineWidth: 8)
                        .offset(x: reduceMotion ? 0 : -2, y: reduceMotion ? 0 : -2)
                }
                .frame(width: width, height: 302)
                .rotationEffect(.degrees(reduceMotion ? 0 : (isPresented ? -1.6 : -8)))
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
        .accessibilityLabel("奖励已兑换，\(redemption.rewardTitle)，消耗 \(redemption.cost) 分，已写入兑换历史")
    }

    private var rewardBurstSpeedLines: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                Capsule()
                    .fill(index.isMultiple(of: 3) ? AppTheme.red : AppTheme.ivory)
                    .frame(width: index.isMultiple(of: 3) ? 6 : 3, height: CGFloat(62 + (index % 4) * 24))
                    .rotationEffect(.degrees(Double(index) * 30 + 12))
                    .offset(x: cos(CGFloat(index) * .pi / 6) * 150, y: sin(CGFloat(index) * .pi / 6) * 150)
            }
        }
    }
}

private struct RewardRedemptionTraceRow: View {
    let trace: RewardRedemptionTrace

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: trace.icon)
                .font(.caption.weight(.black))
                .foregroundStyle(AppTheme.black)
                .frame(width: 24, height: 22)
                .background(trace.color, in: RewardTicketShape(slant: 5))
            Text(trace.title)
                .font(.caption2.monospaced().weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                .frame(width: 122, alignment: .leading)
            Text(trace.detail)
                .font(.caption2.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                .lineLimit(1)
                .minimumScaleFactor(0.62)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(AppTheme.ivory.opacity(0.08), in: RewardTicketShape(slant: -8))
        .overlay {
            RewardTicketShape(slant: -8)
                .stroke(AppTheme.ivory.opacity(0.13), lineWidth: 1)
        }
    }
}

private struct RewardBurstBadge: View {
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
            .clipShape(RewardTicketShape(slant: 8))
            .overlay {
                RewardTicketShape(slant: 8)
                    .stroke(AppTheme.ivory, lineWidth: 2)
            }
    }
}

private struct RewardTicketStamp: View {
    let text: String
    let color: Color
    let foreground: Color

    var body: some View {
        Text(text)
            .font(.caption2.monospaced().weight(.black))
            .tracking(1.2)
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(color)
            .clipShape(RewardTicketShape(slant: 8))
            .rotationEffect(.degrees(-3))
            .accessibilityLabel(text == "READY" ? "可兑换" : "未解锁")
    }
}

private struct RewardTicketShape: Shape {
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

private struct RewardPoolActionButton: View {
    let title: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
            VStack(alignment: .leading, spacing: 0) {
                Text(titleHead)
                    .font(.caption.weight(.black))
                Text(titleTail)
                    .font(.caption2.weight(.black))
                    .tracking(1.2)
                    .opacity(0.76)
            }
            .lineLimit(1)
        }
            .foregroundStyle(title == "POINT LOG" ? AppTheme.black : AppTheme.ivory)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background {
                RewardTicketShape(slant: title == "POINT LOG" ? -14 : 14)
                    .fill(AppTheme.black.opacity(0.52))
                    .offset(x: 4, y: 4)
            }
            .background {
                RewardTicketShape(slant: title == "POINT LOG" ? -14 : 14)
                    .fill(color)
            }
            .overlay {
                RewardTicketShape(slant: title == "POINT LOG" ? -14 : 14)
                    .stroke(AppTheme.ivory.opacity(0.28), lineWidth: 1.4)
            }
    }

    private var titleHead: String {
        String(title.split(separator: " ").first ?? Substring(title))
    }

    private var titleTail: String {
        let parts = title.split(separator: " ").dropFirst()
        return parts.isEmpty ? "LOG" : parts.joined(separator: " ")
    }
}

private struct RewardSummaryChip: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppTheme.black.opacity(0.58))
            Text(value)
                .font(.title3.monospacedDigit().weight(.black))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppTheme.ivory)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 12, bottomTrailingRadius: 2, topTrailingRadius: 12))
    }
}

private struct RewardStatusPill: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        Label(text, systemImage: icon)
            .font(.caption2.monospacedDigit().weight(.black))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(color.opacity(0.13))
            .clipShape(Capsule())
            .lineLimit(1)
    }
}

private struct AddRewardView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var cost = 100
    @State private var rarity: RewardRarity = .common
    @State private var cooldownDays = 0
    @State private var isWeeklyLimited = false
    @State private var hasLimitedStock = false
    @State private var stock = 1

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        RewardEditorHeader(title: "添加奖励", banner: "NEW REWARD", subtitle: "把积分变成真正想兑换的小奖励。")
                        RewardEditorTicket(stamp: "01", title: "奖励名称", icon: "gift.fill") {
                            RewardTitleField(text: $title, placeholder: "例如：看一部电影")
                        }
                        rewardCostTicket
                        rewardRarityTicket
                        rewardLimitTicket
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 110)
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                RewardEditorDock(saveTitle: "添加奖励", canSave: canSave, cancel: {
                    dismiss()
                }) {
                    store.addReward(
                        title: title,
                        cost: cost,
                        rarity: rarity,
                        cooldownDays: cooldownDays == 0 ? nil : cooldownDays,
                        isWeeklyLimited: isWeeklyLimited,
                        stock: hasLimitedStock ? stock : nil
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

    private var rewardCostTicket: some View {
        RewardEditorTicket(stamp: "02", title: "兑换消耗", icon: "star.fill") {
            RewardCounterControl(title: "需要积分", value: $cost, range: 10...10_000, step: 10, accent: AppTheme.yellow)
        }
    }

    private var rewardRarityTicket: some View {
        RewardEditorTicket(stamp: "03", title: "稀有度", icon: "sparkles") {
            RewardRaritySelector(selection: $rarity)
        }
    }

    private var rewardLimitTicket: some View {
        RewardEditorTicket(stamp: "04", title: "限制规则", icon: "lock.open.fill") {
            VStack(alignment: .leading, spacing: 12) {
                RewardCounterControl(title: cooldownDays == 0 ? "无冷却" : "冷却天数", value: $cooldownDays, range: 0...30, step: 1, accent: AppTheme.teal)
                RewardSwitchRow(isOn: $isWeeklyLimited, title: "每周限定", subtitle: "一周内只允许兑换一次。")
                RewardSwitchRow(isOn: $hasLimitedStock, title: "限制库存", subtitle: "适合真实物品或预算型奖励。")
                if hasLimitedStock {
                    RewardCounterControl(title: "库存", value: $stock, range: 0...999, step: 1, accent: AppTheme.red)
                }
            }
        }
    }
}

private struct EditRewardView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Reward
    @State private var hasLimitedStock: Bool

    init(reward: Reward) {
        _draft = State(initialValue: reward)
        _hasLimitedStock = State(initialValue: reward.stock != nil)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        RewardEditorHeader(title: "编辑奖励", banner: "REWARD EDIT", subtitle: "调整兑换成本、库存和冷却；兑换历史会继续保留。")
                        RewardEditorTicket(stamp: "01", title: "奖励名称", icon: draft.symbolName) {
                            RewardTitleField(text: $draft.title, placeholder: "奖励名称")
                        }
                        RewardEditorTicket(stamp: "02", title: "兑换消耗", icon: "star.fill") {
                            RewardCounterControl(title: "需要积分", value: $draft.cost, range: 1...10_000, step: 10, accent: AppTheme.yellow)
                        }
                        RewardEditorTicket(stamp: "03", title: "稀有度", icon: "sparkles") {
                            RewardRaritySelector(selection: rarityBinding)
                        }
                        RewardEditorTicket(stamp: "04", title: "限制规则", icon: "lock.open.fill") {
                            VStack(alignment: .leading, spacing: 12) {
                                RewardCounterControl(title: (draft.cooldownDays ?? 0) == 0 ? "无冷却" : "冷却天数", value: cooldownBinding, range: 0...30, step: 1, accent: AppTheme.teal)
                                RewardSwitchRow(isOn: weeklyBinding, title: "每周限定", subtitle: "一周内只允许兑换一次。")
                                RewardSwitchRow(isOn: $draft.isEnabled, title: draft.isEnabled ? "已启用" : "已停用", subtitle: "停用后会留在奖励池但不能兑换。")
                                RewardSwitchRow(isOn: $hasLimitedStock, title: "限制库存", subtitle: "库存为 0 时会锁定兑换。")
                                if hasLimitedStock {
                                    RewardCounterControl(title: "库存", value: stockBinding, range: 0...999, step: 1, accent: AppTheme.red)
                                }
                            }
                        }
                        deleteTicket
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 110)
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom) {
                RewardEditorDock(saveTitle: "保存奖励", canSave: canSave, cancel: {
                    dismiss()
                }) {
                    if !hasLimitedStock { draft.stock = nil }
                    store.updateReward(draft)
                    dismiss()
                }
            }
        }
        .presentationDetents([.large])
    }

    private var canSave: Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var deleteTicket: some View {
        Button(role: .destructive) {
            store.deleteReward(draft.id)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "trash.fill")
                    .font(.headline.weight(.black))
                VStack(alignment: .leading, spacing: 3) {
                    Text("删除奖励")
                        .font(.headline.weight(.black))
                    Text("只删除奖池项目，不删除已有兑换历史。")
                        .font(.caption.weight(.bold))
                }
                Spacer()
            }
            .foregroundStyle(AppTheme.red)
            .padding(16)
            .background(AppTheme.ivory)
            .clipShape(RewardTicketShape(slant: 16))
            .overlay {
                RewardTicketShape(slant: 16)
                    .stroke(AppTheme.red.opacity(0.42), lineWidth: 2)
            }
        }
        .buttonStyle(.plain)
    }

    private var rarityBinding: Binding<RewardRarity> {
        Binding(get: { draft.rarity ?? .common }, set: { draft.rarity = $0 })
    }

    private var cooldownBinding: Binding<Int> {
        Binding(get: { draft.cooldownDays ?? 0 }, set: { draft.cooldownDays = $0 == 0 ? nil : $0 })
    }

    private var weeklyBinding: Binding<Bool> {
        Binding(get: { draft.isWeeklyLimited ?? false }, set: { draft.isWeeklyLimited = $0 })
    }

    private var stockBinding: Binding<Int> {
        Binding(get: { draft.stock ?? 1 }, set: { draft.stock = $0 })
    }
}

private struct RewardEditorHeader: View {
    let title: String
    let banner: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionBanner(title: banner, color: AppTheme.yellow)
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

private struct RewardEditorTicket<Content: View>: View {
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
            RewardTicketShape(slant: 18)
                .fill(AppTheme.ivory)
                .shadow(color: .black.opacity(0.32), radius: 0, x: 6, y: 6)
        }
        .overlay {
            RewardTicketShape(slant: 18)
                .stroke(AppTheme.black.opacity(0.92), lineWidth: 3)
        }
    }
}

private struct RewardTitleField: View {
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

private struct RewardCounterControl: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let accent: Color

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(accent)
                Text("\(value)")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .monospacedDigit()
            }
            Spacer()
            counterButton(icon: "minus", slant: -9) {
                value = max(range.lowerBound, value - step)
            }
            .disabled(value <= range.lowerBound)
            counterButton(icon: "plus", slant: 9) {
                value = min(range.upperBound, value + step)
            }
            .disabled(value >= range.upperBound)
        }
        .foregroundStyle(AppTheme.black)
        .padding(12)
        .background(AppTheme.black.opacity(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func counterButton(icon: String, slant: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.headline.weight(.black))
                .foregroundStyle(AppTheme.ivory)
                .frame(width: 42, height: 38)
                .background(accent)
                .clipShape(RewardTicketShape(slant: slant))
        }
        .buttonStyle(.plain)
    }
}

private struct RewardRaritySelector: View {
    @Binding var selection: RewardRarity

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
            ForEach(RewardRarity.allCases, id: \.self) { rarity in
                Button {
                    selection = rarity
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: selection == rarity ? "checkmark.seal.fill" : "seal")
                            .font(.headline.weight(.black))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rarity.displayName)
                                .font(.headline.weight(.black))
                            Text(rarity.englishLabel)
                                .font(.caption2.monospaced().weight(.black))
                        }
                        Spacer()
                    }
                    .foregroundStyle(selection == rarity ? AppTheme.ivory : AppTheme.black)
                    .padding(11)
                    .background(selection == rarity ? rarity.color : AppTheme.black.opacity(0.055))
                    .clipShape(RewardTicketShape(slant: 10))
                    .overlay {
                        RewardTicketShape(slant: 10)
                            .stroke(selection == rarity ? AppTheme.black.opacity(0.22) : AppTheme.black.opacity(0.10), lineWidth: 1.4)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct RewardSwitchRow: View {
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

private struct RewardEditorDock: View {
    let saveTitle: String
    let canSave: Bool
    let cancel: () -> Void
    let save: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: cancel) {
                Text("取消")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .frame(width: 92, height: 54)
                    .background(AppTheme.panel)
                    .clipShape(RewardTicketShape(slant: -12))
                    .overlay {
                        RewardTicketShape(slant: -12)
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
                .clipShape(RewardTicketShape(slant: 14))
                .overlay {
                    RewardTicketShape(slant: 14)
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

private struct RedemptionHistoryView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        RewardLogHeader(
                            banner: "REDEMPTION LOG",
                            title: "兑换历史",
                            subtitle: "每一次兑换都会留下时间、奖励和消耗积分。奖池可以变，记录不会乱。",
                            color: AppTheme.red,
                            onClose: { dismiss() }
                        )

                        if displayedRedemptions.isEmpty {
                            RewardHistoryEmptyView(
                                icon: "gift.circle",
                                title: "还没有兑换记录",
                                detail: "完成任务拿到积分后，在奖励池兑换的每一项都会留在这里。"
                            )
                        } else {
                            ForEach(displayedRedemptions) { redemption in
                                RewardHistoryCard(
                                    stamp: "REDEEMED",
                                    title: redemption.rewardTitle,
                                    subtitle: redemption.redeemedAt.formatted(date: .abbreviated, time: .shortened),
                                    value: "-\(redemption.cost)",
                                    valueLabel: "POINT",
                                    accent: AppTheme.red,
                                    icon: "gift.fill"
                                )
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

    private var displayedRedemptions: [Redemption] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-reward-history-sample") {
            return Redemption.debugSamples
        }
        #endif
        return store.snapshot.redemptions.sorted { $0.redeemedAt > $1.redeemedAt }
    }
}

private struct RewardPointHistoryView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        RewardLogHeader(
                            banner: "POINT LOG",
                            title: "积分增加",
                            subtitle: "只记录获得积分。奖励兑换会扣余额，但不会倒扣季度评级进度。",
                            color: AppTheme.yellow,
                            onClose: { dismiss() }
                        )

                        if displayedEvents.isEmpty {
                            RewardHistoryEmptyView(
                                icon: "star.circle",
                                title: "还没有积分记录",
                                detail: "完成日常任务后，这里会记录任务、时间和获得积分。"
                            )
                        } else {
                            ForEach(displayedEvents) { event in
                                RewardHistoryCard(
                                    stamp: "GAINED",
                                    title: event.taskTitle,
                                    subtitle: event.occurredAt.formatted(date: .abbreviated, time: .shortened),
                                    value: "+\(event.coins)",
                                    valueLabel: "POINT",
                                    accent: AppTheme.yellow,
                                    icon: "star.fill"
                                )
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

    private var displayedEvents: [PointHistoryEvent] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ai-todo-debug-reward-history-sample") {
            return PointHistoryEvent.debugSamples
        }
        #endif
        return store.pointHistory.sorted { $0.occurredAt > $1.occurredAt }
    }
}

private struct RewardLogHeader: View {
    let banner: String
    let title: String
    let subtitle: String
    let color: Color
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionBanner(title: banner, color: color)
                    Text(title)
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.ivory)
                }

                Spacer()

                Button(action: onClose) {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark")
                        Text("CLOSE")
                    }
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppTheme.ivory)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(AppTheme.panel, in: RewardTicketShape(slant: -8))
                    .overlay {
                        RewardTicketShape(slant: -8)
                            .stroke(AppTheme.ivory.opacity(0.82), lineWidth: 2)
                    }
                }
                .buttonStyle(.plain)
            }

            Text(subtitle)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct RewardHistoryCard: View {
    let stamp: String
    let title: String
    let subtitle: String
    let value: String
    let valueLabel: String
    let accent: Color
    let icon: String

    var body: some View {
        ZStack(alignment: .leading) {
            RewardTicketShape(slant: -18)
                .fill(AppTheme.black)
                .offset(x: 5, y: 5)
                .opacity(0.92)

            RewardTicketShape(slant: -18)
                .fill(AppTheme.ivory)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(accent)
                        .frame(width: 13)
                        .padding(.vertical, 9)
                }
                .overlay {
                    RewardTicketShape(slant: -18)
                        .stroke(AppTheme.black, lineWidth: 3)
                }

            HStack(spacing: 13) {
                ZStack {
                    RewardTicketShape(slant: 12)
                        .fill(accent)
                        .shadow(color: AppTheme.black.opacity(0.26), radius: 0, x: 3, y: 3)
                    Image(systemName: icon)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.ivory)
                }
                .frame(width: 48, height: 42)
                .rotationEffect(.degrees(-4))

                VStack(alignment: .leading, spacing: 5) {
                    Text(stamp)
                        .font(.caption2.monospaced().weight(.black))
                        .tracking(1.4)
                        .foregroundStyle(AppTheme.ivory)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(accent, in: RewardTicketShape(slant: 7))
                        .rotationEffect(.degrees(-2))
                    Text(title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppTheme.black)
                        .lineLimit(2)
                        .minimumScaleFactor(0.86)
                    Label(subtitle, systemImage: "clock.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.black.opacity(0.58))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 1) {
                    Text(value)
                        .font(.title2.monospacedDigit().weight(.black))
                        .foregroundStyle(accent)
                    Text(valueLabel)
                        .font(.caption2.monospaced().weight(.black))
                        .foregroundStyle(AppTheme.black.opacity(0.55))
                }
            }
            .padding(.leading, 20)
            .padding(.trailing, 14)
            .padding(.vertical, 15)
        }
        .padding(.bottom, 5)
        .overlay(alignment: .topTrailing) {
            Text("LOG")
                .font(.caption2.monospaced().weight(.black))
                .tracking(1.8)
                .foregroundStyle(accent.opacity(0.24))
                .rotationEffect(.degrees(8))
                .padding(.top, 10)
                .padding(.trailing, 18)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RewardHistoryEmptyView: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.headline.weight(.black))
            Text(detail)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.black.opacity(0.66))
            Text("NO LOGS YET")
                .font(.caption.monospaced().weight(.black))
                .tracking(1.4)
                .foregroundStyle(AppTheme.red.opacity(0.5))
        }
        .foregroundStyle(AppTheme.black)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppTheme.ivory)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18))
        .overlay {
            UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18)
                .stroke(AppTheme.black.opacity(0.18), lineWidth: 2)
        }
    }
}

#if DEBUG
private extension Redemption {
    static var debugSamples: [Redemption] {
        let now = Date()
        return [
            Redemption(
                id: UUID(uuidString: "77777777-7777-4777-8777-777777777771") ?? UUID(),
                rewardID: UUID(uuidString: "77777777-7777-4777-8777-777777777781") ?? UUID(),
                rewardTitle: "看一集喜欢的剧",
                cost: 80,
                redeemedAt: now.addingTimeInterval(-1_800)
            ),
            Redemption(
                id: UUID(uuidString: "77777777-7777-4777-8777-777777777772") ?? UUID(),
                rewardID: UUID(uuidString: "77777777-7777-4777-8777-777777777782") ?? UUID(),
                rewardTitle: "周末咖啡基金",
                cost: 120,
                redeemedAt: now.addingTimeInterval(-86_400)
            )
        ]
    }
}

private extension PointHistoryEvent {
    static var debugSamples: [PointHistoryEvent] {
        let now = Date()
        return [
            PointHistoryEvent(
                id: UUID(uuidString: "88888888-8888-4888-8888-888888888881") ?? UUID(),
                taskID: UUID(uuidString: "88888888-8888-4888-8888-888888888891") ?? UUID(),
                taskTitle: "完成今日清单的核心交互",
                coins: 18,
                xp: 24,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 2),
                    DimensionGain(dimension: .work, points: 3)
                ],
                occurredAt: now.addingTimeInterval(-900)
            ),
            PointHistoryEvent(
                id: UUID(uuidString: "88888888-8888-4888-8888-888888888882") ?? UUID(),
                taskID: UUID(uuidString: "88888888-8888-4888-8888-888888888892") ?? UUID(),
                taskTitle: "跑步 30 分钟",
                coins: 12,
                xp: 18,
                dimensionGains: [
                    DimensionGain(dimension: .execution, points: 1),
                    DimensionGain(dimension: .fitness, points: 3)
                ],
                occurredAt: now.addingTimeInterval(-7_200)
            )
        ]
    }
}
#endif

private extension RewardRarity {
    var englishLabel: String {
        switch self {
        case .common: "COMMON"
        case .rare: "RARE"
        case .epic: "EPIC"
        case .legendary: "LEGEND"
        }
    }

    var color: Color {
        switch self {
        case .common: AppTheme.teal
        case .rare: .blue
        case .epic: .purple
        case .legendary: AppTheme.red
        }
    }
}
