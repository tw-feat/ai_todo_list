import SwiftUI

enum AppVisualStyle: String, CaseIterable, Identifiable {
    case phantomRed
    case velvetBlue

    static let storageKey = "app-visual-style-v1"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .phantomRed: "P5R 红黑"
        case .velvetBlue: "P3R 蓝白"
        }
    }

    var subtitle: String {
        switch self {
        case .phantomRed: "高对比、斜切、红黑黄，适合日常冲刺。"
        case .velvetBlue: "冷蓝、白光、夜色菜单，适合记录和复盘。"
        }
    }

    var accentWord: String {
        switch self {
        case .phantomRed: "PHANTOM"
        case .velvetBlue: "VELVET"
        }
    }

    var palette: AppPalette {
        switch self {
        case .phantomRed:
            AppPalette(
                black: Color(red: 0.04, green: 0.04, blue: 0.05),
                panel: Color(red: 0.10, green: 0.10, blue: 0.11),
                red: Color(red: 0.91, green: 0.08, blue: 0.16),
                blue: Color(red: 0.05, green: 0.63, blue: 0.92),
                ivory: Color(red: 0.96, green: 0.94, blue: 0.88),
                yellow: Color(red: 1.00, green: 0.78, blue: 0.12),
                teal: Color(red: 0.18, green: 0.77, blue: 0.70)
            )
        case .velvetBlue:
            AppPalette(
                black: Color(red: 0.03, green: 0.06, blue: 0.13),
                panel: Color(red: 0.07, green: 0.13, blue: 0.24),
                red: Color(red: 0.08, green: 0.41, blue: 0.96),
                blue: Color(red: 0.34, green: 0.78, blue: 1.00),
                ivory: Color(red: 0.94, green: 0.97, blue: 1.00),
                yellow: Color(red: 0.70, green: 0.90, blue: 1.00),
                teal: Color(red: 0.26, green: 0.86, blue: 0.93)
            )
        }
    }
}

struct AppPalette {
    let black: Color
    let panel: Color
    let red: Color
    let blue: Color
    let ivory: Color
    let yellow: Color
    let teal: Color
}

enum AppTheme {
    static var visualStyleKey: String { AppVisualStyle.storageKey }

    static var visualStyle: AppVisualStyle {
        #if DEBUG
        if let debugStyle = debugVisualStyleOverride {
            return debugStyle
        }
        #endif
        let rawValue = UserDefaults.standard.string(forKey: AppVisualStyle.storageKey)
        return rawValue.flatMap(AppVisualStyle.init(rawValue:)) ?? .phantomRed
    }

    static var palette: AppPalette { visualStyle.palette }
    static var black: Color { palette.black }
    static var panel: Color { palette.panel }
    static var red: Color { palette.red }
    static var blue: Color { palette.blue }
    static var ivory: Color { palette.ivory }
    static var yellow: Color { palette.yellow }
    static var teal: Color { palette.teal }

    #if DEBUG
    private static var debugVisualStyleOverride: AppVisualStyle? {
        let prefix = "--ai-todo-debug-visual-style="
        guard let argument = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(prefix) }) else {
            return nil
        }
        let value = String(argument.dropFirst(prefix.count)).lowercased()
        switch value {
        case "p5r", "p5", "red", "phantom", "phantomred":
            return .phantomRed
        case "p3r", "p3", "blue", "velvet", "velvetblue":
            return .velvetBlue
        default:
            return AppVisualStyle(rawValue: value)
        }
    }
    #endif
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            AppTheme.black
            GeometryReader { geometry in
                if AppTheme.visualStyle == .velvetBlue {
                    Path { path in
                        path.move(to: CGPoint(x: geometry.size.width * 0.38, y: 0))
                        path.addLine(to: CGPoint(x: geometry.size.width, y: 0))
                        path.addLine(to: CGPoint(x: geometry.size.width * 0.72, y: geometry.size.height))
                        path.addLine(to: CGPoint(x: geometry.size.width * 0.12, y: geometry.size.height))
                        path.closeSubpath()
                    }
                    .fill(AppTheme.red.opacity(0.18))

                    Circle()
                        .fill(AppTheme.blue.opacity(0.14))
                        .frame(width: geometry.size.width * 0.84)
                        .offset(x: geometry.size.width * 0.34, y: geometry.size.height * 0.18)
                } else {
                    Path { path in
                        path.move(to: CGPoint(x: geometry.size.width * 0.60, y: 0))
                        path.addLine(to: CGPoint(x: geometry.size.width, y: 0))
                        path.addLine(to: CGPoint(x: geometry.size.width, y: geometry.size.height * 0.34))
                        path.closeSubpath()
                    }
                    .fill(AppTheme.red.opacity(0.16))
                }
            }
        }
        .ignoresSafeArea()
    }
}

struct SlashButtonStyle: ButtonStyle {
    var color = AppTheme.red

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.black))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(color.opacity(configuration.isPressed ? 0.72 : 1))
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: 4,
                bottomLeadingRadius: 18,
                bottomTrailingRadius: 4,
                topTrailingRadius: 18
            ))
            .rotationEffect(.degrees(configuration.isPressed ? 0 : -0.6))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct SectionBanner: View {
    let title: String
    var color = AppTheme.red

    var body: some View {
        Text(title)
            .font(.title2.weight(.black))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(color)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: 2,
                bottomLeadingRadius: 3,
                bottomTrailingRadius: 16,
                topTrailingRadius: 4
            ))
            .rotationEffect(.degrees(-1))
    }
}

struct MetricPill: View {
    let icon: String
    let text: String
    var color = AppTheme.yellow

    var body: some View {
        Label(text, systemImage: icon)
            .font(.subheadline.weight(.bold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(AppTheme.panel)
            .clipShape(Capsule())
            .accessibilityElement(children: .combine)
    }
}

struct ToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.headline.weight(.black))
            .foregroundStyle(AppTheme.black)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(AppTheme.yellow)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
            .accessibilityAddTraits(.isStaticText)
    }
}

extension LifeDimension {
    var color: Color {
        switch self {
        case .execution: AppTheme.red
        case .knowledge: Color(red: 0.12, green: 0.55, blue: 1.00)
        case .fitness: Color(red: 1.00, green: 0.48, blue: 0.12)
        case .work: Color(red: 0.58, green: 0.22, blue: 0.92)
        case .life: Color(red: 0.15, green: 0.72, blue: 0.34)
        }
    }

    var symbolName: String {
        switch self {
        case .execution: "checkmark.seal.fill"
        case .knowledge: "book.fill"
        case .fitness: "dumbbell.fill"
        case .work: "briefcase.fill"
        case .life: "house.fill"
        }
    }
}
