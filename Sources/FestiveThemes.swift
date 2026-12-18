import SwiftUI

// MARK: - Kid-Friendly Festive Themes (Full Atmosphere + Dynamic App Icon + Realistic Backdrop Effects)

enum FestiveTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic
    case christmas
    case tet
    case midAutumn
    case ocean
    case space

    var id: String { rawValue }

    var alternateIconName: String? {
        switch self {
        case .classic: return nil
        case .christmas: return "AppIconChristmas"
        case .tet: return "AppIconTet"
        case .midAutumn: return "AppIconMidAutumn"
        case .ocean: return "AppIconOcean"
        case .space: return "AppIconSpace"
        }
    }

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
        case .christmas: return lang == .vi ? "Bông tuyết & Đèn" : "Snow & Lights"
        case .tet: return lang == .vi ? "Hoa đào & Hoa mai" : "Tet Blossoms"
        case .midAutumn: return lang == .vi ? "Đèn lồng & Trăng" : "Lanterns & Moon"
        case .ocean: return lang == .vi ? "Bong bóng & Sóng" : "Bubbles & Waves"
        case .space: return lang == .vi ? "Tinh vân & Sao băng" : "Nebula & Meteors"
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
        case .christmas: return Color(red: 0.86, green: 0.14, blue: 0.22)
        case .tet: return Color(red: 0.88, green: 0.14, blue: 0.15)
        case .midAutumn: return Color(red: 0.95, green: 0.48, blue: 0.08)
        case .ocean: return Color(red: 0.02, green: 0.56, blue: 0.84)
        case .space: return Color(red: 0.48, green: 0.24, blue: 0.92)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .classic: return Color(red: 0.15, green: 0.45, blue: 0.96)
        case .christmas: return Color(red: 0.09, green: 0.58, blue: 0.30)
        case .tet: return Color(red: 0.97, green: 0.78, blue: 0.16)
        case .midAutumn: return Color(red: 0.98, green: 0.80, blue: 0.24)
        case .ocean: return Color(red: 0.06, green: 0.74, blue: 0.70)
        case .space: return Color(red: 0.22, green: 0.76, blue: 0.98)
        }
    }

    var previewGradientColors: [Color] {
        switch self {
        case .classic:
            return [Color(red: 0.96, green: 0.18, blue: 0.22), Color(red: 0.78, green: 0.08, blue: 0.16)]
        case .christmas:
            return [Color(red: 0.86, green: 0.14, blue: 0.22), Color(red: 0.08, green: 0.48, blue: 0.26)]
        case .tet:
            return [Color(red: 0.88, green: 0.12, blue: 0.14), Color(red: 0.96, green: 0.64, blue: 0.10)]
        case .midAutumn:
            return [Color(red: 0.16, green: 0.13, blue: 0.42), Color(red: 0.88, green: 0.42, blue: 0.10)]
        case .ocean:
            return [Color(red: 0.04, green: 0.68, blue: 0.78), Color(red: 0.04, green: 0.36, blue: 0.72)]
        case .space:
            return [Color(red: 0.12, green: 0.09, blue: 0.34), Color(red: 0.46, green: 0.20, blue: 0.86)]
        }
    }

    var cardBorderColors: [Color] {
        switch self {
        case .classic:
            return [Color(uiColor: .separator).opacity(0.25), Color(uiColor: .separator).opacity(0.15)]
        case .christmas:
            return [Color(red: 0.92, green: 0.22, blue: 0.28).opacity(0.55), Color(red: 0.14, green: 0.68, blue: 0.38).opacity(0.55)]
        case .tet:
            return [Color(red: 0.99, green: 0.82, blue: 0.24).opacity(0.75), Color(red: 0.92, green: 0.22, blue: 0.22).opacity(0.55)]
        case .midAutumn:
            return [Color(red: 0.99, green: 0.80, blue: 0.28).opacity(0.68), Color(red: 0.95, green: 0.44, blue: 0.14).opacity(0.55)]
        case .ocean:
            return [Color(red: 0.16, green: 0.82, blue: 0.92).opacity(0.62), Color(red: 0.08, green: 0.46, blue: 0.88).opacity(0.45)]
        case .space:
            return [Color(red: 0.32, green: 0.78, blue: 0.98).opacity(0.62), Color(red: 0.62, green: 0.32, blue: 0.96).opacity(0.62)]
        }
    }

    var chromeBorderOpacity: Double {
        self == .classic ? 0.18 : 0.62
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
                    colors: [Color(red: 0.07, green: 0.14, blue: 0.18), Color(red: 0.06, green: 0.14, blue: 0.11), Color(red: 0.06, green: 0.08, blue: 0.10)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .tet:
                return LinearGradient(
                    colors: [Color(red: 0.28, green: 0.05, blue: 0.07), Color(red: 0.18, green: 0.05, blue: 0.06), Color(red: 0.12, green: 0.06, blue: 0.05)],
                    startPoint: .top, endPoint: .bottom
                )
            case .midAutumn:
                return LinearGradient(
                    colors: [Color(red: 0.09, green: 0.08, blue: 0.25), Color(red: 0.16, green: 0.10, blue: 0.20), Color(red: 0.18, green: 0.10, blue: 0.08)],
                    startPoint: .top, endPoint: .bottom
                )
            case .ocean:
                return LinearGradient(
                    colors: [Color(red: 0.03, green: 0.18, blue: 0.26), Color(red: 0.03, green: 0.12, blue: 0.20), Color(red: 0.03, green: 0.07, blue: 0.14)],
                    startPoint: .top, endPoint: .bottom
                )
            case .space:
                return LinearGradient(
                    colors: [Color(red: 0.08, green: 0.05, blue: 0.22), Color(red: 0.13, green: 0.06, blue: 0.26), Color(red: 0.04, green: 0.04, blue: 0.12)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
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
                    colors: [Color(red: 0.89, green: 0.95, blue: 1.0), Color(red: 0.94, green: 0.98, blue: 0.95), Color(red: 0.98, green: 0.95, blue: 0.96)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .tet:
                return LinearGradient(
                    colors: [Color(red: 1.0, green: 0.91, blue: 0.89), Color(red: 1.0, green: 0.96, blue: 0.88), Color(red: 0.99, green: 0.92, blue: 0.90)],
                    startPoint: .top, endPoint: .bottom
                )
            case .midAutumn:
                return LinearGradient(
                    colors: [Color(red: 0.93, green: 0.93, blue: 0.99), Color(red: 1.0, green: 0.95, blue: 0.86), Color(red: 0.99, green: 0.93, blue: 0.86)],
                    startPoint: .top, endPoint: .bottom
                )
            case .ocean:
                return LinearGradient(
                    colors: [Color(red: 0.85, green: 0.96, blue: 1.0), Color(red: 0.90, green: 0.98, blue: 0.98), Color(red: 0.88, green: 0.94, blue: 1.0)],
                    startPoint: .top, endPoint: .bottom
                )
            case .space:
                return LinearGradient(
                    colors: [Color(red: 0.91, green: 0.90, blue: 1.0), Color(red: 0.95, green: 0.93, blue: 1.0), Color(red: 0.91, green: 0.95, blue: 1.0)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            }
        }
    }

    var hasParticles: Bool {
        self != .classic
    }
}

// MARK: - Themed In-App Brand Logo (Transforms Instantly with Selected Theme)

struct KidsTubeBrandMark: View {
    let compact: Bool
    var theme: FestiveTheme = .classic

    var body: some View {
        HStack(spacing: compact ? 0 : 7) {
            ZStack {
                Image("BapBoAvatar")
                    .resizable()
                    .scaledToFill()
                    .frame(width: compact ? 34 : 38, height: compact ? 34 : 38)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: theme == .classic
                                        ? [Color(red: 0.96, green: 0.22, blue: 0.24), Color(red: 1.0, green: 0.78, blue: 0.20)]
                                        : theme.cardBorderColors,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: theme == .classic ? 1.8 : 2.2
                            )
                    )
                    .shadow(color: theme.accentColor.opacity(0.28), radius: 4, y: 2)

                themeLogoOrnament
            }

            if !compact {
                Image("BapBoWordmark")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 29)
                    .shadow(color: Color.black.opacity(0.14), radius: 2, y: 1)
            }
        }
    }

    @ViewBuilder
    private var themeLogoOrnament: some View {
        switch theme {
        case .classic:
            EmptyView()

        case .christmas:
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: 2, y: 10))
                    p.addLine(to: CGPoint(x: 14, y: 10))
                    p.addLine(to: CGPoint(x: 6, y: 1))
                    p.closeSubpath()
                }
                .fill(Color(red: 0.95, green: 0.14, blue: 0.20))

                Capsule()
                    .fill(Color.white)
                    .frame(width: 14, height: 3.5)
                    .offset(x: 0, y: 3)

                Circle()
                    .fill(Color.white)
                    .frame(width: 4.5, height: 4.5)
                    .offset(x: -5, y: -5)
            }
            .frame(width: 16, height: 14)
            .rotationEffect(.degrees(-18))
            .offset(x: -12, y: -15)

        case .tet:
            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    Circle()
                        .fill(Color(red: 1.0, green: 0.84, blue: 0.18))
                        .frame(width: 4.8, height: 4.8)
                        .offset(y: -3.4)
                        .rotationEffect(.degrees(Double(i) * 72))
                }
                Circle()
                    .fill(Color.orange)
                    .frame(width: 3.2, height: 3.2)
            }
            .offset(x: 14, y: -13)

        case .midAutumn:
            Image(systemName: "moon.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color(red: 1.0, green: 0.85, blue: 0.28))
                .shadow(color: Color.orange.opacity(0.65), radius: 3)
                .offset(x: 14, y: -13)

        case .ocean:
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.95), lineWidth: 1.2)
                    .background(Circle().fill(Color.cyan.opacity(0.35)))
                    .frame(width: 9, height: 9)
                Circle()
                    .fill(Color.white)
                    .frame(width: 2.4, height: 2.4)
                    .offset(x: -1.6, y: -1.6)
            }
            .offset(x: 14, y: -13)

        case .space:
            Image(systemName: "sparkle")
                .font(.system(size: 12, weight: .black))
                .foregroundStyle(Color(red: 0.45, green: 0.88, blue: 1.0))
                .shadow(color: Color.cyan.opacity(0.85), radius: 3)
                .offset(x: 14, y: -13)
        }
    }
}

// MARK: - Ambient Backdrop Artwork (Rendered BEHIND All Video Cards)

struct FestiveBackdropAtmosphere: View {
    let theme: FestiveTheme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if theme != .classic {
            Canvas { context, size in
                let w = Double(size.width)
                let h = Double(size.height)
                let isDark = colorScheme == .dark

                switch theme {
                case .classic:
                    break

                case .christmas:
                    // Soft frosty top glow & subtle evergreen silhouette hills at bottom
                    let topGlow = CGRect(x: -w * 0.1, y: -h * 0.12, width: w * 1.2, height: h * 0.28)
                    context.fill(Path(ellipseIn: topGlow), with: .color(Color.white.opacity(isDark ? 0.06 : 0.45)))

                    var hill = Path()
                    hill.move(to: CGPoint(x: 0, y: h))
                    hill.addLine(to: CGPoint(x: 0, y: h - 75))
                    hill.addQuadCurve(to: CGPoint(x: w * 0.55, y: h - 50), control: CGPoint(x: w * 0.26, y: h - 115))
                    hill.addQuadCurve(to: CGPoint(x: w, y: h - 80), control: CGPoint(x: w * 0.82, y: h - 18))
                    hill.addLine(to: CGPoint(x: w, y: h))
                    hill.closeSubpath()
                    context.fill(hill, with: .color(Color(red: 0.08, green: 0.46, blue: 0.26).opacity(isDark ? 0.20 : 0.11)))

                case .tet:
                    // Warm auspicious gold halo + delicate plum/peach corner branch silhouettes
                    let halo = CGRect(x: w * 0.15, y: h * 0.06, width: w * 0.70, height: w * 0.70)
                    context.fill(Path(ellipseIn: halo), with: .color(Color(red: 1.0, green: 0.78, blue: 0.18).opacity(isDark ? 0.09 : 0.14)))

                    // Soft cherry branch curving from top-right edge
                    var branch = Path()
                    branch.move(to: CGPoint(x: w + 10, y: 60))
                    branch.addQuadCurve(to: CGPoint(x: w - 125, y: 128), control: CGPoint(x: w - 55, y: 78))
                    branch.move(to: CGPoint(x: w - 55, y: 90))
                    branch.addQuadCurve(to: CGPoint(x: w - 95, y: 155), control: CGPoint(x: w - 72, y: 125))
                    context.stroke(
                        branch,
                        with: .color(Color(red: 0.52, green: 0.22, blue: 0.18).opacity(isDark ? 0.35 : 0.22)),
                        style: StrokeStyle(lineWidth: 3.0, lineCap: .round)
                    )

                    // Soft branch blossoms
                    for (bx, by, isGold) in [(w - 118, 126.0, false), (w - 88, 148.0, true), (w - 52, 92.0, false), (w - 28, 76.0, true)] {
                        drawMiniBlossom(in: &context, x: bx, y: by, radius: 7.5, isMai: isGold, alpha: isDark ? 0.45 : 0.40)
                    }

                case .midAutumn:
                    // Big glowing golden harvest moon at top-right + drifting cloud silhouette
                    let moonR = min(w, h) * 0.16
                    let mx = w - moonR * 0.85
                    let my = moonR * 1.15
                    let outerHalo = CGRect(x: mx - moonR * 1.6, y: my - moonR * 1.6, width: moonR * 3.2, height: moonR * 3.2)
                    context.fill(Path(ellipseIn: outerHalo), with: .color(Color(red: 1.0, green: 0.78, blue: 0.24).opacity(isDark ? 0.12 : 0.18)))
                    let moonRect = CGRect(x: mx - moonR, y: my - moonR, width: moonR * 2, height: moonR * 2)
                    context.fill(Path(ellipseIn: moonRect), with: .color(Color(red: 1.0, green: 0.86, blue: 0.42).opacity(isDark ? 0.30 : 0.38)))

                    // Soft cloud puff across lower moon edge
                    let cloud = Path(roundedRect: CGRect(x: mx - moonR * 1.35, y: my + moonR * 0.32, width: moonR * 1.6, height: moonR * 0.42), cornerRadius: moonR * 0.21)
                    context.fill(cloud, with: .color(Color.white.opacity(isDark ? 0.10 : 0.42)))

                case .ocean:
                    // Sunlit diagonal underwater caustic rays from top + layered bottom waves
                    for i in 0..<3 {
                        var ray = Path()
                        let rx = w * (0.12 + Double(i) * 0.32)
                        ray.move(to: CGPoint(x: rx, y: 0))
                        ray.addLine(to: CGPoint(x: rx + 65, y: 0))
                        ray.addLine(to: CGPoint(x: rx + 145, y: h * 0.55))
                        ray.addLine(to: CGPoint(x: rx + 40, y: h * 0.55))
                        ray.closeSubpath()
                        context.fill(ray, with: .color(Color.cyan.opacity(isDark ? 0.05 : 0.09)))
                    }

                    var wave1 = Path()
                    wave1.move(to: CGPoint(x: 0, y: h))
                    wave1.addLine(to: CGPoint(x: 0, y: h - 70))
                    wave1.addCurve(
                        to: CGPoint(x: w, y: h - 65),
                        control1: CGPoint(x: w * 0.33, y: h - 120),
                        control2: CGPoint(x: w * 0.66, y: h - 20)
                    )
                    wave1.addLine(to: CGPoint(x: w, y: h))
                    wave1.closeSubpath()
                    context.fill(wave1, with: .color(Color(red: 0.02, green: 0.56, blue: 0.84).opacity(isDark ? 0.18 : 0.12)))

                case .space:
                    // Soft cosmic nebula clouds + ringed planet silhouette in top-right background
                    let neb1 = CGRect(x: -w * 0.2, y: h * 0.10, width: w * 0.85, height: w * 0.85)
                    context.fill(Path(ellipseIn: neb1), with: .color(Color(red: 0.25, green: 0.65, blue: 1.0).opacity(isDark ? 0.09 : 0.11)))
                    let neb2 = CGRect(x: w * 0.35, y: h * 0.45, width: w * 0.80, height: w * 0.80)
                    context.fill(Path(ellipseIn: neb2), with: .color(Color(red: 0.72, green: 0.24, blue: 0.92).opacity(isDark ? 0.10 : 0.10)))

                    let pr = min(w, h) * 0.10
                    let px = w - pr * 1.3
                    let py = pr * 1.9
                    context.fill(
                        Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)),
                        with: .color(Color(red: 0.38, green: 0.72, blue: 1.0).opacity(isDark ? 0.20 : 0.22))
                    )
                    var ring = Path(ellipseIn: CGRect(x: -pr * 1.65, y: -pr * 0.38, width: pr * 3.3, height: pr * 0.76))
                    var tr = CGAffineTransform(translationX: px, y: py)
                    tr = tr.rotated(by: -0.35)
                    context.stroke(ring.applying(tr), with: .color(Color.cyan.opacity(isDark ? 0.26 : 0.28)), lineWidth: 2.5)
                }
            }
            .allowsHitTesting(false)
            .ignoresSafeArea()
        }
    }

    private func drawMiniBlossom(in context: inout GraphicsContext, x: Double, y: Double, radius: Double, isMai: Bool, alpha: Double) {
        let pCol = isMai
            ? Color(red: 1.0, green: 0.82, blue: 0.18).opacity(alpha)
            : Color(red: 1.0, green: 0.48, blue: 0.66).opacity(alpha)
        for i in 0..<5 {
            let ang = Double(i) * (2.0 * .pi / 5.0)
            let cx = x + cos(ang) * radius * 0.72
            let cy = y + sin(ang) * radius * 0.72
            let pr = radius * 0.56
            context.fill(Path(ellipseIn: CGRect(x: cx - pr, y: cy - pr, width: pr * 2, height: pr * 2)), with: .color(pCol))
        }
        let cr = radius * 0.36
        context.fill(
            Path(ellipseIn: CGRect(x: x - cr, y: y - cr, width: cr * 2, height: cr * 2)),
            with: .color((isMai ? Color.orange : Color.yellow).opacity(alpha))
        )
    }
}

// MARK: - Festive Header Garland Trim (Gives Instant Seasonal Vibe Without Blocking Content)

struct FestiveHeaderGarland: View {
    let theme: FestiveTheme

    var body: some View {
        if theme != .classic {
            Canvas { context, size in
                let w = Double(size.width)
                let h = Double(size.height)

                switch theme {
                case .classic:
                    break

                case .christmas:
                    // Delicate curved fairy-light cord with warm glowing bulbs
                    var cord = Path()
                    let segments = max(4, Int(w / 72))
                    let segW = w / Double(segments)
                    cord.move(to: CGPoint(x: 0, y: 2))
                    for i in 0..<segments {
                        let x0 = Double(i) * segW
                        let x1 = x0 + segW
                        cord.addQuadCurve(to: CGPoint(x: x1, y: 2), control: CGPoint(x: (x0 + x1) * 0.5, y: h - 3))
                    }
                    context.stroke(cord, with: .color(Color(red: 0.14, green: 0.56, blue: 0.30).opacity(0.65)), lineWidth: 1.2)

                    let bulbColors: [Color] = [
                        Color(red: 1.0, green: 0.26, blue: 0.28),
                        Color(red: 1.0, green: 0.82, blue: 0.20),
                        Color(red: 0.22, green: 0.84, blue: 0.44),
                        Color(red: 0.32, green: 0.82, blue: 1.0)
                    ]
                    for i in 0..<segments {
                        let cx = (Double(i) + 0.5) * segW
                        let cy = h * 0.56
                        let col = bulbColors[i % bulbColors.count]
                        context.fill(Path(ellipseIn: CGRect(x: cx - 5.5, y: cy - 5.5, width: 11, height: 11)), with: .color(col.opacity(0.24)))
                        context.fill(Path(ellipseIn: CGRect(x: cx - 2.6, y: cy - 2.6, width: 5.2, height: 5.2)), with: .color(col))
                    }

                case .tet:
                    // Auspicious red-gold trim + mini hanging lanterns on edges
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: 1.5))
                    line.addLine(to: CGPoint(x: w, y: 1.5))
                    context.stroke(
                        line,
                        with: .linearGradient(
                            Gradient(colors: [Color(red: 0.98, green: 0.78, blue: 0.16), Color(red: 0.90, green: 0.16, blue: 0.16), Color(red: 0.98, green: 0.78, blue: 0.16)]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        lineWidth: 2.0
                    )

                    let lanternXs = [24.0, w - 24.0]
                    for lx in lanternXs {
                        var stringP = Path()
                        stringP.move(to: CGPoint(x: lx, y: 1.5))
                        stringP.addLine(to: CGPoint(x: lx, y: 4.5))
                        context.stroke(stringP, with: .color(Color.yellow.opacity(0.85)), lineWidth: 1.0)
                        context.fill(Path(roundedRect: CGRect(x: lx - 4.5, y: 4.0, width: 9, height: 7.5), cornerRadius: 3.5), with: .color(Color(red: 0.94, green: 0.14, blue: 0.14)))
                        context.fill(Path(CGRect(x: lx - 2.5, y: 3.5, width: 5, height: 1.4)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.20)))
                        context.fill(Path(CGRect(x: lx - 2.5, y: 11.0, width: 5, height: 1.4)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.20)))
                    }

                case .midAutumn:
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: 1.5))
                    line.addLine(to: CGPoint(x: w, y: 1.5))
                    context.stroke(line, with: .color(Color(red: 0.98, green: 0.74, blue: 0.20).opacity(0.65)), lineWidth: 1.6)
                    let count = max(3, Int(w / 110))
                    let step = w / Double(count + 1)
                    for i in 1...count {
                        let sx = Double(i) * step
                        var str = Path()
                        str.move(to: CGPoint(x: sx, y: 1.5))
                        str.addLine(to: CGPoint(x: sx, y: 6.0))
                        context.stroke(str, with: .color(Color.orange.opacity(0.5)), lineWidth: 0.9)
                        context.fill(Path(ellipseIn: CGRect(x: sx - 3.2, y: 5.5, width: 6.4, height: 6.4)), with: .color(Color(red: 1.0, green: 0.80, blue: 0.22)))
                    }

                case .ocean:
                    var wave = Path()
                    wave.move(to: CGPoint(x: 0, y: h * 0.5))
                    let waves = max(6, Int(w / 44))
                    let step = w / Double(waves)
                    for i in 0..<waves {
                        let x0 = Double(i) * step
                        let x1 = x0 + step
                        let ctrlY = (i % 2 == 0) ? 1.5 : h - 1.5
                        wave.addQuadCurve(to: CGPoint(x: x1, y: h * 0.5), control: CGPoint(x: (x0 + x1) * 0.5, y: ctrlY))
                    }
                    context.stroke(wave, with: .color(Color.cyan.opacity(0.55)), lineWidth: 1.8)

                case .space:
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: 2))
                    line.addLine(to: CGPoint(x: w, y: 2))
                    context.stroke(
                        line,
                        with: .linearGradient(
                            Gradient(colors: [Color.purple.opacity(0.65), Color.cyan.opacity(0.75), Color.purple.opacity(0.65)]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        lineWidth: 1.8
                    )
                }
            }
            .frame(height: 13)
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Realistic Multi-Depth Background Particle Engine (Strictly BEHIND Video Cards!)

private struct ParticleSeed {
    let xNorm: Double
    let yOffset: Double
    let speed: Double
    let size: Double
    let phase: Double
    let drift: Double
    let spinSpeed: Double
    let depth: Double   // 0.45 (far) ... 1.0 (near) for organic parallax
    let variant: Int
}

private enum ParticleBank {
    static let seeds: [ParticleSeed] = (0..<26).map { i in
        let d = Double(i)
        let depth = 0.48 + ((d * 0.293).truncatingRemainder(dividingBy: 0.52))
        let xNorm = ((d * 0.61803398875 + 0.07).truncatingRemainder(dividingBy: 1.0))
        let yOffset = ((d * 0.3719 + 0.13).truncatingRemainder(dividingBy: 1.0))
        let speed = (0.022 + ((d * 0.173).truncatingRemainder(dividingBy: 0.030))) * (0.65 + 0.55 * depth)
        let size = (7.0 + ((d * 4.1).truncatingRemainder(dividingBy: 7.5))) * depth
        let phase = d * 1.31
        let drift = (12.0 + ((d * 5.7).truncatingRemainder(dividingBy: 18.0))) * depth
        let spinSpeed = (i % 2 == 0 ? 1.0 : -1.0) * (0.45 + ((d * 0.23).truncatingRemainder(dividingBy: 0.75)))
        return ParticleSeed(
            xNorm: xNorm,
            yOffset: yOffset,
            speed: speed,
            size: size,
            phase: phase,
            drift: drift,
            spinSpeed: spinSpeed,
            depth: depth,
            variant: i % 4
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
            // Realistic 6-branch crystalline snowflakes + soft bokeh snow globes with parallax
            for seed in ParticleBank.seeds {
                let progress = (seed.yOffset + time * seed.speed).truncatingRemainder(dividingBy: 1.0)
                let y = progress * (h + 44.0) - 22.0
                let x = seed.xNorm * w + sin(time * 0.95 + seed.phase) * seed.drift
                let alpha = (isDark ? 0.78 : 0.72) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
                    // Crystalline 6-arm snowflake with V-branches
                    let r = seed.size * 0.95
                    let rot = time * seed.spinSpeed * 0.45 + seed.phase
                    var flake = Path()
                    for arm in 0..<6 {
                        let a = rot + Double(arm) * (.pi / 3.0)
                        let ca = cos(a), sa = sin(a)
                        flake.move(to: CGPoint(x: x, y: y))
                        flake.addLine(to: CGPoint(x: x + ca * r, y: y + sa * r))

                        let bx = x + ca * r * 0.62
                        let by = y + sa * r * 0.62
                        let br = r * 0.32
                        for s in [-1.0, 1.0] {
                            let ba = a + s * 0.62
                            flake.move(to: CGPoint(x: bx, y: by))
                            flake.addLine(to: CGPoint(x: bx + cos(ba) * br, y: by + sin(ba) * br))
                        }
                    }
                    let strokeCol = isDark
                        ? Color.white.opacity(alpha)
                        : Color(red: 0.42, green: 0.68, blue: 0.94).opacity(alpha)
                    context.stroke(flake, with: .color(strokeCol), style: StrokeStyle(lineWidth: 1.15 * seed.depth, lineCap: .round))
                } else {
                    // Soft depth-of-field snow dot
                    let r = seed.size * 0.36
                    let col = isDark
                        ? Color.white.opacity(alpha * 0.65)
                        : Color(red: 0.62, green: 0.80, blue: 0.98).opacity(alpha * 0.65)
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(col))
                }
            }

        case .tet:
            // Realistic 5-petal cherry blossoms (hoa đào), golden apricot blossoms (hoa mai), & 3D tumbling petals
            for seed in ParticleBank.seeds.prefix(22) {
                let progress = (seed.yOffset + time * (seed.speed * 0.85)).truncatingRemainder(dividingBy: 1.0)
                let y = progress * (h + 52.0) - 26.0
                let x = seed.xNorm * w + sin(time * 1.15 + seed.phase) * (seed.drift * 1.35)
                let rot = time * seed.spinSpeed + seed.phase
                let isMai = (seed.variant == 1 || seed.variant == 3)
                let alpha = (isDark ? 0.72 : 0.76) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
                    // Full 5-petal blossom spinning gently in the spring breeze
                    let r = seed.size * 0.72
                    let petalCol = isMai
                        ? Color(red: 1.0, green: 0.80, blue: 0.14).opacity(alpha)
                        : Color(red: 1.0, green: 0.48, blue: 0.66).opacity(alpha)
                    let centerCol = isMai
                        ? Color(red: 0.92, green: 0.38, blue: 0.08).opacity(alpha)
                        : Color(red: 1.0, green: 0.86, blue: 0.24).opacity(alpha)

                    for p in 0..<5 {
                        let ang = rot + Double(p) * (2.0 * .pi / 5.0)
                        let px = x + cos(ang) * r * 0.68
                        let py = y + sin(ang) * r * 0.68
                        let pr = r * 0.52
                        context.fill(
                            Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)),
                            with: .color(petalCol)
                        )
                    }
                    let cr = r * 0.34
                    context.fill(Path(ellipseIn: CGRect(x: x - cr, y: y - cr, width: cr * 2, height: cr * 2)), with: .color(centerCol))
                } else {
                    // Delicate single petal with 3D tumble foreshortening
                    let tumble = 0.35 + 0.65 * abs(cos(time * 1.9 + seed.phase))
                    let pw = seed.size * 0.85
                    let ph = seed.size * 0.48 * tumble
                    var petal = Path()
                    petal.move(to: CGPoint(x: -pw * 0.5, y: 0))
                    petal.addQuadCurve(to: CGPoint(x: pw * 0.5, y: 0), control: CGPoint(x: 0, y: -ph))
                    petal.addQuadCurve(to: CGPoint(x: -pw * 0.5, y: 0), control: CGPoint(x: 0, y: ph * 0.75))
                    petal.closeSubpath()

                    var tr = CGAffineTransform(translationX: x, y: y)
                    tr = tr.rotated(by: rot)
                    let pCol = isMai
                        ? Color(red: 1.0, green: 0.82, blue: 0.20).opacity(alpha * 0.88)
                        : Color(red: 1.0, green: 0.56, blue: 0.72).opacity(alpha * 0.88)
                    context.fill(petal.applying(tr), with: .color(pCol))
                }
            }

        case .midAutumn:
            // Realistic glowing lanterns (with ribs, gold caps & swaying tassel) + 4-point twinkling stars
            for seed in ParticleBank.seeds.prefix(18) {
                if seed.variant == 0 || seed.variant == 1 {
                    let progress = (seed.yOffset + time * (seed.speed * 0.62)).truncatingRemainder(dividingBy: 1.0)
                    let y = h + 38.0 - progress * (h + 76.0)
                    let sway = sin(time * 0.9 + seed.phase) * seed.drift
                    let x = seed.xNorm * w + sway
                    let lw = seed.size * 1.15
                    let lh = seed.size * 1.38
                    let alpha = (isDark ? 0.76 : 0.66) * seed.depth

                    // Warm radial glow aura
                    let glowRect = CGRect(x: x - lw * 1.15, y: y - lh * 0.95, width: lw * 2.3, height: lh * 1.9)
                    context.fill(Path(ellipseIn: glowRect), with: .color(Color.orange.opacity(alpha * 0.26)))

                    // Lantern body
                    let bodyRect = CGRect(x: x - lw * 0.5, y: y - lh * 0.5, width: lw, height: lh)
                    let lanternColor = seed.variant == 0
                        ? Color(red: 0.96, green: 0.34, blue: 0.14).opacity(alpha)
                        : Color(red: 0.98, green: 0.58, blue: 0.12).opacity(alpha)
                    context.fill(Path(roundedRect: bodyRect, cornerRadius: lw * 0.42), with: .color(lanternColor))

                    // Vertical lantern ribs
                    let ribRect = CGRect(x: x - lw * 0.24, y: y - lh * 0.46, width: lw * 0.48, height: lh * 0.92)
                    context.stroke(Path(ellipseIn: ribRect), with: .color(Color.yellow.opacity(alpha * 0.55)), lineWidth: 0.8)

                    // Gold caps top & bottom
                    let capW = lw * 0.52
                    let capH = max(2.0, lh * 0.12)
                    context.fill(Path(CGRect(x: x - capW * 0.5, y: y - lh * 0.52, width: capW, height: capH)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.24).opacity(alpha)))
                    context.fill(Path(CGRect(x: x - capW * 0.5, y: y + lh * 0.42, width: capW, height: capH)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.24).opacity(alpha)))

                    // Gently swaying tassel underneath
                    var tassel = Path()
                    tassel.move(to: CGPoint(x: x, y: y + lh * 0.52))
                    tassel.addLine(to: CGPoint(x: x + sin(time * 2.2 + seed.phase) * 3.0, y: y + lh * 0.52 + lh * 0.42))
                    context.stroke(tassel, with: .color(Color(red: 1.0, green: 0.78, blue: 0.22).opacity(alpha * 0.85)), lineWidth: 1.2)
                } else {
                    // Crisp 4-point twinkling golden star
                    let x = seed.xNorm * w
                    let y = seed.yOffset * h * 0.75
                    let pulse = 0.30 + 0.70 * (0.5 + 0.5 * sin(time * 2.2 + seed.phase))
                    let r = seed.size * 0.52 * pulse
                    drawFourPointStar(in: &context, cx: x, cy: y, rOuter: r, rInner: r * 0.30, color: Color(red: 1.0, green: 0.84, blue: 0.26).opacity((isDark ? 0.82 : 0.65) * pulse))
                }
            }

        case .ocean:
            // Glossy translucent bubbles with curved specular reflection
            for seed in ParticleBank.seeds.prefix(22) {
                let progress = (seed.yOffset + time * (seed.speed * 0.92)).truncatingRemainder(dividingBy: 1.0)
                let y = h + 26.0 - progress * (h + 52.0)
                let x = seed.xNorm * w + sin(time * 1.35 + seed.phase) * (seed.drift * 0.9)
                let r = seed.size * 0.68
                let alpha = (isDark ? 0.60 : 0.48) * seed.depth
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)

                context.fill(Path(ellipseIn: rect), with: .color(Color.cyan.opacity(alpha * 0.22)))
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color((isDark ? Color(red: 0.55, green: 0.90, blue: 1.0) : Color(red: 0.04, green: 0.58, blue: 0.86)).opacity(alpha)),
                    lineWidth: 1.25
                )

                // Crisp top-left curved highlight dot
                let gr = max(1.6, r * 0.28)
                context.fill(
                    Path(ellipseIn: CGRect(x: x - r * 0.52, y: y - r * 0.52, width: gr, height: gr)),
                    with: .color(Color.white.opacity(alpha * 1.15))
                )
            }

        case .space:
            // Multi-depth 4-point twinkling starfield + glowing shooting stars
            for seed in ParticleBank.seeds.prefix(24) {
                let x = seed.xNorm * w
                let y = seed.yOffset * h
                let pulse = 0.25 + 0.75 * (0.5 + 0.5 * sin(time * 2.1 + seed.phase))
                let r = seed.size * 0.42
                let col = (seed.variant == 0 ? Color.cyan : (seed.variant == 1 ? Color(red: 1.0, green: 0.88, blue: 0.45) : Color.white))
                    .opacity((isDark ? 0.78 : 0.50) * pulse * seed.depth)

                if seed.variant == 0 || seed.variant == 1 {
                    drawFourPointStar(in: &context, cx: x, cy: y, rOuter: r, rInner: r * 0.28, color: col)
                } else {
                    let sr = r * 0.45
                    context.fill(Path(ellipseIn: CGRect(x: x - sr, y: y - sr, width: sr * 2, height: sr * 2)), with: .color(col))
                }
            }

            // Smooth diagonal shooting star every 6 seconds
            let cycle = time.truncatingRemainder(dividingBy: 6.0)
            if cycle < 0.95 {
                let p = cycle / 0.95
                let sx = w * (0.12 + 0.72 * p)
                let sy = h * (0.08 + 0.28 * p)
                let fade = sin(p * .pi)
                var trail = Path()
                trail.move(to: CGPoint(x: sx, y: sy))
                trail.addLine(to: CGPoint(x: sx - 58, y: sy - 24))
                context.stroke(
                    trail,
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(fade * 0.9), Color.cyan.opacity(fade * 0.4), Color.clear]),
                        startPoint: CGPoint(x: sx, y: sy),
                        endPoint: CGPoint(x: sx - 58, y: sy - 24)
                    ),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                )
                context.fill(
                    Path(ellipseIn: CGRect(x: sx - 2.5, y: sy - 2.5, width: 5, height: 5)),
                    with: .color(Color.white.opacity(fade * 0.95))
                )
            }
        }
    }

    private func drawFourPointStar(in context: inout GraphicsContext, cx: Double, cy: Double, rOuter: Double, rInner: Double, color: Color) {
        var star = Path()
        for i in 0..<8 {
            let ang = Double(i) * (.pi / 4.0)
            let rad = (i % 2 == 0) ? rOuter : rInner
            let pt = CGPoint(x: cx + cos(ang) * rad, y: cy + sin(ang) * rad)
            if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
        }
        star.closeSubpath()
        context.fill(star, with: .color(color))
    }
}

// MARK: - Visual Theme Picker Sheet (Updates App Icon + Logo + Frame + Backdrop Effects)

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
                                        KidsTubeBrandMark(compact: true, theme: theme)
                                            .scaleEffect(1.25)
                                            .padding(.top, 4)

                                        VStack(spacing: 2) {
                                            Text(theme.title(lang: store.language))
                                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                                .foregroundStyle(.white)
                                            Text(theme.effectLabel(lang: store.language))
                                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                                .foregroundStyle(.white.opacity(0.88))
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
                                    .shadow(color: theme.accentColor.opacity(selected ? 0.40 : 0.16), radius: selected ? 10 : 5, y: 4)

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

                    // Effects & Appearance Card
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
                                Text(store.language == .vi ? "Hiệu ứng nền rơi" : "Background Effects")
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
            .navigationTitle(store.language == .vi ? "Chủ đề & Icon" : "Themes & Icon")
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
