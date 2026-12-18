import SwiftUI

// MARK: - Kid-Friendly Festive Themes (iOS/iPadOS 15.0+ Optimized)

enum FestiveTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic
    case christmas
    case tet
    case midAutumn
    case ocean
    case space

    var id: String { rawValue }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .classic: return lang == .vi ? "Cơ bản" : "Classic"
        case .christmas: return lang == .vi ? "Giáng Sinh" : "Christmas"
        case .tet: return lang == .vi ? "Tết Việt" : "Tết"
        case .midAutumn: return lang == .vi ? "Trung Thu" : "Mid-Autumn"
        case .ocean: return lang == .vi ? "Đại Dương" : "Ocean"
        case .space: return lang == .vi ? "Vũ Trụ" : "Space"
        }
    }

    func effectLabel(lang: AppLanguage) -> String {
        switch self {
        case .classic: return lang == .vi ? "Tối giản" : "Minimal"
        case .christmas: return lang == .vi ? "Tuyết rơi" : "Snowfall"
        case .tet: return lang == .vi ? "Hoa đào & mai" : "Blossoms"
        case .midAutumn: return lang == .vi ? "Đèn lồng & sao" : "Lanterns"
        case .ocean: return lang == .vi ? "Bong bóng" : "Bubbles"
        case .space: return lang == .vi ? "Sao băng" : "Starlight"
        }
    }

    var iconName: String {
        switch self {
        case .classic: return "play.circle.fill"
        case .christmas: return "snowflake"
        case .tet: return "sparkles"
        case .midAutumn: return "moon.stars.fill"
        case .ocean: return "drop.fill"
        case .space: return "star.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .classic: return Color(red: 0.91, green: 0.12, blue: 0.17)
        case .christmas: return Color(red: 0.84, green: 0.13, blue: 0.20)
        case .tet: return Color(red: 0.88, green: 0.14, blue: 0.14)
        case .midAutumn: return Color(red: 0.92, green: 0.42, blue: 0.08)
        case .ocean: return Color(red: 0.01, green: 0.52, blue: 0.78)
        case .space: return Color(red: 0.45, green: 0.22, blue: 0.88)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .classic: return Color(red: 0.15, green: 0.45, blue: 0.96)
        case .christmas: return Color(red: 0.09, green: 0.55, blue: 0.28)
        case .tet: return Color(red: 0.95, green: 0.73, blue: 0.10)
        case .midAutumn: return Color(red: 0.96, green: 0.68, blue: 0.12)
        case .ocean: return Color(red: 0.05, green: 0.66, blue: 0.62)
        case .space: return Color(red: 0.22, green: 0.74, blue: 0.97)
        }
    }

    var previewGradientColors: [Color] {
        switch self {
        case .classic:
            return [Color(red: 0.95, green: 0.16, blue: 0.22), Color(red: 0.76, green: 0.08, blue: 0.16)]
        case .christmas:
            return [Color(red: 0.85, green: 0.14, blue: 0.22), Color(red: 0.08, green: 0.48, blue: 0.26)]
        case .tet:
            return [Color(red: 0.90, green: 0.14, blue: 0.16), Color(red: 0.96, green: 0.62, blue: 0.10)]
        case .midAutumn:
            return [Color(red: 0.20, green: 0.16, blue: 0.46), Color(red: 0.92, green: 0.46, blue: 0.10)]
        case .ocean:
            return [Color(red: 0.02, green: 0.48, blue: 0.82), Color(red: 0.06, green: 0.72, blue: 0.66)]
        case .space:
            return [Color(red: 0.14, green: 0.10, blue: 0.36), Color(red: 0.46, green: 0.20, blue: 0.86)]
        }
    }

    func backgroundGradient(for scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            switch self {
            case .classic:
                return LinearGradient(
                    colors: [Color(uiColor: .systemGroupedBackground), Color(uiColor: .systemGroupedBackground)],
                    startPoint: .top, endPoint: .bottom
                )
            case .christmas:
                return LinearGradient(
                    colors: [Color(red: 0.06, green: 0.12, blue: 0.15), Color(red: 0.07, green: 0.08, blue: 0.11)],
                    startPoint: .top, endPoint: .bottom
                )
            case .tet:
                return LinearGradient(
                    colors: [Color(red: 0.18, green: 0.06, blue: 0.07), Color(red: 0.10, green: 0.06, blue: 0.07)],
                    startPoint: .top, endPoint: .bottom
                )
            case .midAutumn:
                return LinearGradient(
                    colors: [Color(red: 0.09, green: 0.08, blue: 0.20), Color(red: 0.13, green: 0.09, blue: 0.12)],
                    startPoint: .top, endPoint: .bottom
                )
            case .ocean:
                return LinearGradient(
                    colors: [Color(red: 0.04, green: 0.13, blue: 0.20), Color(red: 0.05, green: 0.09, blue: 0.14)],
                    startPoint: .top, endPoint: .bottom
                )
            case .space:
                return LinearGradient(
                    colors: [Color(red: 0.07, green: 0.05, blue: 0.18), Color(red: 0.05, green: 0.05, blue: 0.10)],
                    startPoint: .top, endPoint: .bottom
                )
            }
        } else {
            switch self {
            case .classic:
                return LinearGradient(
                    colors: [Color(uiColor: .systemGroupedBackground), Color(uiColor: .systemGroupedBackground)],
                    startPoint: .top, endPoint: .bottom
                )
            case .christmas:
                return LinearGradient(
                    colors: [Color(red: 0.93, green: 0.97, blue: 1.0), Color(red: 0.96, green: 0.98, blue: 0.97)],
                    startPoint: .top, endPoint: .bottom
                )
            case .tet:
                return LinearGradient(
                    colors: [Color(red: 1.0, green: 0.95, blue: 0.94), Color(red: 1.0, green: 0.98, blue: 0.92)],
                    startPoint: .top, endPoint: .bottom
                )
            case .midAutumn:
                return LinearGradient(
                    colors: [Color(red: 1.0, green: 0.96, blue: 0.89), Color(red: 0.96, green: 0.95, blue: 0.99)],
                    startPoint: .top, endPoint: .bottom
                )
            case .ocean:
                return LinearGradient(
                    colors: [Color(red: 0.91, green: 0.98, blue: 1.0), Color(red: 0.94, green: 0.99, blue: 0.98)],
                    startPoint: .top, endPoint: .bottom
                )
            case .space:
                return LinearGradient(
                    colors: [Color(red: 0.94, green: 0.93, blue: 1.0), Color(red: 0.95, green: 0.97, blue: 1.0)],
                    startPoint: .top, endPoint: .bottom
                )
            }
        }
    }

    var hasParticles: Bool {
        self != .classic
    }
}

// MARK: - Zero-Allocation Deterministic Particle Engine (24fps Canvas for iPad Air 2 Smoothness)

private struct ParticleSeed {
    let xNorm: Double
    let yOffset: Double
    let speed: Double
    let size: Double
    let phase: Double
    let drift: Double
    let variant: Int
}

private enum ParticleBank {
    static let seeds: [ParticleSeed] = (0..<24).map { i in
        let d = Double(i)
        let xNorm = ((d * 0.61803398875).truncatingRemainder(dividingBy: 1.0))
        let yOffset = ((d * 0.3719 + 0.13).truncatingRemainder(dividingBy: 1.0))
        let speed = 0.032 + ((d * 0.193).truncatingRemainder(dividingBy: 0.042))
        let size = 6.5 + ((d * 3.7).truncatingRemainder(dividingBy: 7.5))
        let phase = d * 1.17
        let drift = 10.0 + ((d * 5.3).truncatingRemainder(dividingBy: 16.0))
        return ParticleSeed(
            xNorm: xNorm,
            yOffset: yOffset,
            speed: speed,
            size: size,
            phase: phase,
            drift: drift,
            variant: i % 3
        )
    }
}

struct FestiveParticlesOverlay: View {
    let theme: FestiveTheme
    let isActive: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if theme.hasParticles && isActive {
            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !isActive)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    drawParticles(in: &context, size: size, time: t)
                }
            }
            .allowsHitTesting(false)
            .ignoresSafeArea()
        }
    }

    private func drawParticles(in context: inout GraphicsContext, size: CGSize, time: Double) {
        let w = max(1.0, Double(size.width))
        let h = max(1.0, Double(size.height))
        let isDark = colorScheme == .dark

        switch theme {
        case .classic:
            return

        case .christmas:
            // Soft falling snowflakes
            for seed in ParticleBank.seeds {
                let progress = (seed.yOffset + time * seed.speed).truncatingRemainder(dividingBy: 1.0)
                let y = progress * (h + 30.0) - 15.0
                let x = seed.xNorm * w + sin(time * 1.1 + seed.phase) * seed.drift
                let r = seed.size * 0.45
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                let flakeColor = isDark
                    ? Color.white.opacity(0.45)
                    : Color(red: 0.56, green: 0.78, blue: 0.96).opacity(0.48)
                context.fill(Path(ellipseIn: rect), with: .color(flakeColor))

                if seed.variant == 0 {
                    // Subtle inner bright core
                    let core = CGRect(x: x - r * 0.45, y: y - r * 0.45, width: r * 0.9, height: r * 0.9)
                    context.fill(Path(ellipseIn: core), with: .color(Color.white.opacity(isDark ? 0.65 : 0.85)))
                }
            }

        case .tet:
            // Falling pink cherry blossoms (hoa đào) & golden apricot blossoms (hoa mai)
            for seed in ParticleBank.seeds.prefix(18) {
                let progress = (seed.yOffset + time * (seed.speed * 0.88)).truncatingRemainder(dividingBy: 1.0)
                let y = progress * (h + 40.0) - 20.0
                let x = seed.xNorm * w + sin(time * 1.3 + seed.phase) * (seed.drift * 1.25)
                let angle = time * (seed.variant == 0 ? 0.9 : -0.7) + seed.phase
                let isMai = (seed.variant == 2)
                let petalColor = isMai
                    ? Color(red: 0.98, green: 0.76, blue: 0.14).opacity(isDark ? 0.52 : 0.62)
                    : Color(red: 0.98, green: 0.42, blue: 0.58).opacity(isDark ? 0.50 : 0.56)

                var petalPath = Path()
                let rx = seed.size * 0.62
                let ry = seed.size * 0.36
                petalPath.addEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))

                var transform = CGAffineTransform(translationX: x, y: y)
                transform = transform.rotated(by: angle)
                context.fill(petalPath.applying(transform), with: .color(petalColor))

                // Second tiny crossed petal for blossom silhouette
                var transform2 = CGAffineTransform(translationX: x, y: y)
                transform2 = transform2.rotated(by: angle + 1.05)
                context.fill(petalPath.applying(transform2), with: .color(petalColor.opacity(0.75)))
            }

        case .midAutumn:
            // Gently rising mini lanterns & twinkling golden stars
            for seed in ParticleBank.seeds.prefix(16) {
                if seed.variant == 0 {
                    // Floating mini glowing lantern moving gently upward
                    let progress = (seed.yOffset + time * (seed.speed * 0.65)).truncatingRemainder(dividingBy: 1.0)
                    let y = h + 24.0 - progress * (h + 48.0)
                    let x = seed.xNorm * w + sin(time * 0.8 + seed.phase) * seed.drift
                    let lw = seed.size * 1.05
                    let lh = seed.size * 1.32
                    let glowRect = CGRect(x: x - lw, y: y - lh * 0.85, width: lw * 2, height: lh * 1.7)
                    context.fill(Path(ellipseIn: glowRect), with: .color(Color.orange.opacity(isDark ? 0.18 : 0.14)))
                    let bodyRect = CGRect(x: x - lw * 0.5, y: y - lh * 0.5, width: lw, height: lh)
                    context.fill(
                        Path(roundedRect: bodyRect, cornerRadius: lw * 0.35),
                        with: .color(Color(red: 0.98, green: 0.54, blue: 0.14).opacity(isDark ? 0.55 : 0.45))
                    )
                } else {
                    // Twinkling golden stars
                    let x = seed.xNorm * w
                    let y = seed.yOffset * h * 0.72
                    let pulse = 0.25 + 0.45 * (0.5 + 0.5 * sin(time * 2.2 + seed.phase))
                    let r = seed.size * 0.32
                    let starColor = Color(red: 0.98, green: 0.78, blue: 0.20).opacity(pulse * (isDark ? 0.85 : 0.65))
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(starColor))
                }
            }

        case .ocean:
            // Rising translucent water bubbles
            for seed in ParticleBank.seeds.prefix(20) {
                let progress = (seed.yOffset + time * (seed.speed * 0.9)).truncatingRemainder(dividingBy: 1.0)
                let y = h + 20.0 - progress * (h + 40.0)
                let x = seed.xNorm * w + sin(time * 1.4 + seed.phase) * (seed.drift * 0.8)
                let r = seed.size * 0.55
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                let strokeColor = isDark
                    ? Color(red: 0.45, green: 0.86, blue: 0.98).opacity(0.38)
                    : Color(red: 0.04, green: 0.58, blue: 0.84).opacity(0.28)
                context.stroke(Path(ellipseIn: rect), with: .color(strokeColor), lineWidth: 1.2)
                let glint = CGRect(x: x - r * 0.45, y: y - r * 0.45, width: r * 0.35, height: r * 0.35)
                context.fill(Path(ellipseIn: glint), with: .color(Color.white.opacity(0.55)))
            }

        case .space:
            // Twinkling stars + occasional diagonal shooting star
            for seed in ParticleBank.seeds.prefix(22) {
                let x = seed.xNorm * w
                let y = seed.yOffset * h
                let pulse = 0.2 + 0.6 * (0.5 + 0.5 * sin(time * 2.4 + seed.phase))
                let r = seed.size * 0.26
                let starColor = (seed.variant == 0 ? Color(red: 0.48, green: 0.82, blue: 1.0) : Color(red: 0.88, green: 0.80, blue: 1.0))
                    .opacity(pulse * (isDark ? 0.72 : 0.42))
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(starColor))
            }

            // Gentle shooting star every 7 seconds
            let cycle = time.truncatingRemainder(dividingBy: 7.0)
            if cycle < 0.9 {
                let p = cycle / 0.9
                let sx = w * (0.15 + 0.65 * p)
                let sy = h * (0.08 + 0.26 * p)
                var meteor = Path()
                meteor.move(to: CGPoint(x: sx, y: sy))
                meteor.addLine(to: CGPoint(x: sx - 46, y: sy - 20))
                let fade = sin(p * .pi)
                context.stroke(
                    meteor,
                    with: .color(Color(red: 0.55, green: 0.85, blue: 1.0).opacity(fade * (isDark ? 0.65 : 0.40))),
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                )
            }
        }
    }
}

// MARK: - Visual Kid-Safe Theme Picker Sheet

struct FestiveThemePickerSheet: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.dismiss) private var dismiss

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(FestiveTheme.allCases) { theme in
                            let selected = store.festiveTheme == theme
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    store.setFestiveTheme(theme)
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    VStack(spacing: 10) {
                                        ZStack {
                                            Circle()
                                                .fill(Color.white.opacity(0.24))
                                                .frame(width: 48, height: 48)
                                            Image(systemName: theme.iconName)
                                                .font(.system(size: 22, weight: .bold))
                                                .foregroundStyle(.white)
                                        }

                                        VStack(spacing: 2) {
                                            Text(theme.title(lang: store.language))
                                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                                .foregroundStyle(.white)
                                            Text(theme.effectLabel(lang: store.language))
                                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                                .foregroundStyle(.white.opacity(0.85))
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 18)
                                    .background(
                                        LinearGradient(
                                            colors: theme.previewGradientColors,
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .stroke(selected ? Color.white : Color.clear, lineWidth: 3)
                                    )
                                    .shadow(color: theme.accentColor.opacity(selected ? 0.38 : 0.16), radius: selected ? 10 : 5, y: 4)

                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.white)
                                            .padding(10)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Effects & Appearance compact pill card
                    VStack(spacing: 12) {
                        Toggle(isOn: Binding(
                            get: { store.themeEffectsEnabled },
                            set: { newVal in
                                store.themeEffectsEnabled = newVal
                                store.saveToDisk()
                            }
                        )) {
                            HStack(spacing: 10) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(store.festiveTheme.accentColor)
                                Text(store.language == .vi ? "Hiệu ứng rơi" : "Particle Effects")
                                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                            }
                        }
                        .tint(store.festiveTheme.accentColor)

                        Divider()

                        HStack(spacing: 8) {
                            ForEach(AppThemeMode.allCases, id: \.self) { mode in
                                let active = store.themeMode == mode
                                Button {
                                    store.themeMode = mode
                                    store.saveToDisk()
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: mode.iconName)
                                            .font(.system(size: 13, weight: .bold))
                                        Text(mode.title(lang: store.language))
                                            .font(.system(.caption, design: .rounded).weight(.bold))
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(active ? store.festiveTheme.accentColor : Color(uiColor: .secondarySystemFill))
                                    .foregroundStyle(active ? .white : .primary)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(store.language == .vi ? "Chủ đề giao diện" : "Themes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.language == .vi ? "Xong" : "Done") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}
