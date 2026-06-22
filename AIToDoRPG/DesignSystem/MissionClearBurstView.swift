import SwiftUI

struct MissionClearFeedback: Identifiable {
    let id = UUID()
    let title: String
    let completedCount: Int
    let totalCount: Int
    let completedAt: Date
}

struct MissionClearBurstView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let feedback: MissionClearFeedback
    @State private var isPresented = false

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width - 30, 392)
            ZStack {
                Color.black.opacity(0.62)
                    .ignoresSafeArea()

                missionSpeedLines
                    .opacity(reduceMotion ? 0.18 : (isPresented ? 0.34 : 0))
                    .scaleEffect(reduceMotion ? 1 : (isPresented ? 1 : 0.78))

                ZStack(alignment: .topLeading) {
                    MissionClearSlantShape(slant: -26)
                        .fill(AppTheme.red)
                        .offset(x: reduceMotion ? 4 : 10, y: reduceMotion ? 4 : 10)

                    MissionClearSlantShape(slant: -26)
                        .fill(AppTheme.black)

                    GeometryReader { geometry in
                        let w = geometry.size.width
                        let h = geometry.size.height
                        Path { path in
                            path.move(to: CGPoint(x: w * 0.62, y: 0))
                            path.addLine(to: CGPoint(x: w, y: 0))
                            path.addLine(to: CGPoint(x: w, y: h))
                            path.addLine(to: CGPoint(x: w * 0.50, y: h))
                            path.closeSubpath()
                        }
                        .fill(AppTheme.red.opacity(0.52))
                    }
                    .clipShape(MissionClearSlantShape(slant: -26))

                    VStack(alignment: .leading, spacing: 13) {
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: -2) {
                                Text("MISSION")
                                Text("CLEAR!")
                            }
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .kerning(-1.4)
                            .foregroundStyle(AppTheme.black)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(AppTheme.yellow)
                            .clipShape(MissionClearSlantShape(slant: 16))
                            .overlay {
                                MissionClearSlantShape(slant: 16)
                                    .stroke(AppTheme.black, lineWidth: 3)
                            }
                            .rotationEffect(.degrees(reduceMotion ? 0 : -5))

                            Spacer(minLength: 8)

                            VStack(spacing: -1) {
                                Text("\(feedback.completedCount)/\(feedback.totalCount)")
                                    .font(.system(size: 30, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                Text("SUB TASK")
                                    .font(.caption2.weight(.black))
                                    .tracking(1.5)
                            }
                            .foregroundStyle(AppTheme.black)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background(AppTheme.ivory)
                            .clipShape(MissionClearSlantShape(slant: -10))
                            .overlay {
                                MissionClearSlantShape(slant: -10)
                                    .stroke(AppTheme.yellow, lineWidth: 3)
                            }
                            .rotationEffect(.degrees(reduceMotion ? 0 : 3))
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text("大事件完成")
                                .font(.caption.weight(.black))
                                .tracking(1.6)
                                .foregroundStyle(AppTheme.yellow)
                            Text(feedback.title)
                                .font(.title2.weight(.black))
                                .foregroundStyle(AppTheme.ivory)
                                .lineLimit(1)
                                .minimumScaleFactor(0.56)
                            Rectangle()
                                .fill(AppTheme.ivory.opacity(0.82))
                                .frame(width: min(width * 0.56, 214), height: 4)
                                .rotationEffect(.degrees(reduceMotion ? 0 : -1.4))
                        }

                        HStack(spacing: 7) {
                            MissionClearBadge(icon: "archivebox.fill", text: "LOGGED", color: AppTheme.teal)
                            MissionClearBadge(icon: "clock.fill", text: feedback.completedAt.formatted(date: .omitted, time: .shortened), color: AppTheme.blue)
                            MissionClearBadge(icon: "flag.checkered", text: "100%", color: AppTheme.red)
                        }

                        HStack(spacing: 8) {
                            ForEach(Array(["flag.checkered", "sparkles", "star.fill", "bolt.fill"].enumerated()), id: \.offset) { index, symbol in
                                Image(systemName: symbol)
                                    .font(.subheadline.weight(.black))
                                    .foregroundStyle(index == 1 ? AppTheme.ivory : AppTheme.yellow)
                                    .rotationEffect(.degrees(reduceMotion ? 0 : (index.isMultiple(of: 2) ? -10 : 9)))
                            }
                            Text("MISSION LOG UPDATED")
                                .font(.caption.weight(.black))
                                .tracking(1.1)
                                .foregroundStyle(AppTheme.ivory.opacity(0.72))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 17)

                    MissionClearSlantShape(slant: -26)
                        .stroke(AppTheme.ivory, lineWidth: 4)

                    MissionClearSlantShape(slant: -26)
                        .stroke(AppTheme.black, lineWidth: 8)
                        .offset(x: reduceMotion ? 0 : -2, y: reduceMotion ? 0 : -2)
                }
                .frame(width: width, height: 232)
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
        .accessibilityLabel("大事件完成，\(feedback.title)，已写入历史大事件")
    }

    private var missionSpeedLines: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                Capsule()
                    .fill(index.isMultiple(of: 3) ? AppTheme.red : AppTheme.ivory)
                    .frame(width: index.isMultiple(of: 3) ? 6 : 3, height: CGFloat(66 + (index % 4) * 24))
                    .rotationEffect(.degrees(Double(index) * 30 + 10))
                    .offset(x: cos(CGFloat(index) * .pi / 6) * 150, y: sin(CGFloat(index) * .pi / 6) * 150)
            }
        }
    }
}

private struct MissionClearBadge: View {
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
            .clipShape(MissionClearSlantShape(slant: 8))
            .overlay {
                MissionClearSlantShape(slant: 8)
                    .stroke(AppTheme.ivory, lineWidth: 2)
            }
    }
}

private struct MissionClearSlantShape: Shape {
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
