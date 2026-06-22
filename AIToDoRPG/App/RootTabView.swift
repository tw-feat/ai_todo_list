import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var store: AppStore
    @AppStorage(AppTheme.visualStyleKey) private var visualStyleRaw = AppVisualStyle.phantomRed.rawValue
    @AppStorage("root-tab-selection-v1") private var selection = 0
    @State private var didApplyDebugInitialTab = false
    private let dockBottomReserve: CGFloat = 92

    var body: some View {
        ZStack(alignment: .bottom) {
            selectedContent
                .environment(\.rootDockBottomReserve, dockBottomReserve)

            if !shouldHideRootDock {
                RootTabDock(selection: effectiveSelection)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 8)
                    .allowsHitTesting(true)
                    .zIndex(100)
                    .background(alignment: .bottom) {
                        AppTheme.black.opacity(0.88)
                            .frame(height: dockBottomReserve + 24)
                            .ignoresSafeArea(edges: .bottom)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .id(visualStyleRaw)
        .onAppear {
            applyDebugInitialTabIfNeeded()
        }
        .alert("需要处理", isPresented: errorBinding) {
            Button("知道了") { store.dismissError() }
        } message: {
            Text(store.errorMessage ?? "发生未知错误")
        }
        .overlay(alignment: .top) {
            if let message = store.toastMessage {
                ToastView(message: message)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .id(message)
                    .onTapGesture {
                        withAnimation { store.toastMessage = nil }
                    }
                    .task(id: message) {
                        try? await Task.sleep(for: .milliseconds(1600))
                        guard store.toastMessage == message else { return }
                        withAnimation { store.toastMessage = nil }
                    }
            }
        }
        .animation(.snappy, value: store.toastMessage)
        .animation(.snappy, value: selection)
    }

    @ViewBuilder
    private var selectedContent: some View {
        switch selectedRootTab {
        case .today:
            TodayView()
                .environmentObject(store)
        case .planning:
            PlanningView()
                .environmentObject(store)
        case .character:
            CharacterView()
                .environmentObject(store)
        case .rewards:
            RewardsView()
                .environmentObject(store)
        case .settings:
            SettingsView()
                .environmentObject(store)
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.dismissError() } }
        )
    }

    private var effectiveSelection: Binding<Int> {
        Binding(
            get: { selectedRootTab.rawValue },
            set: { selection = $0 }
        )
    }

    private var selectedRootTab: RootTab {
        RootTab(rawValue: selection) ?? .today
    }

    private func applyDebugInitialTabIfNeeded() {
        guard !didApplyDebugInitialTab else { return }
        didApplyDebugInitialTab = true
        guard let debugInitialRootTab else { return }
        selection = debugInitialRootTab.rawValue
    }

    private var debugInitialRootTab: RootTab? {
        #if DEBUG
        let prefix = "--ai-todo-debug-root-tab="
        guard let argument = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(prefix) }) else {
            return nil
        }
        let value = String(argument.dropFirst(prefix.count)).lowercased()
        switch value {
        case "today", "daily", "tasks", "日常":
            return .today
        case "planning", "major", "mission", "大事件":
            return .planning
        case "character", "growth", "成长":
            return .character
        case "rewards", "reward", "奖励":
            return .rewards
        case "settings", "setting", "设置":
            return .settings
        default:
            return nil
        }
        #else
        return nil
        #endif
    }

    private var shouldHideRootDock: Bool {
        store.isCinematicOverlayPresented || isDebugCinematicOverlayRequested
    }

    private var isDebugCinematicOverlayRequested: Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("--ai-todo-debug-completion-burst")
            || arguments.contains("--ai-todo-debug-level-up-burst")
            || arguments.contains("--ai-todo-debug-mission-clear-burst")
            || arguments.contains("--ai-todo-debug-reward-redeem-burst")
        #else
        return false
        #endif
    }
}

private struct RootDockBottomReserveKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var rootDockBottomReserve: CGFloat {
        get { self[RootDockBottomReserveKey.self] }
        set { self[RootDockBottomReserveKey.self] = newValue }
    }
}

private enum RootTab: Int, CaseIterable, Identifiable {
    case today
    case planning
    case character
    case rewards
    case settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .today: "日常"
        case .planning: "大事件"
        case .character: "成长"
        case .rewards: "奖励"
        case .settings: "设置"
        }
    }

    var symbolName: String {
        switch self {
        case .today: "checklist"
        case .planning: "flag.checkered"
        case .character: "chart.bar.fill"
        case .rewards: "gift.fill"
        case .settings: "gearshape.fill"
        }
    }
}

private struct RootTabDock: View {
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(RootTab.allCases) { tab in
                RootTabButton(
                    tab: tab,
                    isSelected: selection == tab.rawValue
                ) {
                    selection = tab.rawValue
                }
            }
        }
        .padding(7)
        .frame(maxWidth: .infinity)
        .background {
            DockPanelShape()
                .fill(AppTheme.panel.opacity(0.98))
                .overlay {
                    DockPanelShape()
                        .stroke(AppTheme.ivory.opacity(0.10), lineWidth: 1)
                }
                .shadow(color: AppTheme.black.opacity(0.34), radius: 16, y: 8)
        }
        .accessibilityElement(children: .contain)
    }
}

private struct RootTabButton: View {
    let tab: RootTab
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: tab.symbolName)
                    .font(.system(size: isSelected ? 25 : 22, weight: .black))
                    .frame(height: 26)
                Text(tab.title)
                    .font(.caption.weight(.black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .foregroundStyle(isSelected ? AppTheme.red : AppTheme.ivory.opacity(0.82))
            .frame(maxWidth: .infinity)
            .frame(minHeight: 58)
            .background {
                if isSelected {
                    DockSelectionShape()
                        .fill(AppTheme.ivory.opacity(AppTheme.visualStyle == .velvetBlue ? 0.16 : 0.12))
                        .overlay(alignment: .topTrailing) {
                            Rectangle()
                                .fill(AppTheme.red)
                                .frame(width: 20, height: 5)
                                .rotationEffect(.degrees(-8))
                                .offset(x: -13, y: 7)
                        }
                        .overlay {
                            DockSelectionShape()
                                .stroke(AppTheme.red.opacity(0.42), lineWidth: 1.5)
                        }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct DockPanelShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = rect.height / 2
        path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius * 0.72, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + radius),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + radius * 0.72, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.minY + radius),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + radius, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

private struct DockSelectionShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let inset: CGFloat = 2
        let slant: CGFloat = 14
        let radius: CGFloat = 22
        let inner = rect.insetBy(dx: inset, dy: inset)
        path.move(to: CGPoint(x: inner.minX + radius, y: inner.minY))
        path.addLine(to: CGPoint(x: inner.maxX - slant - radius * 0.25, y: inner.minY))
        path.addQuadCurve(
            to: CGPoint(x: inner.maxX - slant, y: inner.minY + radius),
            control: CGPoint(x: inner.maxX - slant, y: inner.minY)
        )
        path.addLine(to: CGPoint(x: inner.maxX, y: inner.maxY - radius))
        path.addQuadCurve(
            to: CGPoint(x: inner.maxX - radius, y: inner.maxY),
            control: CGPoint(x: inner.maxX, y: inner.maxY)
        )
        path.addLine(to: CGPoint(x: inner.minX + slant + radius * 0.25, y: inner.maxY))
        path.addQuadCurve(
            to: CGPoint(x: inner.minX + slant, y: inner.maxY - radius),
            control: CGPoint(x: inner.minX + slant, y: inner.maxY)
        )
        path.addLine(to: CGPoint(x: inner.minX, y: inner.minY + radius))
        path.addQuadCurve(
            to: CGPoint(x: inner.minX + radius, y: inner.minY),
            control: CGPoint(x: inner.minX, y: inner.minY)
        )
        path.closeSubpath()
        return path
    }
}
