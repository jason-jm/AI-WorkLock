import SwiftUI

struct LockScreenView: View {
    @ObservedObject var lock: ScreenLockController
    @ViewState private var password = ""
    @FocusState private var focused: Bool

    var body: some View {
        GeometryReader { canvas in
            let compact = canvas.size.height < 540
            ZStack {
                NightSky()
                VStack(spacing: 0) {
                    HStack(spacing: 9) {
                        Spacer()
                        Circle().fill(Color.mint).frame(width: 7, height: 7)
                        Text(tr("awake.on")).font(.callout)
                    }
                    Spacer(minLength: 8)
                    TimelineView(.everyMinute) { context in
                        VStack(spacing: 0) {
                            Text(AppLanguage.current.date(context.date, template: "MMMMEEEEd"))
                                .font(.system(size: compact ? 15 : 20, weight: .medium))
                                .foregroundStyle(.white.opacity(0.82))
                            Text(AppLanguage.clock(context.date))
                                .font(.system(size: compact ? 76 : 116, weight: .light, design: .rounded))
                                .monospacedDigit()
                                .tracking(-3)
                        }
                    }
                    .padding(.bottom, compact ? 16 : 38)
                    HStack(spacing: 10) {
                        SecureField(tr("lock.prompt"), text: $password)
                            .accessibilityLabel("AI-Awake Lockscreen · " + tr("lock.prompt"))
                            .textFieldStyle(.plain)
                            .font(.system(size: 16))
                            .focused($focused)
                            .onSubmit(unlock)
                            .padding(.leading, 12)
                        Button(action: unlock) {
                            Image(systemName: "arrow.right")
                                .font(.system(size: 17, weight: .semibold))
                                .frame(width: 36, height: 36)
                                .background(Color(red: 0.96, green: 0.45, blue: 0.18), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tr("lock.unlock"))
                        .disabled(password.isEmpty || lock.busy || lock.retrySeconds > 0)
                    }
                    .padding(7)
                    .frame(maxWidth: 332)
                    .background(.black.opacity(0.32), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(focused ? 0.55 : 0.25), lineWidth: 1))
                    .onAppear { focused = true }
                    Text(lock.retrySeconds > 0 ? tr("lock.retry", AppLanguage.current.duration(lock.retrySeconds)) : lock.failure ?? " ")
                        .font(.callout)
                        .foregroundStyle(Color(red: 1, green: 0.76, blue: 0.56))
                        .padding(.top, 9)
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, compact ? 22 : 40)
                .padding(.top, max(canvas.safeAreaInsets.top + 12, compact ? 18 : 36))
                .padding(.bottom, compact ? 18 : 34)
                .foregroundStyle(.white)
            }
        }
        .environment(\.locale, AppLanguage.current.locale)
        .environment(\.colorScheme, .dark)
    }

    private func unlock() {
        guard !password.isEmpty, !lock.busy, lock.retrySeconds == 0 else { return }
        let attempt = password
        password = ""
        Task {
            await lock.unlock(with: attempt)
            if lock.isLocked { focused = true }
        }
    }
}

/// Static artwork keeps the cover inexpensive while unattended.
private struct NightSky: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let bounds = Path(CGRect(origin: .zero, size: size))
            context.fill(bounds, with: .linearGradient(Gradient(colors: [
                Color(red: 0.025, green: 0.047, blue: 0.115),
                Color(red: 0.075, green: 0.15, blue: 0.28),
                Color(red: 0.21, green: 0.29, blue: 0.43)
            ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            context.fill(bounds, with: .radialGradient(Gradient(colors: [
                Color(red: 0.96, green: 0.48, blue: 0.29).opacity(0.76), .clear
            ]), center: CGPoint(x: w * 0.82, y: h * 1.08), startRadius: 0, endRadius: h * 0.57))
            for index in 0..<105 {
                let x = (sin(Double(index) * 127.13) * 43758.5453).magnitude.truncatingRemainder(dividingBy: 1)
                let y = (cos(Double(index) * 93.79) * 1297.164).magnitude.truncatingRemainder(dividingBy: 1)
                let d = CGFloat(index % 4 + 2) * 0.32
                context.fill(Path(ellipseIn: CGRect(x: x * w, y: y * h * 0.76, width: d, height: d)),
                             with: .color(.white.opacity(0.13 + Double(index % 5) * 0.07)))
            }
            let ridges: [[CGFloat]] = [
                [0.76,0.73,0.70,0.75,0.77,0.82,0.85,0.79,0.81,0.72,0.76,0.67,0.74,0.80,0.78],
                [0.72,0.77,0.81,0.80,0.83,0.87,0.85,0.88,0.86,0.85,0.82,0.80,0.78,0.73,0.70],
                [0.80,0.82,0.86,0.89,0.90,0.89,0.92,0.93,0.91,0.89,0.88,0.86,0.85,0.80,0.82]
            ]
            for (index, points) in ridges.enumerated() {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for (i, y) in points.enumerated() {
                    path.addLine(to: CGPoint(x: CGFloat(i) * w / CGFloat(points.count - 1), y: y * h))
                }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                context.fill(path, with: .color(Color(red: 0.02, green: 0.045, blue: 0.105)
                    .opacity([0.39, 0.60, 0.87][index])))
            }
        }
        .ignoresSafeArea()
    }
}
