import SwiftUI

// MARK: - 8 Kid-Friendly Themes (Classic, Christmas, Tet, Mid-Autumn, Ocean, Space, Superhero, Dinosaur)

enum FestiveTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic
    case christmas
    case tet
    case midAutumn
    case ocean
    case space
    case superhero
    case dinosaur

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
        case .dinosaur: return "AppIconDinosaur"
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
        case .dinosaur: return lang == .vi ? "Khủng Long" : "Dino Jungle"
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
        case .superhero: return lang == .vi ? "Tia chớp & Khiên" : "Lightning & Shield"
        case .dinosaur: return lang == .vi ? "Lá rừng & Dấu chân" : "Jungle & Dino Paws"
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
        case .dinosaur: return "pawprint.fill"
        }
    }

    /// Every theme owns a distinct, high-contrast primary hue for effortless recognition
    var accentColor: Color {
        switch self {
        case .classic: return Color(red: 0.90, green: 0.13, blue: 0.18)
        case .christmas: return Color(red: 0.84, green: 0.14, blue: 0.24)
        case .tet: return Color(red: 0.88, green: 0.16, blue: 0.14)
        case .midAutumn: return Color(red: 0.94, green: 0.46, blue: 0.08)
        case .ocean: return Color(red: 0.02, green: 0.56, blue: 0.84)
        case .space: return Color(red: 0.48, green: 0.24, blue: 0.92)
        case .superhero: return Color(red: 0.08, green: 0.36, blue: 0.92)
        case .dinosaur: return Color(red: 0.09, green: 0.56, blue: 0.27)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .classic: return Color(red: 0.15, green: 0.45, blue: 0.96)
        case .christmas: return Color(red: 0.09, green: 0.56, blue: 0.30)
        case .tet: return Color(red: 0.97, green: 0.76, blue: 0.14)
        case .midAutumn: return Color(red: 0.98, green: 0.78, blue: 0.22)
        case .ocean: return Color(red: 0.05, green: 0.74, blue: 0.70)
        case .space: return Color(red: 0.20, green: 0.76, blue: 0.98)
        case .superhero: return Color(red: 0.90, green: 0.14, blue: 0.22)
        case .dinosaur: return Color(red: 0.94, green: 0.64, blue: 0.08)
        }
    }

    var previewGradientColors: [Color] {
        switch self {
        case .classic:
            return [Color(red: 0.94, green: 0.18, blue: 0.22), Color(red: 0.74, green: 0.08, blue: 0.16)]
        case .christmas:
            return [Color(red: 0.84, green: 0.14, blue: 0.24), Color(red: 0.08, green: 0.48, blue: 0.28)]
        case .tet:
            return [Color(red: 0.86, green: 0.13, blue: 0.14), Color(red: 0.95, green: 0.62, blue: 0.10)]
        case .midAutumn:
            return [Color(red: 0.16, green: 0.14, blue: 0.44), Color(red: 0.88, green: 0.42, blue: 0.10)]
        case .ocean:
            return [Color(red: 0.04, green: 0.68, blue: 0.80), Color(red: 0.04, green: 0.36, blue: 0.74)]
        case .space:
            return [Color(red: 0.12, green: 0.09, blue: 0.36), Color(red: 0.48, green: 0.20, blue: 0.88)]
        case .superhero:
            return [Color(red: 0.07, green: 0.34, blue: 0.90), Color(red: 0.88, green: 0.13, blue: 0.22)]
        case .dinosaur:
            return [Color(red: 0.08, green: 0.50, blue: 0.24), Color(red: 0.44, green: 0.66, blue: 0.12), Color(red: 0.90, green: 0.58, blue: 0.08)]
        }
    }

    var cardBorderColors: [Color] {
        cardBorderColors(for: .light)
    }

    func cardBorderColors(for scheme: ColorScheme) -> [Color] {
        let boost: Double = (scheme == .dark) ? 0.92 : 0.76
        switch self {
        case .classic:
            return [
                Color(uiColor: .separator).opacity(scheme == .dark ? 0.34 : 0.22),
                Color(uiColor: .separator).opacity(scheme == .dark ? 0.18 : 0.12)
            ]
        case .christmas:
            return [
                Color(red: 0.90, green: 0.20, blue: 0.28).opacity(boost),
                Color(red: 0.14, green: 0.68, blue: 0.38).opacity(boost)
            ]
        case .tet:
            return [
                Color(red: 0.99, green: 0.80, blue: 0.20).opacity(boost),
                Color(red: 0.92, green: 0.18, blue: 0.18).opacity(boost)
            ]
        case .midAutumn:
            return [
                Color(red: 0.99, green: 0.80, blue: 0.26).opacity(boost),
                Color(red: 0.94, green: 0.44, blue: 0.12).opacity(boost)
            ]
        case .ocean:
            return [
                Color(red: 0.14, green: 0.84, blue: 0.94).opacity(boost),
                Color(red: 0.06, green: 0.46, blue: 0.88).opacity(boost)
            ]
        case .space:
            return [
                Color(red: 0.32, green: 0.82, blue: 1.0).opacity(boost),
                Color(red: 0.66, green: 0.32, blue: 0.98).opacity(boost)
            ]
        case .superhero:
            return [
                Color(red: 0.10, green: 0.46, blue: 0.98).opacity(boost),
                Color(red: 1.0, green: 0.82, blue: 0.18).opacity(boost),
                Color(red: 0.92, green: 0.15, blue: 0.22).opacity(boost)
            ]
        case .dinosaur:
            return [
                Color(red: 0.14, green: 0.72, blue: 0.34).opacity(boost),
                Color(red: 0.56, green: 0.80, blue: 0.18).opacity(boost),
                Color(red: 0.96, green: 0.68, blue: 0.14).opacity(boost)
            ]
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
                    colors: [Color(red: 0.06, green: 0.13, blue: 0.17), Color(red: 0.05, green: 0.13, blue: 0.10), Color(red: 0.06, green: 0.07, blue: 0.09)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .tet:
                return LinearGradient(
                    colors: [Color(red: 0.22, green: 0.05, blue: 0.06), Color(red: 0.15, green: 0.05, blue: 0.05), Color(red: 0.10, green: 0.06, blue: 0.05)],
                    startPoint: .top, endPoint: .bottom
                )
            case .midAutumn:
                return LinearGradient(
                    colors: [Color(red: 0.08, green: 0.08, blue: 0.22), Color(red: 0.14, green: 0.09, blue: 0.18), Color(red: 0.15, green: 0.09, blue: 0.07)],
                    startPoint: .top, endPoint: .bottom
                )
            case .ocean:
                return LinearGradient(
                    colors: [Color(red: 0.03, green: 0.16, blue: 0.24), Color(red: 0.03, green: 0.11, blue: 0.18), Color(red: 0.03, green: 0.06, blue: 0.12)],
                    startPoint: .top, endPoint: .bottom
                )
            case .space:
                return LinearGradient(
                    colors: [Color(red: 0.07, green: 0.05, blue: 0.20), Color(red: 0.12, green: 0.06, blue: 0.24), Color(red: 0.04, green: 0.04, blue: 0.11)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .superhero:
                return LinearGradient(
                    colors: [Color(red: 0.05, green: 0.10, blue: 0.22), Color(red: 0.09, green: 0.07, blue: 0.17), Color(red: 0.16, green: 0.05, blue: 0.08)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .dinosaur:
                return LinearGradient(
                    colors: [Color(red: 0.04, green: 0.14, blue: 0.09), Color(red: 0.07, green: 0.14, blue: 0.08), Color(red: 0.11, green: 0.09, blue: 0.05)],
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
                    colors: [Color(red: 0.92, green: 0.96, blue: 1.0), Color(red: 0.95, green: 0.98, blue: 0.96), Color(red: 0.98, green: 0.95, blue: 0.96)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .tet:
                return LinearGradient(
                    colors: [Color(red: 1.0, green: 0.94, blue: 0.92), Color(red: 1.0, green: 0.97, blue: 0.90), Color(red: 0.99, green: 0.94, blue: 0.92)],
                    startPoint: .top, endPoint: .bottom
                )
            case .midAutumn:
                return LinearGradient(
                    colors: [Color(red: 0.94, green: 0.94, blue: 1.0), Color(red: 1.0, green: 0.96, blue: 0.90), Color(red: 0.99, green: 0.95, blue: 0.89)],
                    startPoint: .top, endPoint: .bottom
                )
            case .ocean:
                return LinearGradient(
                    colors: [Color(red: 0.89, green: 0.97, blue: 1.0), Color(red: 0.92, green: 0.99, blue: 0.98), Color(red: 0.91, green: 0.95, blue: 1.0)],
                    startPoint: .top, endPoint: .bottom
                )
            case .space:
                return LinearGradient(
                    colors: [Color(red: 0.93, green: 0.92, blue: 1.0), Color(red: 0.96, green: 0.94, blue: 1.0), Color(red: 0.93, green: 0.96, blue: 1.0)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .superhero:
                return LinearGradient(
                    colors: [Color(red: 0.91, green: 0.95, blue: 1.0), Color(red: 0.97, green: 0.97, blue: 0.99), Color(red: 1.0, green: 0.94, blue: 0.94)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            case .dinosaur:
                return LinearGradient(
                    colors: [Color(red: 0.91, green: 0.98, blue: 0.93), Color(red: 0.96, green: 0.99, blue: 0.91), Color(red: 1.0, green: 0.97, blue: 0.90)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            }
        }
    }

    var hasParticles: Bool {
        self != .classic
    }
}

// MARK: - Glassmorphism Thematic Video Card Frame (Adaptive Light/Dark + Crisp Vector Medallion)

struct FestiveVideoCardFrameOverlay: View {
    let theme: FestiveTheme
    var cornerRadius: CGFloat = 19
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = (colorScheme == .dark)
        ZStack {
            // 1. Primary Thematic Gradient Bezel
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: theme.cardBorderColors(for: colorScheme),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: theme == .classic ? 0.7 : 1.65
                )

            // 2. Refined Glassmorphism Specular Top Sheen
            RoundedRectangle(cornerRadius: max(4, cornerRadius - 1.5), style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(theme == .classic ? (isDark ? 0.08 : 0.35) : (isDark ? 0.22 : 0.48)),
                            Color.white.opacity(0.0)
                        ],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 0.8
                )
                .padding(1.5)

            // 3. Sleek Thematic Corner Medallion + Subtle Accent (Never crowds title or duration badge!)
            if theme != .classic {
                cornerOrnaments
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var cornerOrnaments: some View {
        VStack {
            HStack(alignment: .top) {
                medallionBadge
                Spacer()
                topRightAccent
            }
            Spacer()
        }
        .padding(13)
    }

    @ViewBuilder
    private var medallionBadge: some View {
        switch theme {
        case .classic:
            EmptyView()

        case .christmas:
            themedCircleBadge(
                colors: [Color(red: 0.86, green: 0.14, blue: 0.24), Color(red: 0.10, green: 0.56, blue: 0.30)],
                rim: Color.white.opacity(0.90)
            ) {
                Image(systemName: "snowflake")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.white)
            }

        case .tet:
            themedCircleBadge(
                colors: [Color(red: 0.90, green: 0.14, blue: 0.15), Color(red: 0.96, green: 0.46, blue: 0.10)],
                rim: Color(red: 1.0, green: 0.85, blue: 0.24)
            ) {
                ZStack {
                    ForEach(0..<5, id: \.self) { i in
                        Circle()
                            .fill(Color(red: 1.0, green: 0.86, blue: 0.22))
                            .frame(width: 4.0, height: 4.0)
                            .offset(y: -3.0)
                            .rotationEffect(.degrees(Double(i) * 72))
                    }
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 2.6, height: 2.6)
                }
            }

        case .midAutumn:
            themedCircleBadge(
                colors: [Color(red: 0.18, green: 0.15, blue: 0.46), Color(red: 0.92, green: 0.44, blue: 0.10)],
                rim: Color(red: 1.0, green: 0.84, blue: 0.28)
            ) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.34))
            }

        case .ocean:
            themedCircleBadge(
                colors: [Color(red: 0.06, green: 0.78, blue: 0.88), Color(red: 0.04, green: 0.42, blue: 0.84)],
                rim: Color.white.opacity(0.90)
            ) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
            }

        case .space:
            themedCircleBadge(
                colors: [Color(red: 0.14, green: 0.10, blue: 0.42), Color(red: 0.56, green: 0.24, blue: 0.94)],
                rim: Color(red: 0.42, green: 0.88, blue: 1.0)
            ) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color(red: 0.56, green: 0.92, blue: 1.0))
            }

        case .superhero:
            themedCircleBadge(
                colors: [Color(red: 0.07, green: 0.36, blue: 0.92), Color(red: 0.90, green: 0.13, blue: 0.22)],
                rim: Color(red: 1.0, green: 0.84, blue: 0.20)
            ) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 11, weight: .black))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.22))
            }

        case .dinosaur:
            themedCircleBadge(
                colors: [Color(red: 0.09, green: 0.56, blue: 0.26), Color(red: 0.86, green: 0.58, blue: 0.08)],
                rim: Color(red: 0.92, green: 0.98, blue: 0.66)
            ) {
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(Color(red: 1.0, green: 0.90, blue: 0.34))
            }
        }
    }

    @ViewBuilder
    private var topRightAccent: some View {
        switch theme {
        case .classic:
            EmptyView()
        case .christmas:
            Image(systemName: "sparkle")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.92))
                .shadow(color: Color.cyan.opacity(0.6), radius: 3)
        case .tet:
            Circle()
                .fill(Color(red: 1.0, green: 0.84, blue: 0.20))
                .frame(width: 7, height: 7)
                .overlay(Circle().stroke(Color(red: 0.90, green: 0.16, blue: 0.16), lineWidth: 1.2))
        case .midAutumn:
            Image(systemName: "star.fill")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.30))
                .shadow(color: Color.orange.opacity(0.55), radius: 3)
        case .ocean:
            Circle()
                .stroke(Color.white.opacity(0.88), lineWidth: 1.2)
                .background(Circle().fill(Color.cyan.opacity(0.32)))
                .frame(width: 9, height: 9)
        case .space:
            Image(systemName: "star.fill")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color(red: 0.48, green: 0.90, blue: 1.0))
                .shadow(color: Color.purple.opacity(0.7), radius: 3)
        case .superhero:
            Image(systemName: "star.fill")
                .font(.system(size: 10, weight: .black))
                .foregroundStyle(Color(red: 1.0, green: 0.84, blue: 0.18))
                .shadow(color: Color.red.opacity(0.6), radius: 3)
        case .dinosaur:
            Image(systemName: "leaf.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color(red: 0.52, green: 0.92, blue: 0.34))
                .shadow(color: Color.black.opacity(0.45), radius: 2)
        }
    }

    private func themedCircleBadge<Content: View>(
        colors: [Color],
        rim: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 22, height: 22)
                .overlay(Circle().stroke(rim, lineWidth: 1.2))
            content()
        }
        .shadow(color: Color.black.opacity(0.24), radius: 3, y: 1)
    }
}

// MARK: - Themed In-App Brand Logo (Transforms Instantly with All 8 Themes)

struct KidsTubeBrandMark: View {
    let compact: Bool
    var theme: FestiveTheme = .classic

    var body: some View {
        let avatarSize: CGFloat = compact ? 34 : 38
        HStack(spacing: compact ? 0 : 7) {
            ZStack {
                Image("BapBoAvatar")
                    .resizable()
                    .scaledToFill()
                    .frame(width: avatarSize, height: avatarSize)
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
                    .shadow(color: theme.accentColor.opacity(0.26), radius: 4, y: 2)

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
                    .frame(width: 14, height: 3.4)
                    .offset(x: 0, y: 3)

                Circle()
                    .fill(Color.white)
                    .frame(width: 4.4, height: 4.4)
                    .offset(x: -5, y: -5)
            }
            .frame(width: 16, height: 14)
            .rotationEffect(.degrees(-18))
            .offset(x: -11, y: -14)

        case .tet:
            miniLogoBadge(fill: Color(red: 0.90, green: 0.14, blue: 0.14), rim: Color(red: 1.0, green: 0.86, blue: 0.22)) {
                ZStack {
                    ForEach(0..<5, id: \.self) { i in
                        Circle()
                            .fill(Color(red: 1.0, green: 0.86, blue: 0.18))
                            .frame(width: 3.2, height: 3.2)
                            .offset(y: -2.4)
                            .rotationEffect(.degrees(Double(i) * 72))
                    }
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 2.2, height: 2.2)
                }
            }

        case .midAutumn:
            miniLogoBadge(fill: Color(red: 0.18, green: 0.15, blue: 0.46), rim: Color(red: 1.0, green: 0.85, blue: 0.28)) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.30))
            }

        case .ocean:
            miniLogoBadge(fill: Color(red: 0.04, green: 0.66, blue: 0.84), rim: Color.white) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 8.0, weight: .bold))
                    .foregroundStyle(.white)
            }

        case .space:
            miniLogoBadge(fill: Color(red: 0.20, green: 0.12, blue: 0.56), rim: Color(red: 0.44, green: 0.88, blue: 1.0)) {
                Image(systemName: "sparkle")
                    .font(.system(size: 9.0, weight: .black))
                    .foregroundStyle(Color(red: 0.54, green: 0.92, blue: 1.0))
            }

        case .superhero:
            miniLogoBadge(fill: Color(red: 0.07, green: 0.36, blue: 0.92), rim: Color(red: 1.0, green: 0.84, blue: 0.20)) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 8.5, weight: .black))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.20))
            }

        case .dinosaur:
            miniLogoBadge(fill: Color(red: 0.09, green: 0.56, blue: 0.26), rim: Color(red: 0.96, green: 0.82, blue: 0.24)) {
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 8.0, weight: .bold))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.28))
            }
        }
    }

    private func miniLogoBadge<Content: View>(fill: Color, rim: Color, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Circle()
                .fill(fill)
                .frame(width: 15, height: 15)
                .overlay(Circle().stroke(rim, lineWidth: 1.2))
            content()
        }
        .shadow(color: Color.black.opacity(0.28), radius: 2.5, y: 1)
        .offset(x: 13, y: -13)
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
                    let topGlow = CGRect(x: -w * 0.1, y: -h * 0.12, width: w * 1.2, height: h * 0.26)
                    context.fill(Path(ellipseIn: topGlow), with: .color(Color.white.opacity(isDark ? 0.05 : 0.42)))

                    var hill = Path()
                    hill.move(to: CGPoint(x: 0, y: h))
                    hill.addLine(to: CGPoint(x: 0, y: h - 72))
                    hill.addQuadCurve(to: CGPoint(x: w * 0.55, y: h - 48), control: CGPoint(x: w * 0.26, y: h - 110))
                    hill.addQuadCurve(to: CGPoint(x: w, y: h - 76), control: CGPoint(x: w * 0.82, y: h - 18))
                    hill.addLine(to: CGPoint(x: w, y: h))
                    hill.closeSubpath()
                    context.fill(hill, with: .color(Color(red: 0.08, green: 0.46, blue: 0.26).opacity(isDark ? 0.18 : 0.09)))

                case .tet:
                    let halo = CGRect(x: w * 0.16, y: h * 0.06, width: w * 0.68, height: w * 0.68)
                    context.fill(Path(ellipseIn: halo), with: .color(Color(red: 1.0, green: 0.78, blue: 0.18).opacity(isDark ? 0.08 : 0.11)))

                    var branch = Path()
                    branch.move(to: CGPoint(x: w + 10, y: 58))
                    branch.addQuadCurve(to: CGPoint(x: w - 122, y: 124), control: CGPoint(x: w - 54, y: 76))
                    branch.move(to: CGPoint(x: w - 54, y: 88))
                    branch.addQuadCurve(to: CGPoint(x: w - 92, y: 152), control: CGPoint(x: w - 70, y: 122))
                    context.stroke(
                        branch,
                        with: .color(Color(red: 0.52, green: 0.22, blue: 0.18).opacity(isDark ? 0.34 : 0.20)),
                        style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
                    )

                    for (bx, by, isGold) in [(w - 116, 122.0, false), (w - 86, 144.0, true), (w - 50, 90.0, false), (w - 26, 74.0, true)] {
                        drawMiniBlossom(in: &context, x: bx, y: by, radius: 7.2, isMai: isGold, alpha: isDark ? 0.44 : 0.38)
                    }

                case .midAutumn:
                    let moonR = min(w, h) * 0.14
                    let cx = w - moonR * 1.02
                    let cy = 92.0
                    let outerHalo = CGRect(x: cx - moonR * 1.9, y: cy - moonR * 1.9, width: moonR * 3.8, height: moonR * 3.8)
                    context.fill(Path(ellipseIn: outerHalo), with: .color(Color(red: 1.0, green: 0.84, blue: 0.34).opacity(isDark ? 0.11 : 0.14)))
                    let moonRect = CGRect(x: cx - moonR, y: cy - moonR, width: moonR * 2, height: moonR * 2)
                    context.fill(Path(ellipseIn: moonRect), with: .color(Color(red: 1.0, green: 0.89, blue: 0.48).opacity(isDark ? 0.28 : 0.32)))

                    var cloud = Path()
                    cloud.addRoundedRect(in: CGRect(x: cx - moonR * 1.5, y: cy + moonR * 0.44, width: moonR * 2.1, height: 15), cornerSize: CGSize(width: 8, height: 8))
                    context.fill(cloud, with: .color(Color.white.opacity(isDark ? 0.08 : 0.38)))

                case .ocean:
                    for idx in 0..<3 {
                        let baseY = h - 38.0 - Double(idx) * 28.0
                        var wave = Path()
                        wave.move(to: CGPoint(x: 0, y: h))
                        wave.addLine(to: CGPoint(x: 0, y: baseY))
                        let step = max(32.0, w / 8.0)
                        var x = 0.0
                        while x <= w + step {
                            let y = baseY + sin((x / w) * .pi * 2.4 + Double(idx) * 1.25) * 13.0
                            wave.addLine(to: CGPoint(x: x, y: y))
                            x += step
                        }
                        wave.addLine(to: CGPoint(x: w, y: h))
                        wave.closeSubpath()
                        let alpha = isDark ? (0.09 + Double(idx) * 0.03) : (0.07 + Double(idx) * 0.025)
                        context.fill(wave, with: .color(Color(red: 0.05, green: 0.66, blue: 0.88).opacity(alpha)))
                    }

                case .space:
                    let neb1 = CGRect(x: -w * 0.15, y: h * 0.08, width: w * 0.82, height: w * 0.62)
                    context.fill(Path(ellipseIn: neb1), with: .color(Color(red: 0.46, green: 0.22, blue: 0.96).opacity(isDark ? 0.16 : 0.07)))
                    let neb2 = CGRect(x: w * 0.36, y: h * 0.56, width: w * 0.78, height: w * 0.58)
                    context.fill(Path(ellipseIn: neb2), with: .color(Color(red: 0.14, green: 0.68, blue: 0.98).opacity(isDark ? 0.12 : 0.07)))

                    let px = w - 68.0
                    let py = 112.0
                    let pr = 22.0
                    context.fill(
                        Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)),
                        with: .color(Color(red: 0.68, green: 0.52, blue: 1.0).opacity(isDark ? 0.30 : 0.20))
                    )
                    var ring = Path()
                    ring.addEllipse(in: CGRect(x: px - pr * 1.85, y: py - pr * 0.45, width: pr * 3.7, height: pr * 0.9))
                    context.stroke(ring, with: .color(Color(red: 0.42, green: 0.88, blue: 1.0).opacity(isDark ? 0.34 : 0.24)), lineWidth: 2.0)

                case .superhero:
                    // Subtle dynamic spotlight sunburst behind cards
                    let origin = CGPoint(x: w * 0.5, y: h * 0.26)
                    let radius = max(w, h) * 0.95
                    for i in 0..<10 {
                        let a0 = (Double(i) / 10.0) * .pi * 2.0
                        let a1 = a0 + 0.13
                        var ray = Path()
                        ray.move(to: origin)
                        ray.addLine(to: CGPoint(x: origin.x + cos(a0) * radius, y: origin.y + sin(a0) * radius))
                        ray.addLine(to: CGPoint(x: origin.x + cos(a1) * radius, y: origin.y + sin(a1) * radius))
                        ray.closeSubpath()
                        let col = (i % 2 == 0)
                            ? Color(red: 0.10, green: 0.46, blue: 0.98)
                            : Color(red: 0.96, green: 0.22, blue: 0.28)
                        context.fill(ray, with: .color(col.opacity(isDark ? 0.065 : 0.045)))
                    }

                    // Minimalist skyline silhouette at bottom edge
                    let widths: [Double] = [34, 24, 42, 28, 36, 26, 46, 30, 38, 28, 40, 32]
                    let heights: [Double] = [36, 54, 42, 64, 46, 34, 58, 44, 50, 38, 56, 40]
                    var bx = 0.0
                    var idx = 0
                    while bx < w {
                        let bw = widths[idx % widths.count]
                        let bh = heights[idx % heights.count]
                        context.fill(
                            Path(CGRect(x: bx, y: h - bh, width: bw - 2, height: bh)),
                            with: .color(Color(red: 0.08, green: 0.18, blue: 0.44).opacity(isDark ? 0.24 : 0.065))
                        )
                        bx += bw
                        idx += 1
                    }

                case .dinosaur:
                    // Warm sunlit jungle canopy glow at top-right
                    let sunRect = CGRect(x: w * 0.56, y: -h * 0.06, width: w * 0.58, height: w * 0.58)
                    context.fill(Path(ellipseIn: sunRect), with: .color(Color(red: 0.98, green: 0.80, blue: 0.24).opacity(isDark ? 0.08 : 0.14)))

                    // Soft distant volcanic ridge silhouette along bottom
                    var ridge = Path()
                    ridge.move(to: CGPoint(x: 0, y: h))
                    ridge.addLine(to: CGPoint(x: 0, y: h - 62))
                    ridge.addQuadCurve(to: CGPoint(x: w * 0.34, y: h - 84), control: CGPoint(x: w * 0.18, y: h - 104))
                    ridge.addLine(to: CGPoint(x: w * 0.44, y: h - 118))
                    ridge.addLine(to: CGPoint(x: w * 0.50, y: h - 118))
                    ridge.addLine(to: CGPoint(x: w * 0.62, y: h - 78))
                    ridge.addQuadCurve(to: CGPoint(x: w, y: h - 68), control: CGPoint(x: w * 0.82, y: h - 98))
                    ridge.addLine(to: CGPoint(x: w, y: h))
                    ridge.closeSubpath()
                    context.fill(ridge, with: .color(Color(red: 0.08, green: 0.44, blue: 0.22).opacity(isDark ? 0.18 : 0.08)))

                    // Foreground tropical rolling fern hills
                    var fernHill = Path()
                    fernHill.move(to: CGPoint(x: 0, y: h))
                    fernHill.addLine(to: CGPoint(x: 0, y: h - 42))
                    fernHill.addQuadCurve(to: CGPoint(x: w * 0.52, y: h - 30), control: CGPoint(x: w * 0.26, y: h - 68))
                    fernHill.addQuadCurve(to: CGPoint(x: w, y: h - 48), control: CGPoint(x: w * 0.78, y: h - 10))
                    fernHill.addLine(to: CGPoint(x: w, y: h))
                    fernHill.closeSubpath()
                    context.fill(fernHill, with: .color(Color(red: 0.14, green: 0.60, blue: 0.26).opacity(isDark ? 0.20 : 0.10)))
                }
            }
            .allowsHitTesting(false)
            .ignoresSafeArea()
        }
    }

    private func drawMiniBlossom(in context: inout GraphicsContext, x: Double, y: Double, radius: Double, isMai: Bool, alpha: Double) {
        let petalColor = isMai
            ? Color(red: 1.0, green: 0.84, blue: 0.18).opacity(alpha)
            : Color(red: 1.0, green: 0.56, blue: 0.72).opacity(alpha)
        for i in 0..<5 {
            let a = (Double(i) / 5.0) * .pi * 2.0
            let px = x + cos(a) * radius * 0.58
            let py = y + sin(a) * radius * 0.58
            let pr = radius * 0.44
            context.fill(Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)), with: .color(petalColor))
        }
        context.fill(
            Path(ellipseIn: CGRect(x: x - 2.2, y: y - 2.2, width: 4.4, height: 4.4)),
            with: .color(Color(red: 0.96, green: 0.56, blue: 0.10).opacity(alpha))
        )
    }
}

// MARK: - Festive Header Garland Trim (Crisp Thematic Accent Line)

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
                    context.stroke(cord, with: .color(Color(red: 0.14, green: 0.56, blue: 0.30).opacity(0.60)), lineWidth: 1.2)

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
                        context.fill(Path(ellipseIn: CGRect(x: cx - 5.2, y: cy - 5.2, width: 10.4, height: 10.4)), with: .color(col.opacity(0.22)))
                        context.fill(Path(ellipseIn: CGRect(x: cx - 2.5, y: cy - 2.5, width: 5.0, height: 5.0)), with: .color(col))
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
                    let count = max(5, Int(w / 68))
                    let step = w / Double(count)
                    for i in 0..<count {
                        let cx = (Double(i) + 0.5) * step
                        let isGold = (i % 2 == 0)
                        context.fill(
                            Path(ellipseIn: CGRect(x: cx - 2.6, y: 5.0, width: 5.2, height: 5.2)),
                            with: .color(isGold ? Color(red: 1.0, green: 0.82, blue: 0.18) : Color(red: 1.0, green: 0.46, blue: 0.66))
                        )
                    }

                case .midAutumn:
                    var ribbon = Path()
                    ribbon.move(to: CGPoint(x: 0, y: 2))
                    ribbon.addLine(to: CGPoint(x: w, y: 2))
                    context.stroke(ribbon, with: .color(Color(red: 0.98, green: 0.76, blue: 0.22).opacity(0.65)), lineWidth: 1.4)

                    let count = max(4, Int(w / 82))
                    let step = w / Double(count)
                    for i in 0..<count {
                        let cx = (Double(i) + 0.5) * step
                        let lantern = CGRect(x: cx - 3.6, y: 3.5, width: 7.2, height: 7.2)
                        let col = (i % 2 == 0) ? Color(red: 0.98, green: 0.34, blue: 0.12) : Color(red: 1.0, green: 0.72, blue: 0.14)
                        context.fill(Path(ellipseIn: lantern), with: .color(col))
                    }

                case .ocean:
                    var wave = Path()
                    wave.move(to: CGPoint(x: 0, y: h * 0.5))
                    var x = 0.0
                    while x <= w {
                        let y = h * 0.5 + sin(x * 0.085) * 3.0
                        wave.addLine(to: CGPoint(x: x, y: y))
                        x += 8.0
                    }
                    context.stroke(
                        wave,
                        with: .linearGradient(
                            Gradient(colors: [Color.cyan, Color(red: 0.06, green: 0.54, blue: 0.92), Color.teal]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        lineWidth: 1.7
                    )

                case .space:
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: h * 0.45))
                    line.addLine(to: CGPoint(x: w, y: h * 0.45))
                    context.stroke(
                        line,
                        with: .linearGradient(
                            Gradient(colors: [Color.clear, Color(red: 0.56, green: 0.36, blue: 0.98).opacity(0.70), Color(red: 0.24, green: 0.82, blue: 1.0).opacity(0.75), Color.clear]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        lineWidth: 1.6
                    )
                    let count = max(5, Int(w / 62))
                    for i in 0..<count {
                        let cx = (Double(i) + 0.5) * (w / Double(count))
                        let r: Double = (i % 2 == 0) ? 2.5 : 1.7
                        context.fill(
                            Path(ellipseIn: CGRect(x: cx - r, y: h * 0.45 - r, width: r * 2, height: r * 2)),
                            with: .color(i % 2 == 0 ? Color(red: 0.44, green: 0.88, blue: 1.0) : Color.white)
                        )
                    }

                case .superhero:
                    var stripe = Path()
                    stripe.move(to: CGPoint(x: 0, y: 2))
                    stripe.addLine(to: CGPoint(x: w, y: 2))
                    context.stroke(
                        stripe,
                        with: .linearGradient(
                            Gradient(colors: [Color(red: 0.08, green: 0.42, blue: 0.96), Color(red: 1.0, green: 0.82, blue: 0.16), Color(red: 0.92, green: 0.14, blue: 0.22)]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        lineWidth: 2.2
                    )
                    let count = max(4, Int(w / 78))
                    let step = w / Double(count)
                    for i in 0..<count {
                        let cx = (Double(i) + 0.5) * step
                        var bolt = Path()
                        bolt.move(to: CGPoint(x: cx + 1.4, y: 3.5))
                        bolt.addLine(to: CGPoint(x: cx - 2.6, y: 8.2))
                        bolt.addLine(to: CGPoint(x: cx + 0.2, y: 8.2))
                        bolt.addLine(to: CGPoint(x: cx - 1.4, y: 12.2))
                        bolt.addLine(to: CGPoint(x: cx + 2.8, y: 7.2))
                        bolt.addLine(to: CGPoint(x: cx + 0.1, y: 7.2))
                        bolt.closeSubpath()
                        context.fill(bolt, with: .color(Color(red: 1.0, green: 0.84, blue: 0.18)))
                    }

                case .dinosaur:
                    // Lush emerald jungle vine wave with tiny leaves & amber buds
                    var vine = Path()
                    vine.move(to: CGPoint(x: 0, y: h * 0.48))
                    var x = 0.0
                    while x <= w {
                        let y = h * 0.48 + sin(x * 0.075) * 2.8
                        vine.addLine(to: CGPoint(x: x, y: y))
                        x += 8.0
                    }
                    context.stroke(
                        vine,
                        with: .linearGradient(
                            Gradient(colors: [Color(red: 0.09, green: 0.56, blue: 0.26), Color(red: 0.44, green: 0.74, blue: 0.14), Color(red: 0.94, green: 0.64, blue: 0.08)]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        lineWidth: 1.8
                    )
                    let count = max(5, Int(w / 66))
                    let step = w / Double(count)
                    for i in 0..<count {
                        let cx = (Double(i) + 0.5) * step
                        let cy = h * 0.50 + sin(cx * 0.075) * 2.8
                        let isLeaf = (i % 2 == 0)
                        if isLeaf {
                            var leaf = Path()
                            leaf.addEllipse(in: CGRect(x: cx - 3.6, y: cy - 2.0, width: 7.2, height: 4.0))
                            context.fill(leaf, with: .color(Color(red: 0.18, green: 0.72, blue: 0.30)))
                        } else {
                            context.fill(
                                Path(ellipseIn: CGRect(x: cx - 2.2, y: cy - 2.2, width: 4.4, height: 4.4)),
                                with: .color(Color(red: 0.98, green: 0.72, blue: 0.14))
                            )
                        }
                    }
                }
            }
            .frame(height: 13)
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Adaptive Multi-Depth Background Particle Engine (Strictly BEHIND Video Cards!)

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
    static let isLowMemoryDevice: Bool = ProcessInfo.processInfo.physicalMemory < 3_200_000_000

    static let seeds: [ParticleSeed] = {
        let count = isLowMemoryDevice ? 16 : 22
        return (0..<count).map { i in
            let d = Double(i)
            let depth = 0.48 + ((d * 0.293).truncatingRemainder(dividingBy: 0.52))
            let xNorm = ((d * 0.61803398875 + 0.07).truncatingRemainder(dividingBy: 1.0))
            let yOffset = ((d * 0.3719 + 0.13).truncatingRemainder(dividingBy: 1.0))
            let speed = (0.020 + ((d * 0.173).truncatingRemainder(dividingBy: 0.028))) * (0.65 + 0.55 * depth)
            let size = (6.8 + ((d * 4.1).truncatingRemainder(dividingBy: 7.2))) * depth
            let phase = d * 1.31
            let drift = (11.0 + ((d * 5.7).truncatingRemainder(dividingBy: 17.0))) * depth
            let spinSpeed = (i % 2 == 0 ? 1.0 : -1.0) * (0.42 + ((d * 0.23).truncatingRemainder(dividingBy: 0.72)))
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
    }()
}

struct FestiveParticlesOverlay: View {
    let theme: FestiveTheme
    let isActive: Bool
    @Environment(\.colorScheme) private var colorScheme

    private var frameInterval: TimeInterval {
        ParticleBank.isLowMemoryDevice ? (1.0 / 20.0) : (1.0 / 24.0)
    }

    var body: some View {
        if theme.hasParticles && isActive {
            TimelineView(.animation(minimumInterval: frameInterval, paused: !isActive)) { timeline in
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
                let alpha = (isDark ? 0.74 : 0.68) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
                    let r = seed.size * 0.92
                    let rot = time * seed.spinSpeed * 0.45 + seed.phase
                    drawSnowflake(in: &context, x: x, y: y, radius: r, rotation: rot, color: Color.white.opacity(alpha))
                } else {
                    let r = seed.size * 0.42
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                        with: .color((isDark ? Color.white : Color(red: 0.76, green: 0.90, blue: 1.0)).opacity(alpha))
                    )
                }
            }

        case .tet:
            for seed in ParticleBank.seeds {
                let progress = (seed.yOffset + time * seed.speed * 0.92).truncatingRemainder(dividingBy: 1.0)
                let y = progress * (h + 48.0) - 24.0
                let x = seed.xNorm * w + sin(time * 1.15 + seed.phase) * seed.drift * 1.2
                let rot = time * seed.spinSpeed + seed.phase
                let alpha = (isDark ? 0.80 : 0.72) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
                    drawTetBlossom(
                        in: &context,
                        x: x, y: y,
                        radius: seed.size * 0.76,
                        rotation: rot,
                        petalColor: Color(red: 1.0, green: 0.82, blue: 0.16).opacity(alpha),
                        centerColor: Color(red: 0.92, green: 0.42, blue: 0.08).opacity(alpha)
                    )
                } else if seed.variant == 2 {
                    drawTetBlossom(
                        in: &context,
                        x: x, y: y,
                        radius: seed.size * 0.72,
                        rotation: rot,
                        petalColor: Color(red: 1.0, green: 0.56, blue: 0.74).opacity(alpha),
                        centerColor: Color(red: 1.0, green: 0.84, blue: 0.24).opacity(alpha)
                    )
                } else {
                    drawFallingPetal(
                        in: &context,
                        x: x, y: y,
                        size: seed.size * 0.82,
                        rotation: rot * 1.3,
                        color: Color(red: 1.0, green: 0.62, blue: 0.76).opacity(alpha * 0.9)
                    )
                }
            }

        case .midAutumn:
            for seed in ParticleBank.seeds {
                let raw = (seed.yOffset + time * seed.speed * 0.68).truncatingRemainder(dividingBy: 1.0)
                let y = (1.0 - raw) * (h + 56.0) - 28.0
                let x = seed.xNorm * w + sin(time * 0.82 + seed.phase) * seed.drift * 0.85
                let alpha = (isDark ? 0.78 : 0.68) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
                    let lw = seed.size * 1.02
                    let lh = seed.size * 1.24
                    let glowRect = CGRect(x: x - lw * 1.05, y: y - lh * 0.85, width: lw * 2.1, height: lh * 1.8)
                    context.fill(Path(ellipseIn: glowRect), with: .color(Color(red: 1.0, green: 0.70, blue: 0.16).opacity(alpha * 0.24)))
                    let bodyRect = CGRect(x: x - lw * 0.5, y: y - lh * 0.5, width: lw, height: lh)
                    context.fill(
                        Path(roundedRect: bodyRect, cornerRadius: lw * 0.36),
                        with: .color(Color(red: 0.98, green: 0.42, blue: 0.12).opacity(alpha))
                    )
                    let coreRect = CGRect(x: x - lw * 0.24, y: y - lh * 0.22, width: lw * 0.48, height: lh * 0.44)
                    context.fill(Path(ellipseIn: coreRect), with: .color(Color(red: 1.0, green: 0.90, blue: 0.44).opacity(alpha)))
                } else {
                    let twinkle = 0.5 + 0.5 * sin(time * 2.8 + seed.phase)
                    drawSparkleStar(
                        in: &context,
                        x: x, y: y,
                        radius: seed.size * 0.54 * (0.7 + 0.3 * twinkle),
                        color: Color(red: 1.0, green: 0.86, blue: 0.30).opacity(alpha * (0.45 + 0.55 * twinkle))
                    )
                }
            }

        case .ocean:
            for seed in ParticleBank.seeds {
                let raw = (seed.yOffset + time * seed.speed * 0.96).truncatingRemainder(dividingBy: 1.0)
                let y = (1.0 - raw) * (h + 44.0) - 22.0
                let x = seed.xNorm * w + sin(time * 1.32 + seed.phase) * seed.drift
                let r = seed.size * 0.70
                let alpha = (isDark ? 0.68 : 0.62) * seed.depth

                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(Color(red: 0.28, green: 0.86, blue: 1.0).opacity(alpha * 0.18)))
                context.stroke(Path(ellipseIn: rect), with: .color((isDark ? Color(red: 0.62, green: 0.94, blue: 1.0) : Color(red: 0.08, green: 0.62, blue: 0.88)).opacity(alpha * 0.82)), lineWidth: 1.2)
                let hr = max(1.3, r * 0.26)
                context.fill(
                    Path(ellipseIn: CGRect(x: x - r * 0.42 - hr, y: y - r * 0.42 - hr, width: hr * 2, height: hr * 2)),
                    with: .color(Color.white.opacity(alpha))
                )
            }

        case .space:
            for seed in ParticleBank.seeds {
                let x = seed.xNorm * w
                let y = seed.yOffset * h
                let twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(time * (1.8 + seed.depth * 1.8) + seed.phase))
                let alpha = (isDark ? 0.88 : 0.52) * twinkle * seed.depth
                let col: Color = (seed.variant == 0)
                    ? Color(red: 0.46, green: 0.90, blue: 1.0)
                    : (seed.variant == 1 ? Color(red: 1.0, green: 0.88, blue: 0.48) : Color.white)
                drawSparkleStar(in: &context, x: x, y: y, radius: seed.size * 0.58 * (0.75 + 0.35 * twinkle), color: col.opacity(alpha))
            }

            for m in 0..<2 {
                let cycle = (time * 0.26 + Double(m) * 0.52).truncatingRemainder(dividingBy: 1.0)
                if cycle < 0.30 {
                    let p = cycle / 0.30
                    let startX = w * (0.28 + Double(m) * 0.46)
                    let startY = h * (0.08 + Double(m) * 0.14)
                    let headX = startX + p * w * 0.44
                    let headY = startY + p * h * 0.24
                    let tailX = headX - 54.0
                    let tailY = headY - 30.0
                    var meteor = Path()
                    meteor.move(to: CGPoint(x: tailX, y: tailY))
                    meteor.addLine(to: CGPoint(x: headX, y: headY))
                    let fade = sin(p * .pi)
                    context.stroke(
                        meteor,
                        with: .linearGradient(
                            Gradient(colors: [Color.clear, Color(red: 0.52, green: 0.92, blue: 1.0).opacity(0.82 * fade)]),
                            startPoint: CGPoint(x: tailX, y: tailY),
                            endPoint: CGPoint(x: headX, y: headY)
                        ),
                        style: StrokeStyle(lineWidth: 2.1, lineCap: .round)
                    )
                    context.fill(
                        Path(ellipseIn: CGRect(x: headX - 2.6, y: headY - 2.6, width: 5.2, height: 5.2)),
                        with: .color(Color.white.opacity(0.92 * fade))
                    )
                }
            }

        case .superhero:
            for seed in ParticleBank.seeds {
                let raw = (seed.yOffset + time * seed.speed * 1.12).truncatingRemainder(dividingBy: 1.0)
                let y = (1.0 - raw) * (h + 48.0) - 24.0
                let x = seed.xNorm * w + sin(time * 1.15 + seed.phase) * seed.drift * 0.72
                let alpha = (isDark ? 0.80 : 0.64) * seed.depth

                if seed.variant == 0 {
                    drawMiniLightning(
                        in: &context,
                        x: x, y: y,
                        size: seed.size * 0.96,
                        color: Color(red: 1.0, green: 0.84, blue: 0.18).opacity(alpha)
                    )
                } else if seed.variant == 1 {
                    let col = (seed.depth > 0.74)
                        ? Color(red: 0.14, green: 0.52, blue: 1.0)
                        : Color(red: 0.96, green: 0.20, blue: 0.26)
                    drawSparkleStar(in: &context, x: x, y: y, radius: seed.size * 0.60, color: col.opacity(alpha))
                } else {
                    let r = seed.size * 0.30
                    let col = (seed.variant == 2) ? Color(red: 1.0, green: 0.84, blue: 0.22) : Color(red: 0.28, green: 0.74, blue: 1.0)
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                        with: .color(col.opacity(alpha * 0.78))
                    )
                }
            }

        case .dinosaur:
            for seed in ParticleBank.seeds {
                let progress = (seed.yOffset + time * seed.speed * 0.84).truncatingRemainder(dividingBy: 1.0)
                let alpha = (isDark ? 0.76 : 0.64) * seed.depth

                if seed.variant == 0 || seed.variant == 1 {
                    // Gently fluttering tropical jungle leaves descending
                    let y = progress * (h + 48.0) - 24.0
                    let x = seed.xNorm * w + sin(time * 1.05 + seed.phase) * seed.drift * 1.25
                    let rot = time * seed.spinSpeed * 0.85 + seed.phase
                    let leafCol = (seed.variant == 0)
                        ? Color(red: 0.16, green: 0.70, blue: 0.32).opacity(alpha)
                        : Color(red: 0.52, green: 0.78, blue: 0.18).opacity(alpha)
                    drawJungleLeafParticle(in: &context, x: x, y: y, size: seed.size * 0.94, rotation: rot, color: leafCol)
                } else if seed.variant == 2 {
                    // Warm golden jungle firefly spores floating gently upward
                    let y = (1.0 - progress) * (h + 44.0) - 22.0
                    let x = seed.xNorm * w + sin(time * 1.45 + seed.phase) * seed.drift * 0.75
                    let pulse = 0.55 + 0.45 * sin(time * 2.6 + seed.phase)
                    let r = seed.size * 0.32 * pulse
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - r * 2.2, y: y - r * 2.2, width: r * 4.4, height: r * 4.4)),
                        with: .color(Color(red: 1.0, green: 0.84, blue: 0.24).opacity(alpha * 0.25 * pulse))
                    )
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                        with: .color(Color(red: 1.0, green: 0.90, blue: 0.38).opacity(alpha * pulse))
                    )
                } else {
                    // Subtle floating mini dino paw print
                    let y = (1.0 - progress) * (h + 48.0) - 24.0
                    let x = seed.xNorm * w + sin(time * 0.85 + seed.phase) * seed.drift * 0.65
                    drawMiniDinoPaw(
                        in: &context,
                        x: x, y: y,
                        size: seed.size * 0.82,
                        color: (isDark ? Color(red: 0.96, green: 0.78, blue: 0.24) : Color(red: 0.14, green: 0.58, blue: 0.28)).opacity(alpha * 0.65)
                    )
                }
            }
        }
    }

    private func drawSnowflake(in context: inout GraphicsContext, x: Double, y: Double, radius: Double, rotation: Double, color: Color) {
        var path = Path()
        for arm in 0..<6 {
            let a = rotation + Double(arm) * (.pi / 3.0)
            let ca = cos(a), sa = sin(a)
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x + ca * radius, y: y + sa * radius))
            let bx = x + ca * radius * 0.62
            let by = y + sa * radius * 0.62
            let branchLen = radius * 0.34
            for side in [-1.0, 1.0] {
                let ba = a + side * 0.65
                path.move(to: CGPoint(x: bx, y: by))
                path.addLine(to: CGPoint(x: bx + cos(ba) * branchLen, y: by + sin(ba) * branchLen))
            }
        }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
    }

    private func drawTetBlossom(in context: inout GraphicsContext, x: Double, y: Double, radius: Double, rotation: Double, petalColor: Color, centerColor: Color) {
        let pr = radius * 0.44
        for i in 0..<5 {
            let a = rotation + (Double(i) / 5.0) * .pi * 2.0
            let px = x + cos(a) * radius * 0.56
            let py = y + sin(a) * radius * 0.56
            context.fill(Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)), with: .color(petalColor))
        }
        let cr = radius * 0.28
        context.fill(Path(ellipseIn: CGRect(x: x - cr, y: y - cr, width: cr * 2, height: cr * 2)), with: .color(centerColor))
    }

    private func drawFallingPetal(in context: inout GraphicsContext, x: Double, y: Double, size: Double, rotation: Double, color: Color) {
        var ctx = context
        ctx.translateBy(x: x, y: y)
        ctx.rotate(by: Angle(radians: rotation))
        let rect = CGRect(x: -size * 0.5, y: -size * 0.28, width: size, height: size * 0.56)
        ctx.fill(Path(ellipseIn: rect), with: .color(color))
    }

    private func drawJungleLeafParticle(in context: inout GraphicsContext, x: Double, y: Double, size: Double, rotation: Double, color: Color) {
        var ctx = context
        ctx.translateBy(x: x, y: y)
        ctx.rotate(by: Angle(radians: rotation))
        var leaf = Path()
        leaf.move(to: CGPoint(x: -size * 0.55, y: 0))
        leaf.addQuadCurve(to: CGPoint(x: size * 0.55, y: 0), control: CGPoint(x: 0, y: -size * 0.52))
        leaf.addQuadCurve(to: CGPoint(x: -size * 0.55, y: 0), control: CGPoint(x: 0, y: size * 0.52))
        leaf.closeSubpath()
        ctx.fill(leaf, with: .color(color))
        var vein = Path()
        vein.move(to: CGPoint(x: -size * 0.44, y: 0))
        vein.addLine(to: CGPoint(x: size * 0.42, y: 0))
        ctx.stroke(vein, with: .color(Color.white.opacity(0.45)), lineWidth: 0.8)
    }

    private func drawMiniDinoPaw(in context: inout GraphicsContext, x: Double, y: Double, size: Double, color: Color) {
        let padR = size * 0.28
        context.fill(
            Path(ellipseIn: CGRect(x: x - padR, y: y + size * 0.04 - padR * 0.85, width: padR * 2, height: padR * 1.7)),
            with: .color(color)
        )
        let toes: [(Double, Double, Double)] = [
            (-0.26, -0.22, 0.13),
            (0.0,   -0.30, 0.14),
            (0.26,  -0.22, 0.13)
        ]
        for (ox, oy, tr) in toes {
            let r = size * tr
            context.fill(
                Path(ellipseIn: CGRect(x: x + size * ox - r, y: y + size * oy - r * 1.2, width: r * 2, height: r * 2.4)),
                with: .color(color)
            )
        }
    }

    private func drawSparkleStar(in context: inout GraphicsContext, x: Double, y: Double, radius: Double, color: Color) {
        var path = Path()
        let inner = radius * 0.28
        for i in 0..<8 {
            let a = Double(i) * (.pi / 4.0)
            let r = (i % 2 == 0) ? radius : inner
            let pt = CGPoint(x: x + cos(a) * r, y: y + sin(a) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }

    private func drawMiniLightning(in context: inout GraphicsContext, x: Double, y: Double, size: Double, color: Color) {
        var p = Path()
        p.move(to: CGPoint(x: x + size * 0.15, y: y - size * 0.55))
        p.addLine(to: CGPoint(x: x - size * 0.34, y: y + size * 0.05))
        p.addLine(to: CGPoint(x: x - size * 0.02, y: y + size * 0.05))
        p.addLine(to: CGPoint(x: x - size * 0.18, y: y + size * 0.55))
        p.addLine(to: CGPoint(x: x + size * 0.34, y: y - size * 0.08))
        p.addLine(to: CGPoint(x: x + size * 0.04, y: y - size * 0.08))
        p.closeSubpath()
        context.fill(p, with: .color(color))
    }
}

// MARK: - Visual Theme Picker Sheet (Symmetrical 2x4 Grid for All 8 Themes)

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
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    store.setFestiveTheme(theme)
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    VStack(spacing: 9) {
                                        KidsTubeBrandMark(compact: true, theme: theme)
                                            .scaleEffect(1.18)
                                            .padding(.top, 4)

                                        VStack(spacing: 2) {
                                            Text(theme.title(lang: store.language))
                                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(theme.effectLabel(lang: store.language))
                                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                                .foregroundStyle(.white.opacity(0.90))
                                                .lineLimit(1)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .padding(.horizontal, 8)
                                    .background(
                                        ZStack {
                                            LinearGradient(
                                                colors: theme.previewGradientColors,
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.22), Color.clear],
                                                startPoint: .top,
                                                endPoint: .center
                                            )
                                        }
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .stroke(selected ? Color.white : Color.white.opacity(0.18), lineWidth: selected ? 3.0 : 0.8)
                                    )
                                    .shadow(color: theme.accentColor.opacity(selected ? 0.42 : 0.16), radius: selected ? 10 : 5, y: 4)

                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.white)
                                            .shadow(color: Color.black.opacity(0.25), radius: 2, y: 1)
                                            .padding(9)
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
            .navigationTitle(store.language == .vi ? "Chủ đề & Icon (8)" : "Themes & Icon (8)")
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
