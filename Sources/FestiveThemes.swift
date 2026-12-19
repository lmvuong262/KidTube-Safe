import SwiftUI

// MARK: - 7 Kid-Friendly Themes (Classic, Christmas, Tet, Mid-Autumn, Ocean, Space, Superhero)

enum FestiveTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic
    case christmas
    case tet
    case midAutumn
    case ocean
    case space
    case superhero

    var id: String { rawValue }

    var alternateIconName: String? {
        switch self {
        case .classic: return nil
        case .christmas: return "AppIconChristmas"
        case .tet: return "AppIconTet"
        case .midAutumn: return "AppIconMidAutumn"
        case .ocean: return "AppIconOcean"
        case .space: return "AppIconSpace"
        case .superhero: return "AppIconSuperhero"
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
        case .superhero: return lang == .vi ? "Siêu Nhân" : "Superhero"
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
        case .superhero: return lang == .vi ? "Tia chớp & Sao" : "Lightning & Stars"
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
        case .superhero: return "bolt.shield.fill"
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
        case .superhero: return Color(red: 0.88, green: 0.11, blue: 0.18)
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
        case .superhero: return Color(red: 0.07, green: 0.38, blue: 0.92)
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
        case .superhero:
            return [Color(red: 0.07, green: 0.34, blue: 0.90), Color(red: 0.88, green: 0.11, blue: 0.18)]
        }
    }

    var cardBorderColors: [Color] {
        switch self {
        case .classic:
            return [Color(uiColor: .separator).opacity(0.24), Color(uiColor: .separator).opacity(0.14)]
        case .christmas:
            return [Color(red: 0.92, green: 0.20, blue: 0.26).opacity(0.75), Color(red: 0.14, green: 0.68, blue: 0.38).opacity(0.75)]
        case .tet:
            return [Color(red: 0.99, green: 0.82, blue: 0.22).opacity(0.88), Color(red: 0.92, green: 0.18, blue: 0.18).opacity(0.78)]
        case .midAutumn:
            return [Color(red: 0.99, green: 0.80, blue: 0.26).opacity(0.82), Color(red: 0.95, green: 0.44, blue: 0.12).opacity(0.72)]
        case .ocean:
            return [Color(red: 0.14, green: 0.84, blue: 0.94).opacity(0.78), Color(red: 0.06, green: 0.44, blue: 0.88).opacity(0.68)]
        case .space:
            return [Color(red: 0.32, green: 0.80, blue: 1.0).opacity(0.78), Color(red: 0.64, green: 0.30, blue: 0.98).opacity(0.78)]
        case .superhero:
            return [Color(red: 0.08, green: 0.44, blue: 0.96).opacity(0.88), Color(red: 1.0, green: 0.82, blue: 0.16).opacity(0.88), Color(red: 0.92, green: 0.14, blue: 0.20).opacity(0.88)]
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
            case .superhero:
                return LinearGradient(
                    colors: [Color(red: 0.05, green: 0.10, blue: 0.24), Color(red: 0.12, green: 0.07, blue: 0.20), Color(red: 0.18, green: 0.05, blue: 0.09)],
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
            case .superhero:
                return LinearGradient(
                    colors: [Color(red: 0.89, green: 0.94, blue: 1.0), Color(red: 0.97, green: 0.96, blue: 0.99), Color(red: 1.0, green: 0.92, blue: 0.92)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            }
        }
    }

    var hasParticles: Bool {
        self != .classic
    }
}

// MARK: - Themed Decorative Video Card Frame (Crisp Vector Corner Ornaments + Thematic Rim)

struct FestiveVideoCardFrameOverlay: View {
    let theme: FestiveTheme
    var cornerRadius: CGFloat = 19

    var body: some View {
        ZStack {
            // Outer Thematic Gradient Rim
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: theme.cardBorderColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: theme == .classic ? 0.7 : (theme == .superhero ? 2.1 : 1.7)
                )

            // Secondary subtle inner frame line for festive depth
            if theme == .tet || theme == .superhero || theme == .christmas {
                RoundedRectangle(cornerRadius: max(4, cornerRadius - 3), style: .continuous)
                    .stroke(
                        theme == .tet
                            ? Color(red: 1.0, green: 0.84, blue: 0.24).opacity(0.32)
                            : (theme == .superhero ? Color(red: 1.0, green: 0.82, blue: 0.16).opacity(0.30) : Color.white.opacity(0.26)),
                        lineWidth: 0.8
                    )
                    .padding(3)
            }

            // Lightweight Thematic Corner Accents (Never obscures title or duration badge!)
            if theme != .classic {
                cornerOrnaments
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var cornerOrnaments: some View {
        switch theme {
        case .classic:
            EmptyView()

        case .christmas:
            // Top-left frosted snowflake badge + subtle snowy corner glow
            VStack {
                HStack {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.86, green: 0.14, blue: 0.22), Color(red: 0.10, green: 0.56, blue: 0.30)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.2))
                        Image(systemName: "snowflake")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .shadow(color: Color.black.opacity(0.22), radius: 3, y: 1)
                    .padding(14)
                    Spacer()
                }
                Spacer()
            }

        case .tet:
            // Top-left golden apricot blossom (hoa mai) + top-right crimson-gold corner flourish
            VStack {
                HStack {
                    ZStack {
                        Circle()
                            .fill(Color(red: 0.88, green: 0.12, blue: 0.14))
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color(red: 1.0, green: 0.84, blue: 0.24), lineWidth: 1.4))
                        ZStack {
                            ForEach(0..<5, id: \.self) { i in
                                Circle()
                                    .fill(Color(red: 1.0, green: 0.84, blue: 0.18))
                                    .frame(width: 4.4, height: 4.4)
                                    .offset(y: -3.2)
                                    .rotationEffect(.degrees(Double(i) * 72))
                            }
                            Circle()
                                .fill(Color.orange)
                                .frame(width: 3, height: 3)
                        }
                    }
                    .shadow(color: Color.black.opacity(0.24), radius: 3, y: 1)
                    .padding(14)
                    Spacer()
                }
                Spacer()
            }

        case .midAutumn:
            // Top-left glowing harvest moon & star medallion
            VStack {
                HStack {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.20, green: 0.16, blue: 0.48), Color(red: 0.92, green: 0.44, blue: 0.10)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color(red: 1.0, green: 0.84, blue: 0.28), lineWidth: 1.2))
                        Image(systemName: "moon.stars.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.36))
                    }
                    .shadow(color: Color.orange.opacity(0.35), radius: 3, y: 1)
                    .padding(14)
                    Spacer()
                }
                Spacer()
            }

        case .ocean:
            // Top-left glossy aqua bubble badge
            VStack {
                HStack {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.04, green: 0.72, blue: 0.84), Color(red: 0.04, green: 0.42, blue: 0.82)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.2))
                        Image(systemName: "drop.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .shadow(color: Color.cyan.opacity(0.35), radius: 3, y: 1)
                    .padding(14)
                    Spacer()
                }
                Spacer()
            }

        case .space:
            // Top-left cosmic star emblem
            VStack {
                HStack {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.16, green: 0.12, blue: 0.44), Color(red: 0.48, green: 0.22, blue: 0.90)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color.cyan.opacity(0.85), lineWidth: 1.2))
                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.40))
                    }
                    .shadow(color: Color.purple.opacity(0.38), radius: 3, y: 1)
                    .padding(14)
                    Spacer()
                }
                Spacer()
            }

        case .superhero:
            // Heroic shield lightning badge top-left + subtle comic corner brackets
            ZStack {
                VStack {
                    HStack {
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(red: 0.07, green: 0.36, blue: 0.92), Color(red: 0.88, green: 0.11, blue: 0.18)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 25, height: 25)
                                .overlay(Circle().stroke(Color(red: 1.0, green: 0.84, blue: 0.18), lineWidth: 1.5))
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.20))
                        }
                        .shadow(color: Color(red: 0.07, green: 0.36, blue: 0.92).opacity(0.45), radius: 4, y: 2)
                        .padding(14)
                        Spacer()
                    }
                    Spacer()
                }
            }
        }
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

        case .superhero:
            ZStack {
                Circle()
                    .fill(Color(red: 0.07, green: 0.36, blue: 0.92))
                    .frame(width: 15, height: 15)
                    .overlay(Circle().stroke(Color(red: 1.0, green: 0.84, blue: 0.20), lineWidth: 1.2))
                Image(systemName: "bolt.fill")
                    .font(.system(size: 8.5, weight: .black))
                    .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.20))
            }
            .shadow(color: Color.blue.opacity(0.55), radius: 3)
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
                    let halo = CGRect(x: w * 0.15, y: h * 0.06, width: w * 0.70, height: w * 0.70)
                    context.fill(Path(ellipseIn: halo), with: .color(Color(red: 1.0, green: 0.78, blue: 0.18).opacity(isDark ? 0.09 : 0.14)))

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

                    for (bx, by, isGold) in [(w - 118, 126.0, false), (w - 88, 148.0, true), (w - 52, 92.0, false), (w - 28, 76.0, true)] {
                        drawMiniBlossom(in: &context, x: bx, y: by, radius: 7.5, isMai: isGold, alpha: isDark ? 0.45 : 0.40)
                    }

                case .midAutumn:
                    let moonR = min(w, h) * 0.16
                    let mx = w - moonR * 0.85
                    let my = moonR * 1.15
                    let outerHalo = CGRect(x: mx - moonR * 1.6, y: my - moonR * 1.6, width: moonR * 3.2, height: moonR * 3.2)
                    context.fill(Path(ellipseIn: outerHalo), with: .color(Color(red: 1.0, green: 0.78, blue: 0.24).opacity(isDark ? 0.12 : 0.18)))
                    let moonRect = CGRect(x: mx - moonR, y: my - moonR, width: moonR * 2, height: moonR * 2)
                    context.fill(Path(ellipseIn: moonRect), with: .color(Color(red: 1.0, green: 0.86, blue: 0.42).opacity(isDark ? 0.30 : 0.38)))

                    let cloud = Path(roundedRect: CGRect(x: mx - moonR * 1.35, y: my + moonR * 0.32, width: moonR * 1.6, height: moonR * 0.42), cornerRadius: moonR * 0.21)
                    context.fill(cloud, with: .color(Color.white.opacity(isDark ? 0.10 : 0.42)))

                case .ocean:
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
                    let ring = Path(ellipseIn: CGRect(x: -pr * 1.65, y: -pr * 0.38, width: pr * 3.3, height: pr * 0.76))
                    var tr = CGAffineTransform(translationX: px, y: py)
                    tr = tr.rotated(by: -0.35)
                    context.stroke(ring.applying(tr), with: .color(Color.cyan.opacity(isDark ? 0.26 : 0.28)), lineWidth: 2.5)

                case .superhero:
                    // Comic heroic energy sunburst beams from top center + subtle city skyline silhouette at bottom
                    let cx = w * 0.5
                    let cy = h * 0.12
                    for i in 0..<8 {
                        let a1 = Double(i) * (.pi / 4.0) + 0.12
                        let a2 = a1 + 0.16
                        let r = max(w, h) * 0.95
                        var beam = Path()
                        beam.move(to: CGPoint(x: cx, y: cy))
                        beam.addLine(to: CGPoint(x: cx + cos(a1) * r, y: cy + sin(a1) * r))
                        beam.addLine(to: CGPoint(x: cx + cos(a2) * r, y: cy + sin(a2) * r))
                        beam.closeSubpath()
                        let col = (i % 2 == 0)
                            ? Color(red: 0.08, green: 0.44, blue: 0.96).opacity(isDark ? 0.07 : 0.07)
                            : Color(red: 0.92, green: 0.14, blue: 0.20).opacity(isDark ? 0.06 : 0.06)
                        context.fill(beam, with: .color(col))
                    }

                    // Minimal superhero city skyline silhouette along bottom edge
                    let buildingHeights: [Double] = [52, 86, 44, 102, 68, 92, 58, 78, 46, 84]
                    let bw = w / Double(buildingHeights.count)
                    var skyline = Path()
                    for (idx, bh) in buildingHeights.enumerated() {
                        let bx = Double(idx) * bw
                        skyline.addRect(CGRect(x: bx, y: h - bh, width: bw + 1, height: bh))
                    }
                    context.fill(
                        skyline,
                        with: .color(Color(red: 0.07, green: 0.20, blue: 0.48).opacity(isDark ? 0.22 : 0.08))
                    )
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

// MARK: - Festive Header Garland Trim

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

                case .superhero:
                    // Tri-color heroic comic energy trim (Blue -> Gold -> Red) with mini golden sparks
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: 2.0))
                    line.addLine(to: CGPoint(x: w, y: 2.0))
                    context.stroke(
                        line,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 0.08, green: 0.44, blue: 0.96),
                                Color(red: 1.0, green: 0.84, blue: 0.16),
                                Color(red: 0.92, green: 0.14, blue: 0.20)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        lineWidth: 2.4
                    )

                    let bolts = max(3, Int(w / 120))
                    let step = w / Double(bolts + 1)
                    for i in 1...bolts {
                        let bx = Double(i) * step
                        var bolt = Path()
                        bolt.move(to: CGPoint(x: bx + 1.5, y: 3.0))
                        bolt.addLine(to: CGPoint(x: bx - 2.5, y: 7.2))
                        bolt.addLine(to: CGPoint(x: bx + 0.5, y: 7.2))
                        bolt.addLine(to: CGPoint(x: bx - 1.5, y: 11.5))
                        bolt.addLine(to: CGPoint(x: bx + 3.0, y: 6.4))
                        bolt.addLine(to: CGPoint(x: bx + 0.2, y: 6.4))
                        bolt.closeSubpath()
                        context.fill(bolt, with: .color(Color(red: 1.0, green: 0.84, blue: 0.18)))
                    }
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
    let depth: Double
    let variant: Int
}

private enum ParticleBank {
    static let seeds: [ParticleSeed] = (0..<24).map { i in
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
            for seed in ParticleBank.seeds {
                let progress = (seed.yOffset + time * seed.speed).truncatingRemainder(dividingBy: 1.0)
                let y = progress * (h + 44.0) - 22.0
                let x = seed.xNorm * w + sin(time * 0.95 + seed.phase) * seed.drift
                let alpha = (isDark ? 0.78 : 0.72) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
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
                    let r = seed.size * 0.36
                    let col = isDark
                        ? Color.white.opacity(alpha * 0.65)
                        : Color(red: 0.62, green: 0.80, blue: 0.98).opacity(alpha * 0.65)
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(col))
                }
            }

        case .tet:
            for seed in ParticleBank.seeds.prefix(20) {
                let progress = (seed.yOffset + time * (seed.speed * 0.85)).truncatingRemainder(dividingBy: 1.0)
                let y = progress * (h + 52.0) - 26.0
                let x = seed.xNorm * w + sin(time * 1.15 + seed.phase) * (seed.drift * 1.35)
                let rot = time * seed.spinSpeed + seed.phase
                let isMai = (seed.variant == 1 || seed.variant == 3)
                let alpha = (isDark ? 0.72 : 0.76) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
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
            for seed in ParticleBank.seeds.prefix(18) {
                if seed.variant == 0 || seed.variant == 1 {
                    let progress = (seed.yOffset + time * (seed.speed * 0.62)).truncatingRemainder(dividingBy: 1.0)
                    let y = h + 38.0 - progress * (h + 76.0)
                    let sway = sin(time * 0.9 + seed.phase) * seed.drift
                    let x = seed.xNorm * w + sway
                    let lw = seed.size * 1.15
                    let lh = seed.size * 1.38
                    let alpha = (isDark ? 0.76 : 0.66) * seed.depth

                    let glowRect = CGRect(x: x - lw * 1.15, y: y - lh * 0.95, width: lw * 2.3, height: lh * 1.9)
                    context.fill(Path(ellipseIn: glowRect), with: .color(Color.orange.opacity(alpha * 0.26)))

                    let bodyRect = CGRect(x: x - lw * 0.5, y: y - lh * 0.5, width: lw, height: lh)
                    let lanternColor = seed.variant == 0
                        ? Color(red: 0.96, green: 0.34, blue: 0.14).opacity(alpha)
                        : Color(red: 0.98, green: 0.58, blue: 0.12).opacity(alpha)
                    context.fill(Path(roundedRect: bodyRect, cornerRadius: lw * 0.42), with: .color(lanternColor))

                    let ribRect = CGRect(x: x - lw * 0.24, y: y - lh * 0.46, width: lw * 0.48, height: lh * 0.92)
                    context.stroke(Path(ellipseIn: ribRect), with: .color(Color.yellow.opacity(alpha * 0.55)), lineWidth: 0.8)

                    let capW = lw * 0.52
                    let capH = max(2.0, lh * 0.12)
                    context.fill(Path(CGRect(x: x - capW * 0.5, y: y - lh * 0.52, width: capW, height: capH)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.24).opacity(alpha)))
                    context.fill(Path(CGRect(x: x - capW * 0.5, y: y + lh * 0.42, width: capW, height: capH)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.24).opacity(alpha)))

                    var tassel = Path()
                    tassel.move(to: CGPoint(x: x, y: y + lh * 0.52))
                    tassel.addLine(to: CGPoint(x: x + sin(time * 2.2 + seed.phase) * 3.0, y: y + lh * 0.52 + lh * 0.42))
                    context.stroke(tassel, with: .color(Color(red: 1.0, green: 0.78, blue: 0.22).opacity(alpha * 0.85)), lineWidth: 1.2)
                } else {
                    let x = seed.xNorm * w
                    let y = seed.yOffset * h * 0.75
                    let pulse = 0.30 + 0.70 * (0.5 + 0.5 * sin(time * 2.2 + seed.phase))
                    let r = seed.size * 0.52 * pulse
                    drawFourPointStar(in: &context, cx: x, cy: y, rOuter: r, rInner: r * 0.30, color: Color(red: 1.0, green: 0.84, blue: 0.26).opacity((isDark ? 0.82 : 0.65) * pulse))
                }
            }

        case .ocean:
            for seed in ParticleBank.seeds.prefix(20) {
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

                let gr = max(1.6, r * 0.28)
                context.fill(
                    Path(ellipseIn: CGRect(x: x - r * 0.52, y: y - r * 0.52, width: gr, height: gr)),
                    with: .color(Color.white.opacity(alpha * 1.15))
                )
            }

        case .space:
            for seed in ParticleBank.seeds.prefix(22) {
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

        case .superhero:
            // Heroic rising golden lightning bolts + dynamic comic stars + diagonal energy streaks!
            for seed in ParticleBank.seeds.prefix(20) {
                let progress = (seed.yOffset + time * (seed.speed * 1.15)).truncatingRemainder(dividingBy: 1.0)
                let y = h + 30.0 - progress * (h + 60.0)
                let x = seed.xNorm * w + sin(time * 1.4 + seed.phase) * (seed.drift * 0.7)
                let alpha = (isDark ? 0.76 : 0.62) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
                    // Mini golden comic lightning bolt
                    let s = seed.size * 1.15
                    var bolt = Path()
                    bolt.move(to: CGPoint(x: x + s * 0.14, y: y - s * 0.55))
                    bolt.addLine(to: CGPoint(x: x - s * 0.34, y: y + s * 0.06))
                    bolt.addLine(to: CGPoint(x: x - s * 0.02, y: y + s * 0.06))
                    bolt.addLine(to: CGPoint(x: x - s * 0.18, y: y + s * 0.55))
                    bolt.addLine(to: CGPoint(x: x + s * 0.36, y: y - s * 0.08))
                    bolt.addLine(to: CGPoint(x: x + s * 0.04, y: y - s * 0.08))
                    bolt.closeSubpath()
                    let boltCol = seed.variant == 0
                        ? Color(red: 1.0, green: 0.84, blue: 0.16).opacity(alpha)
                        : Color(red: 0.24, green: 0.72, blue: 1.0).opacity(alpha)
                    context.fill(bolt, with: .color(boltCol))
                } else {
                    // Glowing heroic star
                    let r = seed.size * 0.56
                    let starCol = seed.variant == 2
                        ? Color(red: 0.95, green: 0.22, blue: 0.28).opacity(alpha * 0.85)
                        : Color(red: 1.0, green: 0.86, blue: 0.26).opacity(alpha * 0.90)
                    drawFourPointStar(in: &context, cx: x, cy: y, rOuter: r, rInner: r * 0.34, color: starCol)
                }
            }

            // Periodic heroic diagonal energy streak every 4.5s
            let cycle = time.truncatingRemainder(dividingBy: 4.5)
            if cycle < 0.7 {
                let p = cycle / 0.7
                let sx = w * (0.05 + 0.85 * p)
                let sy = h * (0.78 - 0.55 * p)
                let fade = sin(p * .pi)
                var streak = Path()
                streak.move(to: CGPoint(x: sx, y: sy))
                streak.addLine(to: CGPoint(x: sx - 52, y: sy + 34))
                context.stroke(
                    streak,
                    with: .linearGradient(
                        Gradient(colors: [Color(red: 1.0, green: 0.86, blue: 0.22).opacity(fade * 0.85), Color(red: 0.14, green: 0.56, blue: 1.0).opacity(fade * 0.45), Color.clear]),
                        startPoint: CGPoint(x: sx, y: sy),
                        endPoint: CGPoint(x: sx - 52, y: sy + 34)
                    ),
                    style: StrokeStyle(lineWidth: 2.6, lineCap: .round)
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

// MARK: - Visual Theme Picker Sheet (7 Themes Including Superhero)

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
                                HapticFeedback.selectionChanged()
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    store.setFestiveTheme(theme)
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    VStack(spacing: 10) {
                                        KidsTubeBrandMark(compact: true, theme: theme)
                                            .scaleEffect(1.22)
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
                                    .padding(.vertical, 16)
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
