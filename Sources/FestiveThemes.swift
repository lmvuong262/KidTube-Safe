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

    /// Luminous, high-contrast foreground tint for icons, active labels, and lock buttons in Dark Mode
    func readableAccentColor(for scheme: ColorScheme) -> Color {
        guard scheme == .dark else { return accentColor }
        switch self {
        case .classic: return Color(red: 1.0, green: 0.36, blue: 0.38)
        case .christmas: return Color(red: 1.0, green: 0.38, blue: 0.44)
        case .tet: return Color(red: 1.0, green: 0.42, blue: 0.34)
        case .midAutumn: return Color(red: 1.0, green: 0.70, blue: 0.24)
        case .ocean: return Color(red: 0.24, green: 0.84, blue: 1.0)
        case .space: return Color(red: 0.72, green: 0.56, blue: 1.0)
        case .superhero: return Color(red: 0.38, green: 0.68, blue: 1.0)
        case .dinosaur: return Color(red: 0.32, green: 0.88, blue: 0.52)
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

// MARK: - Illustrated Picture-Frame Video Card Decoration (Double Frame + Stitched Bottom + Cute Corner Characters)

struct FestiveVideoCardFrameOverlay: View, Equatable {
    let theme: FestiveTheme
    var cornerRadius: CGFloat = 19
    var showCornerCharacters: Bool = true
    let colorScheme: ColorScheme

    /// Outward bleed only when corner characters are enabled; small 2pt pad otherwise so stroke never clips.
    private var bleed: CGFloat { showCornerCharacters ? 18 : 2 }

    var body: some View {
        if theme == .classic {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    Color(uiColor: .separator).opacity(colorScheme == .dark ? 0.34 : 0.22),
                    lineWidth: 0.7
                )
                .allowsHitTesting(false)
        } else {
            Canvas { context, size in
                let b = Double(bleed)
                let cw = max(1.0, Double(size.width) - b * 2.0)
                let ch = max(1.0, Double(size.height) - b * 2.0)
                let cr = Double(cornerRadius)
                let cardRect = CGRect(x: b, y: b, width: cw, height: ch)
                let thumbH = max(40.0, (cw - 18.0) * 9.0 / 16.0)
                let thumbBottomY = b + 9.0 + thumbH

                drawDoublePictureFrame(in: &context, rect: cardRect, radius: cr)
                if showCornerCharacters {
                    drawRightBarMotifs(in: &context, rect: cardRect, thumbBottomY: thumbBottomY)
                    drawCornerCharacters(in: &context, rect: cardRect, thumbBottomY: thumbBottomY)
                }
            }
            .padding(-bleed)
            .allowsHitTesting(false)
        }
    }

    // MARK: - 1. Vibrant Double Frame + Playful Bottom Stitched Line

    private func drawDoublePictureFrame(in context: inout GraphicsContext, rect: CGRect, radius: Double) {
        let outerPath = Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        let innerRect = rect.insetBy(dx: 3.6, dy: 3.6)
        let innerPath = Path(roundedRect: innerRect, cornerRadius: max(6.0, radius - 3.6), style: .continuous)

        let outerColors = theme.cardBorderColors(for: colorScheme)
        let innerColor: Color
        let dashColor: Color

        switch theme {
        case .classic:
            return
        case .christmas:
            innerColor = Color.white.opacity(0.88)
            dashColor = Color.white.opacity(0.92)
        case .tet:
            innerColor = Color(red: 1.0, green: 0.88, blue: 0.34).opacity(0.92)
            dashColor = Color(red: 1.0, green: 0.88, blue: 0.34).opacity(0.95)
        case .midAutumn:
            innerColor = Color(red: 1.0, green: 0.86, blue: 0.38).opacity(0.86)
            dashColor = Color(red: 1.0, green: 0.88, blue: 0.42).opacity(0.92)
        case .ocean:
            innerColor = Color.white.opacity(0.84)
            dashColor = Color(red: 0.80, green: 0.97, blue: 1.0).opacity(0.92)
        case .space:
            innerColor = Color(red: 0.56, green: 0.92, blue: 1.0).opacity(0.82)
            dashColor = Color(red: 0.72, green: 0.96, blue: 1.0).opacity(0.90)
        case .superhero:
            innerColor = Color(red: 1.0, green: 0.86, blue: 0.24).opacity(0.92)
            dashColor = Color(red: 1.0, green: 0.88, blue: 0.28).opacity(0.95)
        case .dinosaur:
            innerColor = Color(red: 0.90, green: 0.98, blue: 0.66).opacity(0.88)
            dashColor = Color(red: 1.0, green: 0.88, blue: 0.36).opacity(0.92)
        }

        // Bold outer theme border
        context.stroke(
            outerPath,
            with: .linearGradient(
                Gradient(colors: outerColors),
                startPoint: CGPoint(x: rect.minX, y: rect.minY),
                endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
            ),
            lineWidth: 3.4
        )

        // Crisp contrasting inner line
        context.stroke(innerPath, with: .color(innerColor), lineWidth: 1.05)

        // Playful stitched dashes along bottom bar (just like an illustrated kids picture frame)
        let yDash = rect.maxY - 1.6
        var x = rect.minX + 34.0
        let xEnd = rect.maxX - 42.0
        var stitch = Path()
        while x < xEnd {
            let segEnd = min(x + 11.0, xEnd)
            stitch.move(to: CGPoint(x: x, y: yDash))
            stitch.addLine(to: CGPoint(x: segEnd, y: yDash))
            x += 18.0
        }
        context.stroke(stitch, with: .color(dashColor), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
    }

    // MARK: - 2. Right-Side Vertical Garland Motifs (Leaves / Blossoms / Stars / Bubbles)

    private func drawRightBarMotifs(in context: inout GraphicsContext, rect: CGRect, thumbBottomY: Double) {
        let rx = rect.maxX - 1.2
        let yStart = rect.minY + 46.0
        let yStop = min(rect.maxY - 42.0, thumbBottomY + 14.0)
        guard yStop > yStart + 10.0 else { return }

        var y = yStart
        var idx = 0
        while y <= yStop {
            switch theme {
            case .classic:
                break
            case .christmas:
                // Mini holly leaves + red berry
                context.fill(Path(ellipseIn: CGRect(x: rx - 5.2, y: y - 2.5, width: 5.2, height: 5.0)), with: .color(Color(red: 0.10, green: 0.64, blue: 0.30)))
                context.fill(Path(ellipseIn: CGRect(x: rx, y: y - 2.5, width: 5.2, height: 5.0)), with: .color(Color(red: 0.08, green: 0.54, blue: 0.24)))
                context.fill(Path(ellipseIn: CGRect(x: rx - 2.2, y: y - 2.2, width: 4.4, height: 4.4)), with: .color(Color(red: 0.94, green: 0.16, blue: 0.20)))
            case .tet:
                let isMai = (idx % 2 == 0)
                drawMiniFivePetalBlossom(
                    in: &context, cx: rx, cy: y, r: 4.4,
                    petal: isMai ? Color(red: 1.0, green: 0.84, blue: 0.18) : Color(red: 1.0, green: 0.52, blue: 0.70),
                    center: isMai ? Color(red: 0.92, green: 0.36, blue: 0.08) : Color(red: 1.0, green: 0.86, blue: 0.24)
                )
            case .midAutumn:
                drawFourStar(in: &context, cx: rx, cy: y, r: idx % 2 == 0 ? 4.8 : 3.4, color: Color(red: 1.0, green: 0.86, blue: 0.30))
            case .ocean:
                let br: Double = idx % 2 == 0 ? 3.8 : 2.8
                let bRect = CGRect(x: rx - br, y: y - br, width: br * 2, height: br * 2)
                context.fill(Path(ellipseIn: bRect), with: .color(Color(red: 0.34, green: 0.88, blue: 1.0).opacity(0.45)))
                context.stroke(Path(ellipseIn: bRect), with: .color(Color.white.opacity(0.92)), lineWidth: 1.0)
            case .space:
                drawFourStar(in: &context, cx: rx, cy: y, r: idx % 2 == 0 ? 4.8 : 3.4, color: idx % 2 == 0 ? Color(red: 0.44, green: 0.90, blue: 1.0) : Color(red: 1.0, green: 0.88, blue: 0.42))
            case .superhero:
                if idx % 2 == 0 {
                    drawMiniBolt(in: &context, cx: rx, cy: y, s: 8.5, fill: Color(red: 1.0, green: 0.85, blue: 0.18))
                } else {
                    drawFourStar(in: &context, cx: rx, cy: y, r: 3.8, color: Color.white)
                }
            case .dinosaur:
                let leafCol = idx % 2 == 0 ? Color(red: 0.18, green: 0.72, blue: 0.30) : Color(red: 0.52, green: 0.82, blue: 0.18)
                context.fill(Path(ellipseIn: CGRect(x: rx - 4.8, y: y - 2.6, width: 9.6, height: 5.2)), with: .color(leafCol))
                context.fill(Path(ellipseIn: CGRect(x: rx - 1.4, y: y - 1.4, width: 2.8, height: 2.8)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.24)))
            }
            y += 28.0
            idx += 1
        }
    }

    // MARK: - 3. Cute Illustrated Characters Perched ON the Frame Corners (Zero Top-Left Blocking!)

    private func drawCornerCharacters(in context: inout GraphicsContext, rect: CGRect, thumbBottomY: Double) {
        let trX = rect.maxX - 8.0
        let trY = rect.minY + 8.0
        let blX = rect.minX + 7.0
        let blY = thumbBottomY - 12.0
        let brX = rect.maxX - 9.0
        let brY = rect.maxY - 5.0

        switch theme {
        case .classic:
            break

        case .christmas:
            // Faithfully inspired by the classic illustrated Christmas frame:
            // Santa top-right + Christmas Tree bottom-left of thumbnail + Snowman bottom-right!
            drawCuteSanta(in: &context, cx: trX, cy: trY, sc: 0.92)
            drawCuteChristmasTree(in: &context, cx: blX, cy: blY, sc: 0.96)
            drawCuteSnowman(in: &context, cx: brX, cy: brY, sc: 0.84)

        case .tet:
            // Red Tet Lantern top-right + Golden Apricot Branch left + Banh Chung bottom-right!
            drawCuteTetLantern(in: &context, cx: trX, cy: trY + 4.0, sc: 0.95)
            drawCuteTetBlossomBranch(in: &context, cx: blX, cy: blY, sc: 0.95)
            drawCuteBanhChung(in: &context, cx: brX, cy: brY, sc: 0.88)

        case .midAutumn:
            // Full Moon & Jade Rabbit top-right + Warm Lantern left + Star Lantern bottom-right!
            drawCuteMoonBunny(in: &context, cx: trX, cy: trY, sc: 0.92)
            drawCuteMidAutumnLantern(in: &context, cx: blX, cy: blY, sc: 0.95)
            drawCuteStarLantern(in: &context, cx: brX, cy: brY, sc: 0.90)

        case .ocean:
            // Cute Smiling Whale top-right + Coral & Seaweed left + Cute Starfish bottom-right!
            drawCuteOceanWhale(in: &context, cx: trX - 2.0, cy: trY + 1.0, sc: 0.92)
            drawCuteOceanCoral(in: &context, cx: blX, cy: blY + 2.0, sc: 0.95)
            drawCuteStarfish(in: &context, cx: brX, cy: brY, sc: 0.90)

        case .space:
            // Cute Ringed Saturn Planet top-right + Cute Rocket left + Smiling Star bottom-right!
            drawCuteSaturnPlanet(in: &context, cx: trX - 2.0, cy: trY + 2.0, sc: 0.92)
            drawCuteRocket(in: &context, cx: blX, cy: blY, sc: 0.95)
            drawCuteSmilingStar(in: &context, cx: brX, cy: brY, sc: 0.88)

        case .superhero:
            // Heroic 3-Color Shield top-right + Golden Comic Lightning left + Hero Star Badge bottom-right!
            drawHeroShield(in: &context, cx: trX - 1.0, cy: trY + 1.0, sc: 0.92)
            drawHeroLightningCrest(in: &context, cx: blX, cy: blY, sc: 0.95)
            drawHeroStarMedal(in: &context, cx: brX, cy: brY, sc: 0.88)

        case .dinosaur:
            // Cute Baby Green Dino top-right + Tropical Jungle Leaves left + Hatched Dino Egg bottom-right!
            drawCuteBabyDino(in: &context, cx: trX - 2.0, cy: trY + 1.0, sc: 0.92)
            drawCuteJungleCluster(in: &context, cx: blX, cy: blY + 2.0, sc: 0.95)
            drawCuteDinoEgg(in: &context, cx: brX, cy: brY, sc: 0.88)
        }
    }

    // MARK: - Christmas Illustrations

    private func drawCuteSanta(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        // Fluffy white beard
        let beardRect = CGRect(x: cx - 19 * sc, y: cy - 6 * sc, width: 38 * sc, height: 25 * sc)
        context.fill(Path(ellipseIn: beardRect), with: .color(.white))
        context.stroke(Path(ellipseIn: beardRect), with: .color(Color.black.opacity(0.10)), lineWidth: 1.0)

        // Red coat collar with 3 white buttons
        let collar = CGRect(x: cx - 12 * sc, y: cy + 14 * sc, width: 24 * sc, height: 7 * sc)
        context.fill(Path(roundedRect: collar, cornerRadius: 3.5 * sc), with: .color(Color(red: 0.88, green: 0.14, blue: 0.18)))
        for k in [-1.0, 0.0, 1.0] {
            context.fill(Path(ellipseIn: CGRect(x: cx + k * 4.8 * sc - 1.3 * sc, y: cy + 16.2 * sc, width: 2.6 * sc, height: 2.6 * sc)), with: .color(.white))
        }

        // Warm peach face
        context.fill(Path(ellipseIn: CGRect(x: cx - 12.5 * sc, y: cy - 10 * sc, width: 25 * sc, height: 17 * sc)), with: .color(Color(red: 1.0, green: 0.89, blue: 0.78)))

        // Red Santa hat
        var hat = Path()
        hat.move(to: CGPoint(x: cx - 14 * sc, y: cy - 6 * sc))
        hat.addLine(to: CGPoint(x: cx + 14 * sc, y: cy - 6 * sc))
        hat.addLine(to: CGPoint(x: cx + 4 * sc, y: cy - 23 * sc))
        hat.addLine(to: CGPoint(x: cx - 4 * sc, y: cy - 20 * sc))
        hat.closeSubpath()
        context.fill(hat, with: .color(Color(red: 0.89, green: 0.13, blue: 0.18)))

        // Hat pom-pom & fluffy white brim
        context.fill(Path(ellipseIn: CGRect(x: cx + 1 * sc, y: cy - 26 * sc, width: 8.5 * sc, height: 8.5 * sc)), with: .color(.white))
        context.fill(Path(roundedRect: CGRect(x: cx - 15.5 * sc, y: cy - 10.5 * sc, width: 31 * sc, height: 6.5 * sc), cornerRadius: 3.2 * sc), with: .color(.white))

        // Rosy cheeks + eyes + cute red nose + mustache
        context.fill(Path(ellipseIn: CGRect(x: cx - 12 * sc, y: cy - 1 * sc, width: 6.5 * sc, height: 5.5 * sc)), with: .color(Color(red: 0.96, green: 0.36, blue: 0.38).opacity(0.85)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 5.5 * sc, y: cy - 1 * sc, width: 6.5 * sc, height: 5.5 * sc)), with: .color(Color(red: 0.96, green: 0.36, blue: 0.38).opacity(0.85)))
        context.fill(Path(ellipseIn: CGRect(x: cx - 6.5 * sc, y: cy - 4.5 * sc, width: 2.8 * sc, height: 2.8 * sc)), with: .color(Color(red: 0.18, green: 0.12, blue: 0.10)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 3.7 * sc, y: cy - 4.5 * sc, width: 2.8 * sc, height: 2.8 * sc)), with: .color(Color(red: 0.18, green: 0.12, blue: 0.10)))
        context.fill(Path(ellipseIn: CGRect(x: cx - 2.8 * sc, y: cy - 2.0 * sc, width: 5.6 * sc, height: 4.6 * sc)), with: .color(Color(red: 0.92, green: 0.24, blue: 0.24)))
        context.fill(Path(ellipseIn: CGRect(x: cx - 8.5 * sc, y: cy + 1.2 * sc, width: 8.8 * sc, height: 5.2 * sc)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: cx - 0.3 * sc, y: cy + 1.2 * sc, width: 8.8 * sc, height: 5.2 * sc)), with: .color(.white))
    }

    private func drawCuteChristmasTree(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        // Trunk
        context.fill(Path(CGRect(x: cx - 3.6 * sc, y: cy + 13 * sc, width: 7.2 * sc, height: 7 * sc)), with: .color(Color(red: 0.48, green: 0.28, blue: 0.14)))

        // Three rich evergreen tiers
        let tiers: [(topY: Double, botY: Double, halfW: Double, col: Color)] = [
            (-5, 14, 17.5, Color(red: 0.06, green: 0.48, blue: 0.22)),
            (-15, 4, 13.5, Color(red: 0.09, green: 0.58, blue: 0.26)),
            (-23, -5, 9.8, Color(red: 0.13, green: 0.66, blue: 0.30))
        ]
        for t in tiers {
            var p = Path()
            p.move(to: CGPoint(x: cx, y: cy + t.topY * sc))
            p.addLine(to: CGPoint(x: cx - t.halfW * sc, y: cy + t.botY * sc))
            p.addLine(to: CGPoint(x: cx + t.halfW * sc, y: cy + t.botY * sc))
            p.closeSubpath()
            context.fill(p, with: .color(t.col))
        }

        // Golden star on top
        drawFiveStar(in: &context, cx: cx, cy: cy - 24 * sc, rOuter: 6.2 * sc, rInner: 2.6 * sc, color: Color(red: 1.0, green: 0.84, blue: 0.16))

        // Tiny bright ornaments
        let baubles: [(Double, Double, Color)] = [
            (-5.5, 9.5, Color(red: 0.95, green: 0.20, blue: 0.24)),
            (5.0, 9.5, Color(red: 1.0, green: 0.84, blue: 0.20)),
            (-3.5, 0.0, Color(red: 0.28, green: 0.80, blue: 1.0)),
            (3.8, -1.5, Color(red: 0.95, green: 0.20, blue: 0.24)),
            (0.0, -9.5, Color(red: 1.0, green: 0.86, blue: 0.24))
        ]
        for (bx, by, col) in baubles {
            context.fill(Path(ellipseIn: CGRect(x: cx + bx * sc - 2.1 * sc, y: cy + by * sc - 2.1 * sc, width: 4.2 * sc, height: 4.2 * sc)), with: .color(col))
        }
    }

    private func drawCuteSnowman(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        let headRect = CGRect(x: cx - 11.5 * sc, y: cy - 10.5 * sc, width: 23 * sc, height: 21 * sc)
        context.fill(Path(ellipseIn: headRect), with: .color(Color(red: 0.99, green: 0.99, blue: 1.0)))
        context.stroke(Path(ellipseIn: headRect), with: .color(Color.black.opacity(0.12)), lineWidth: 1.0)

        // Earmuff headband + red muffs
        var band = Path()
        band.addArc(center: CGPoint(x: cx, y: cy), radius: 12.2 * sc, startAngle: .degrees(192), endAngle: .degrees(348), clockwise: false)
        context.stroke(band, with: .color(Color(red: 0.56, green: 0.20, blue: 0.14)), lineWidth: 2.2 * sc)
        context.fill(Path(ellipseIn: CGRect(x: cx - 15 * sc, y: cy - 3.5 * sc, width: 6.5 * sc, height: 8.5 * sc)), with: .color(Color(red: 0.90, green: 0.15, blue: 0.20)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 8.5 * sc, y: cy - 3.5 * sc, width: 6.5 * sc, height: 8.5 * sc)), with: .color(Color(red: 0.90, green: 0.15, blue: 0.20)))

        // Eyes & orange carrot nose
        context.fill(Path(ellipseIn: CGRect(x: cx - 5.2 * sc, y: cy - 3.0 * sc, width: 2.6 * sc, height: 2.6 * sc)), with: .color(Color(red: 0.14, green: 0.14, blue: 0.18)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 2.6 * sc, y: cy - 3.0 * sc, width: 2.6 * sc, height: 2.6 * sc)), with: .color(Color(red: 0.14, green: 0.14, blue: 0.18)))
        var nose = Path()
        nose.move(to: CGPoint(x: cx, y: cy - 0.5 * sc))
        nose.addLine(to: CGPoint(x: cx + 1.0 * sc, y: cy + 3.5 * sc))
        nose.addLine(to: CGPoint(x: cx - 7.5 * sc, y: cy + 3.0 * sc))
        nose.closeSubpath()
        context.fill(nose, with: .color(Color(red: 0.96, green: 0.50, blue: 0.12)))

        // Striped red-green scarf
        let scarf = CGRect(x: cx - 11.5 * sc, y: cy + 7.5 * sc, width: 23 * sc, height: 5.8 * sc)
        context.fill(Path(roundedRect: scarf, cornerRadius: 2.4 * sc), with: .color(Color(red: 0.90, green: 0.15, blue: 0.20)))
        context.fill(Path(CGRect(x: cx - 5.5 * sc, y: cy + 7.5 * sc, width: 4.5 * sc, height: 5.8 * sc)), with: .color(Color(red: 0.12, green: 0.62, blue: 0.28)))
        context.fill(Path(CGRect(x: cx + 3.5 * sc, y: cy + 7.5 * sc, width: 4.5 * sc, height: 5.8 * sc)), with: .color(Color(red: 0.12, green: 0.62, blue: 0.28)))
    }

    // MARK: - Tet Illustrations

    private func drawCuteTetLantern(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        // String
        var str = Path()
        str.move(to: CGPoint(x: cx, y: cy - 18 * sc))
        str.addLine(to: CGPoint(x: cx, y: cy - 12 * sc))
        context.stroke(str, with: .color(Color(red: 1.0, green: 0.84, blue: 0.22)), lineWidth: 1.8 * sc)

        // Glowing red lantern body
        let body = CGRect(x: cx - 12 * sc, y: cy - 11 * sc, width: 24 * sc, height: 20 * sc)
        context.fill(Path(roundedRect: body, cornerRadius: 9 * sc), with: .color(Color(red: 0.92, green: 0.12, blue: 0.14)))
        context.stroke(Path(roundedRect: body, cornerRadius: 9 * sc), with: .color(Color(red: 1.0, green: 0.84, blue: 0.22)), lineWidth: 1.3 * sc)
        // Inner golden ribs
        context.stroke(Path(ellipseIn: CGRect(x: cx - 6 * sc, y: cy - 10 * sc, width: 12 * sc, height: 18 * sc)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.24).opacity(0.75)), lineWidth: 1.0 * sc)
        // Gold top/bottom caps
        context.fill(Path(CGRect(x: cx - 6.5 * sc, y: cy - 13 * sc, width: 13 * sc, height: 3.2 * sc)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.20)))
        context.fill(Path(CGRect(x: cx - 6.5 * sc, y: cy + 8.5 * sc, width: 13 * sc, height: 3.2 * sc)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.20)))
        // Gold tassel
        var tassel = Path()
        tassel.move(to: CGPoint(x: cx, y: cy + 11.5 * sc))
        tassel.addLine(to: CGPoint(x: cx, y: cy + 19 * sc))
        tassel.move(to: CGPoint(x: cx - 2.5 * sc, y: cy + 11.5 * sc))
        tassel.addLine(to: CGPoint(x: cx - 3.5 * sc, y: cy + 18 * sc))
        tassel.move(to: CGPoint(x: cx + 2.5 * sc, y: cy + 11.5 * sc))
        tassel.addLine(to: CGPoint(x: cx + 3.5 * sc, y: cy + 18 * sc))
        context.stroke(tassel, with: .color(Color(red: 1.0, green: 0.82, blue: 0.18)), lineWidth: 1.4 * sc)
    }

    private func drawCuteTetBlossomBranch(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        var twig = Path()
        twig.move(to: CGPoint(x: cx - 4 * sc, y: cy + 18 * sc))
        twig.addQuadCurve(to: CGPoint(x: cx + 4 * sc, y: cy - 14 * sc), control: CGPoint(x: cx - 6 * sc, y: cy + 2 * sc))
        twig.move(to: CGPoint(x: cx - 1 * sc, y: cy + 4 * sc))
        twig.addLine(to: CGPoint(x: cx + 9 * sc, y: cy - 2 * sc))
        context.stroke(twig, with: .color(Color(red: 0.44, green: 0.22, blue: 0.12)), style: StrokeStyle(lineWidth: 2.6 * sc, lineCap: .round))

        drawMiniFivePetalBlossom(in: &context, cx: cx + 2 * sc, cy: cy - 12 * sc, r: 9.2 * sc, petal: Color(red: 1.0, green: 0.84, blue: 0.16), center: Color(red: 0.92, green: 0.36, blue: 0.08))
        drawMiniFivePetalBlossom(in: &context, cx: cx - 5 * sc, cy: cy + 2 * sc, r: 8.0 * sc, petal: Color(red: 1.0, green: 0.54, blue: 0.72), center: Color(red: 1.0, green: 0.86, blue: 0.22))
        drawMiniFivePetalBlossom(in: &context, cx: cx + 7 * sc, cy: cy + 6 * sc, r: 7.4 * sc, petal: Color(red: 1.0, green: 0.84, blue: 0.16), center: Color(red: 0.92, green: 0.36, blue: 0.08))
    }

    private func drawCuteBanhChung(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        let box = CGRect(x: cx - 11.5 * sc, y: cy - 10.5 * sc, width: 23 * sc, height: 21 * sc)
        context.fill(Path(roundedRect: box, cornerRadius: 4.5 * sc), with: .color(Color(red: 0.12, green: 0.62, blue: 0.28)))
        context.stroke(Path(roundedRect: box, cornerRadius: 4.5 * sc), with: .color(Color(red: 0.07, green: 0.42, blue: 0.18)), lineWidth: 1.4 * sc)
        // Yellow bamboo ties (lạt)
        context.fill(Path(CGRect(x: cx - 11.5 * sc, y: cy - 4.2 * sc, width: 23 * sc, height: 2.0 * sc)), with: .color(Color(red: 1.0, green: 0.86, blue: 0.26)))
        context.fill(Path(CGRect(x: cx - 11.5 * sc, y: cy + 2.2 * sc, width: 23 * sc, height: 2.0 * sc)), with: .color(Color(red: 1.0, green: 0.86, blue: 0.26)))
        context.fill(Path(CGRect(x: cx - 4.5 * sc, y: cy - 10.5 * sc, width: 2.0 * sc, height: 21 * sc)), with: .color(Color(red: 1.0, green: 0.86, blue: 0.26)))
        context.fill(Path(CGRect(x: cx + 2.5 * sc, y: cy - 10.5 * sc, width: 2.0 * sc, height: 21 * sc)), with: .color(Color(red: 1.0, green: 0.86, blue: 0.26)))
    }

    // MARK: - Mid-Autumn Illustrations

    private func drawCuteMoonBunny(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        // Warm glowing full moon
        context.fill(Path(ellipseIn: CGRect(x: cx - 17 * sc, y: cy - 16 * sc, width: 34 * sc, height: 34 * sc)), with: .color(Color(red: 1.0, green: 0.86, blue: 0.30)))
        context.stroke(Path(ellipseIn: CGRect(x: cx - 17 * sc, y: cy - 16 * sc, width: 34 * sc, height: 34 * sc)), with: .color(Color(red: 0.96, green: 0.56, blue: 0.10)), lineWidth: 1.4 * sc)
        // Cute white Jade Bunny peeking inside the moon
        context.fill(Path(ellipseIn: CGRect(x: cx - 7 * sc, y: cy - 13 * sc, width: 5.5 * sc, height: 12 * sc)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: cx + 1.5 * sc, y: cy - 13 * sc, width: 5.5 * sc, height: 12 * sc)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: cx - 5.5 * sc, y: cy - 11 * sc, width: 2.6 * sc, height: 8 * sc)), with: .color(Color(red: 1.0, green: 0.72, blue: 0.78)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 3.0 * sc, y: cy - 11 * sc, width: 2.6 * sc, height: 8 * sc)), with: .color(Color(red: 1.0, green: 0.72, blue: 0.78)))
        context.fill(Path(ellipseIn: CGRect(x: cx - 10 * sc, y: cy - 4 * sc, width: 20 * sc, height: 16 * sc)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: cx - 5 * sc, y: cy + 1 * sc, width: 2.4 * sc, height: 2.4 * sc)), with: .color(Color(red: 0.22, green: 0.16, blue: 0.18)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 2.6 * sc, y: cy + 1 * sc, width: 2.4 * sc, height: 2.4 * sc)), with: .color(Color(red: 0.22, green: 0.16, blue: 0.18)))
        context.fill(Path(ellipseIn: CGRect(x: cx - 1.5 * sc, y: cy + 4 * sc, width: 3.0 * sc, height: 2.2 * sc)), with: .color(Color(red: 1.0, green: 0.50, blue: 0.60)))
    }

    private func drawCuteMidAutumnLantern(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        let body = CGRect(x: cx - 11 * sc, y: cy - 12 * sc, width: 22 * sc, height: 22 * sc)
        context.fill(Path(roundedRect: body, cornerRadius: 8 * sc), with: .color(Color(red: 0.98, green: 0.44, blue: 0.10)))
        context.stroke(Path(roundedRect: body, cornerRadius: 8 * sc), with: .color(Color(red: 1.0, green: 0.86, blue: 0.26)), lineWidth: 1.5 * sc)
        context.fill(Path(ellipseIn: CGRect(x: cx - 5 * sc, y: cy - 6 * sc, width: 10 * sc, height: 10 * sc)), with: .color(Color(red: 1.0, green: 0.90, blue: 0.44)))
        context.fill(Path(CGRect(x: cx - 6 * sc, y: cy - 14.5 * sc, width: 12 * sc, height: 3 * sc)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.22)))
        context.fill(Path(CGRect(x: cx - 6 * sc, y: cy + 9.5 * sc, width: 12 * sc, height: 3 * sc)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.22)))
        var tassel = Path()
        tassel.move(to: CGPoint(x: cx, y: cy + 12.5 * sc))
        tassel.addLine(to: CGPoint(x: cx, y: cy + 19 * sc))
        context.stroke(tassel, with: .color(Color(red: 1.0, green: 0.82, blue: 0.22)), lineWidth: 2.0 * sc)
    }

    private func drawCuteStarLantern(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        context.fill(Path(ellipseIn: CGRect(x: cx - 12.5 * sc, y: cy - 12.5 * sc, width: 25 * sc, height: 25 * sc)), with: .color(Color(red: 0.94, green: 0.18, blue: 0.16)))
        context.stroke(Path(ellipseIn: CGRect(x: cx - 12.5 * sc, y: cy - 12.5 * sc, width: 25 * sc, height: 25 * sc)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.22)), lineWidth: 1.6 * sc)
        drawFiveStar(in: &context, cx: cx, cy: cy, rOuter: 10.5 * sc, rInner: 4.5 * sc, color: Color(red: 1.0, green: 0.86, blue: 0.22))
    }

    // MARK: - Ocean Illustrations

    private func drawCuteOceanWhale(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        // Water spout on top
        var spout = Path()
        spout.move(to: CGPoint(x: cx - 2 * sc, y: cy - 10 * sc))
        spout.addQuadCurve(to: CGPoint(x: cx - 9 * sc, y: cy - 18 * sc), control: CGPoint(x: cx - 4 * sc, y: cy - 18 * sc))
        spout.move(to: CGPoint(x: cx - 2 * sc, y: cy - 10 * sc))
        spout.addQuadCurve(to: CGPoint(x: cx + 6 * sc, y: cy - 18 * sc), control: CGPoint(x: cx + 2 * sc, y: cy - 18 * sc))
        context.stroke(spout, with: .color(Color(red: 0.56, green: 0.92, blue: 1.0)), style: StrokeStyle(lineWidth: 2.0 * sc, lineCap: .round))

        // Tail fin
        var tail = Path()
        tail.move(to: CGPoint(x: cx + 11 * sc, y: cy + 3 * sc))
        tail.addLine(to: CGPoint(x: cx + 19 * sc, y: cy - 4 * sc))
        tail.addLine(to: CGPoint(x: cx + 19 * sc, y: cy + 8 * sc))
        tail.closeSubpath()
        context.fill(tail, with: .color(Color(red: 0.08, green: 0.58, blue: 0.92)))

        // Round cute whale body + white belly
        context.fill(Path(ellipseIn: CGRect(x: cx - 16 * sc, y: cy - 11 * sc, width: 30 * sc, height: 22 * sc)), with: .color(Color(red: 0.12, green: 0.66, blue: 0.96)))
        context.fill(Path(ellipseIn: CGRect(x: cx - 14 * sc, y: cy + 2 * sc, width: 20 * sc, height: 8 * sc)), with: .color(Color(red: 0.88, green: 0.97, blue: 1.0)))

        // Eye & rosy cheek
        context.fill(Path(ellipseIn: CGRect(x: cx - 10 * sc, y: cy - 3 * sc, width: 3.2 * sc, height: 3.2 * sc)), with: .color(Color(red: 0.08, green: 0.14, blue: 0.24)))
        context.fill(Path(ellipseIn: CGRect(x: cx - 6 * sc, y: cy + 0.5 * sc, width: 5.0 * sc, height: 3.6 * sc)), with: .color(Color(red: 1.0, green: 0.58, blue: 0.68).opacity(0.85)))
    }

    private func drawCuteOceanCoral(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        var coral = Path()
        coral.move(to: CGPoint(x: cx, y: cy + 16 * sc))
        coral.addLine(to: CGPoint(x: cx, y: cy - 14 * sc))
        coral.move(to: CGPoint(x: cx, y: cy + 5 * sc))
        coral.addQuadCurve(to: CGPoint(x: cx - 11 * sc, y: cy - 6 * sc), control: CGPoint(x: cx - 9 * sc, y: cy + 4 * sc))
        coral.move(to: CGPoint(x: cx, y: cy + 2 * sc))
        coral.addQuadCurve(to: CGPoint(x: cx + 11 * sc, y: cy - 9 * sc), control: CGPoint(x: cx + 9 * sc, y: cy + 1 * sc))
        context.stroke(coral, with: .color(Color(red: 1.0, green: 0.44, blue: 0.46)), style: StrokeStyle(lineWidth: 4.5 * sc, lineCap: .round))
        context.fill(Path(ellipseIn: CGRect(x: cx - 8 * sc, y: cy - 16 * sc, width: 5.5 * sc, height: 5.5 * sc)), with: .color(Color(red: 0.45, green: 0.92, blue: 1.0).opacity(0.85)))
    }

    private func drawCuteStarfish(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        drawFiveStar(in: &context, cx: cx, cy: cy, rOuter: 13.5 * sc, rInner: 6.2 * sc, color: Color(red: 1.0, green: 0.54, blue: 0.24))
        context.fill(Path(ellipseIn: CGRect(x: cx - 3.6 * sc, y: cy - 2.2 * sc, width: 2.2 * sc, height: 2.2 * sc)), with: .color(Color(red: 0.20, green: 0.12, blue: 0.10)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 1.4 * sc, y: cy - 2.2 * sc, width: 2.2 * sc, height: 2.2 * sc)), with: .color(Color(red: 0.20, green: 0.12, blue: 0.10)))
    }

    // MARK: - Space Illustrations

    private func drawCuteSaturnPlanet(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        // Back half of ring
        var ring = Path()
        ring.addEllipse(in: CGRect(x: -22 * sc, y: -6 * sc, width: 44 * sc, height: 12 * sc))
        var tr = CGAffineTransform(translationX: cx, y: cy)
        tr = tr.rotated(by: -0.34)
        context.stroke(ring.applying(tr), with: .color(Color(red: 0.42, green: 0.90, blue: 1.0)), lineWidth: 3.4 * sc)

        // Glowing planet sphere
        let pRect = CGRect(x: cx - 13 * sc, y: cy - 13 * sc, width: 26 * sc, height: 26 * sc)
        context.fill(
            Path(ellipseIn: pRect),
            with: .linearGradient(
                Gradient(colors: [Color(red: 0.64, green: 0.36, blue: 1.0), Color(red: 0.32, green: 0.16, blue: 0.82)]),
                startPoint: CGPoint(x: pRect.minX, y: pRect.minY),
                endPoint: CGPoint(x: pRect.maxX, y: pRect.maxY)
            )
        )
        // Cute eyes & rosy cheeks
        context.fill(Path(ellipseIn: CGRect(x: cx - 5.5 * sc, y: cy - 3 * sc, width: 2.6 * sc, height: 2.6 * sc)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: cx + 2.9 * sc, y: cy - 3 * sc, width: 2.6 * sc, height: 2.6 * sc)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: cx - 8.5 * sc, y: cy + 0.5 * sc, width: 4.5 * sc, height: 3.2 * sc)), with: .color(Color(red: 1.0, green: 0.56, blue: 0.78).opacity(0.8)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 4.0 * sc, y: cy + 0.5 * sc, width: 4.5 * sc, height: 3.2 * sc)), with: .color(Color(red: 1.0, green: 0.56, blue: 0.78).opacity(0.8)))
    }

    private func drawCuteRocket(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        // Exhaust flame
        var flame = Path()
        flame.move(to: CGPoint(x: cx - 4.5 * sc, y: cy + 12 * sc))
        flame.addLine(to: CGPoint(x: cx + 4.5 * sc, y: cy + 12 * sc))
        flame.addLine(to: CGPoint(x: cx, y: cy + 21 * sc))
        flame.closeSubpath()
        context.fill(flame, with: .color(Color(red: 1.0, green: 0.62, blue: 0.14)))

        // Red side fins
        var finL = Path()
        finL.move(to: CGPoint(x: cx - 7 * sc, y: cy + 2 * sc))
        finL.addLine(to: CGPoint(x: cx - 14 * sc, y: cy + 13 * sc))
        finL.addLine(to: CGPoint(x: cx - 6 * sc, y: cy + 11 * sc))
        finL.closeSubpath()
        context.fill(finL, with: .color(Color(red: 0.94, green: 0.22, blue: 0.28)))

        var finR = Path()
        finR.move(to: CGPoint(x: cx + 7 * sc, y: cy + 2 * sc))
        finR.addLine(to: CGPoint(x: cx + 14 * sc, y: cy + 13 * sc))
        finR.addLine(to: CGPoint(x: cx + 6 * sc, y: cy + 11 * sc))
        finR.closeSubpath()
        context.fill(finR, with: .color(Color(red: 0.94, green: 0.22, blue: 0.28)))

        // White fuselage + red nose cone
        context.fill(Path(ellipseIn: CGRect(x: cx - 8.5 * sc, y: cy - 16 * sc, width: 17 * sc, height: 29 * sc)), with: .color(.white))
        var nose = Path()
        nose.move(to: CGPoint(x: cx, y: cy - 20 * sc))
        nose.addLine(to: CGPoint(x: cx - 7.2 * sc, y: cy - 8 * sc))
        nose.addLine(to: CGPoint(x: cx + 7.2 * sc, y: cy - 8 * sc))
        nose.closeSubpath()
        context.fill(nose, with: .color(Color(red: 0.94, green: 0.22, blue: 0.28)))

        // Cyan porthole window
        context.fill(Path(ellipseIn: CGRect(x: cx - 4.6 * sc, y: cy - 4.5 * sc, width: 9.2 * sc, height: 9.2 * sc)), with: .color(Color(red: 0.28, green: 0.84, blue: 1.0)))
        context.stroke(Path(ellipseIn: CGRect(x: cx - 4.6 * sc, y: cy - 4.5 * sc, width: 9.2 * sc, height: 9.2 * sc)), with: .color(Color(red: 0.24, green: 0.26, blue: 0.54)), lineWidth: 1.4 * sc)
    }

    private func drawCuteSmilingStar(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        drawFiveStar(in: &context, cx: cx, cy: cy, rOuter: 13.5 * sc, rInner: 6.2 * sc, color: Color(red: 1.0, green: 0.86, blue: 0.22))
        context.fill(Path(ellipseIn: CGRect(x: cx - 3.6 * sc, y: cy - 2.0 * sc, width: 2.2 * sc, height: 2.2 * sc)), with: .color(Color(red: 0.20, green: 0.14, blue: 0.10)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 1.4 * sc, y: cy - 2.0 * sc, width: 2.2 * sc, height: 2.2 * sc)), with: .color(Color(red: 0.20, green: 0.14, blue: 0.10)))
    }

    // MARK: - Superhero Illustrations

    private func drawHeroShield(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        let rings: [(Double, Color)] = [
            (15.5, Color(red: 0.90, green: 0.14, blue: 0.20)),
            (11.8, Color.white),
            (8.6,  Color(red: 0.08, green: 0.36, blue: 0.92))
        ]
        for (r, col) in rings {
            context.fill(Path(ellipseIn: CGRect(x: cx - r * sc, y: cy - r * sc, width: r * 2 * sc, height: r * 2 * sc)), with: .color(col))
        }
        context.stroke(Path(ellipseIn: CGRect(x: cx - 15.5 * sc, y: cy - 15.5 * sc, width: 31 * sc, height: 31 * sc)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.20)), lineWidth: 1.6 * sc)
        drawFiveStar(in: &context, cx: cx, cy: cy, rOuter: 6.8 * sc, rInner: 2.9 * sc, color: Color(red: 1.0, green: 0.88, blue: 0.24))
    }

    private func drawHeroLightningCrest(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        drawMiniBolt(in: &context, cx: cx + 1.0, cy: cy + 1.0, s: 32.0 * sc, fill: Color(red: 0.08, green: 0.36, blue: 0.92))
        drawMiniBolt(in: &context, cx: cx, cy: cy, s: 28.0 * sc, fill: Color(red: 1.0, green: 0.85, blue: 0.18))
    }

    private func drawHeroStarMedal(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        let r = 12.0 * sc
        context.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(Color(red: 0.08, green: 0.38, blue: 0.92)))
        context.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(Color(red: 1.0, green: 0.84, blue: 0.20)), lineWidth: 1.8 * sc)
        drawFiveStar(in: &context, cx: cx, cy: cy, rOuter: 7.8 * sc, rInner: 3.4 * sc, color: Color(red: 1.0, green: 0.86, blue: 0.20))
    }

    // MARK: - Dinosaur Illustrations

    private func drawCuteBabyDino(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        // Cute orange dino head spikes along top-right back
        for (sx, sy) in [(-4.0, -14.0), (4.0, -13.0), (11.0, -8.0)] {
            var sp = Path()
            sp.move(to: CGPoint(x: cx + (sx - 3.5) * sc, y: cy + (sy + 4) * sc))
            sp.addLine(to: CGPoint(x: cx + sx * sc, y: cy + (sy - 4.5) * sc))
            sp.addLine(to: CGPoint(x: cx + (sx + 4.5) * sc, y: cy + (sy + 4) * sc))
            sp.closeSubpath()
            context.fill(sp, with: .color(Color(red: 0.96, green: 0.62, blue: 0.12)))
        }
        // Round cute baby dino head + snout
        context.fill(Path(ellipseIn: CGRect(x: cx - 15 * sc, y: cy - 11 * sc, width: 28 * sc, height: 22 * sc)), with: .color(Color(red: 0.18, green: 0.72, blue: 0.34)))
        // Cream belly/jaw highlight
        context.fill(Path(ellipseIn: CGRect(x: cx - 13 * sc, y: cy + 2 * sc, width: 20 * sc, height: 8 * sc)), with: .color(Color(red: 0.88, green: 0.98, blue: 0.68)))
        // Big cute eye + sparkle + rosy cheek
        context.fill(Path(ellipseIn: CGRect(x: cx - 8 * sc, y: cy - 5 * sc, width: 5.5 * sc, height: 5.5 * sc)), with: .color(Color(red: 0.10, green: 0.16, blue: 0.12)))
        context.fill(Path(ellipseIn: CGRect(x: cx - 6.8 * sc, y: cy - 4.2 * sc, width: 2.0 * sc, height: 2.0 * sc)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: cx - 2 * sc, y: cy + 0.5 * sc, width: 5.2 * sc, height: 3.6 * sc)), with: .color(Color(red: 1.0, green: 0.56, blue: 0.52).opacity(0.85)))
    }

    private func drawCuteJungleCluster(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        let leaves: [(Double, Double, Double, Color)] = [
            (-5, 2, -0.55, Color(red: 0.10, green: 0.56, blue: 0.24)),
            (5, 3, 0.55, Color(red: 0.14, green: 0.64, blue: 0.28)),
            (0, -5, 0.0, Color(red: 0.32, green: 0.78, blue: 0.24))
        ]
        for (ox, oy, ang, col) in leaves {
            var ctx = context
            ctx.translateBy(x: cx + ox * sc, y: cy + oy * sc)
            ctx.rotate(by: Angle(radians: ang))
            ctx.fill(Path(ellipseIn: CGRect(x: -6 * sc, y: -13 * sc, width: 12 * sc, height: 26 * sc)), with: .color(col))
        }
    }

    private func drawCuteDinoEgg(in context: inout GraphicsContext, cx: Double, cy: Double, sc: Double) {
        let egg = CGRect(x: cx - 10 * sc, y: cy - 12 * sc, width: 20 * sc, height: 24 * sc)
        context.fill(Path(ellipseIn: egg), with: .color(Color(red: 1.0, green: 0.94, blue: 0.78)))
        context.stroke(Path(ellipseIn: egg), with: .color(Color(red: 0.14, green: 0.62, blue: 0.28)), lineWidth: 1.5 * sc)
        // Cute green dino spots
        context.fill(Path(ellipseIn: CGRect(x: cx - 5.5 * sc, y: cy - 5 * sc, width: 5.2 * sc, height: 5.2 * sc)), with: .color(Color(red: 0.22, green: 0.74, blue: 0.34)))
        context.fill(Path(ellipseIn: CGRect(x: cx + 1.5 * sc, y: cy + 2 * sc, width: 4.5 * sc, height: 4.5 * sc)), with: .color(Color(red: 0.96, green: 0.66, blue: 0.14)))
    }

    // MARK: - Shared Vector Primitives

    private func drawMiniFivePetalBlossom(in context: inout GraphicsContext, cx: Double, cy: Double, r: Double, petal: Color, center: Color) {
        let pr = r * 0.44
        for i in 0..<5 {
            let a = (Double(i) / 5.0) * .pi * 2.0 - .pi / 2.0
            let px = cx + cos(a) * r * 0.56
            let py = cy + sin(a) * r * 0.56
            context.fill(Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)), with: .color(petal))
        }
        let cr = r * 0.30
        context.fill(Path(ellipseIn: CGRect(x: cx - cr, y: cy - cr, width: cr * 2, height: cr * 2)), with: .color(center))
    }

    private func drawFiveStar(in context: inout GraphicsContext, cx: Double, cy: Double, rOuter: Double, rInner: Double, color: Color) {
        var p = Path()
        for i in 0..<10 {
            let a = Double(i) * (.pi / 5.0) - .pi / 2.0
            let r = (i % 2 == 0) ? rOuter : rInner
            let pt = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        context.fill(p, with: .color(color))
    }

    private func drawFourStar(in context: inout GraphicsContext, cx: Double, cy: Double, r: Double, color: Color) {
        var p = Path()
        let inner = r * 0.30
        for i in 0..<8 {
            let a = Double(i) * (.pi / 4.0)
            let rad = (i % 2 == 0) ? r : inner
            let pt = CGPoint(x: cx + cos(a) * rad, y: cy + sin(a) * rad)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        context.fill(p, with: .color(color))
    }

    private func drawMiniBolt(in context: inout GraphicsContext, cx: Double, cy: Double, s: Double, fill: Color) {
        var p = Path()
        p.move(to: CGPoint(x: cx + s * 0.14, y: cy - s * 0.54))
        p.addLine(to: CGPoint(x: cx - s * 0.34, y: cy + s * 0.06))
        p.addLine(to: CGPoint(x: cx - s * 0.02, y: cy + s * 0.06))
        p.addLine(to: CGPoint(x: cx - s * 0.18, y: cy + s * 0.54))
        p.addLine(to: CGPoint(x: cx + s * 0.34, y: cy - s * 0.08))
        p.addLine(to: CGPoint(x: cx + s * 0.04, y: cy - s * 0.08))
        p.closeSubpath()
        context.fill(p, with: .color(fill))
    }
}

// MARK: - Enlarged Themed In-App Brand Logo (Crisp Larger Avatar & "Bắp Bơ TV" Wordmark)

struct KidsTubeBrandMark: View, Equatable {
    let compact: Bool
    var narrow: Bool = false
    var theme: FestiveTheme = .classic
    var colorScheme: ColorScheme = .light

    var body: some View {
        let avatarSize: CGFloat = compact ? 38 : (narrow ? 40 : 44)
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
                                        : theme.cardBorderColors(for: colorScheme),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: theme == .classic ? 2.0 : 2.4
                            )
                    )
                    .shadow(color: theme.accentColor.opacity(0.26), radius: 4, y: 2)

                themeLogoOrnament
            }

            if !compact {
                Image("BapBoWordmark")
                    .resizable()
                    .scaledToFit()
                    .frame(height: narrow ? 33 : 36)
                    .shadow(color: Color.black.opacity(0.16), radius: 2, y: 1)
            }
        }
    }

    @ViewBuilder
    private var themeLogoOrnament: some View {
        let off: CGFloat = compact ? 14 : 16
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
            .offset(x: -(off - 2), y: -off)

        case .tet:
            miniLogoBadge(fill: Color(red: 0.90, green: 0.14, blue: 0.14), rim: Color(red: 1.0, green: 0.86, blue: 0.22), offset: off) {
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
            miniLogoBadge(fill: Color(red: 0.18, green: 0.15, blue: 0.46), rim: Color(red: 1.0, green: 0.85, blue: 0.28), offset: off) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.30))
            }

        case .ocean:
            miniLogoBadge(fill: Color(red: 0.04, green: 0.66, blue: 0.84), rim: Color.white, offset: off) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 8.0, weight: .bold))
                    .foregroundStyle(.white)
            }

        case .space:
            miniLogoBadge(fill: Color(red: 0.20, green: 0.12, blue: 0.56), rim: Color(red: 0.44, green: 0.88, blue: 1.0), offset: off) {
                Image(systemName: "sparkle")
                    .font(.system(size: 9.0, weight: .black))
                    .foregroundStyle(Color(red: 0.54, green: 0.92, blue: 1.0))
            }

        case .superhero:
            miniLogoBadge(fill: Color(red: 0.07, green: 0.36, blue: 0.92), rim: Color(red: 1.0, green: 0.84, blue: 0.20), offset: off) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 8.5, weight: .black))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.20))
            }

        case .dinosaur:
            miniLogoBadge(fill: Color(red: 0.09, green: 0.56, blue: 0.26), rim: Color(red: 0.96, green: 0.82, blue: 0.24), offset: off) {
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 8.0, weight: .bold))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.28))
            }
        }
    }

    private func miniLogoBadge<Content: View>(fill: Color, rim: Color, offset: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Circle()
                .fill(fill)
                .frame(width: 16, height: 16)
                .overlay(Circle().stroke(rim, lineWidth: 1.2))
            content()
        }
        .shadow(color: Color.black.opacity(0.28), radius: 2.5, y: 1)
        .offset(x: offset, y: -offset)
    }
}

// MARK: - Ambient Backdrop Artwork (Rendered BEHIND All Video Cards)

struct FestiveBackdropAtmosphere: View, Equatable {
    let theme: FestiveTheme
    let colorScheme: ColorScheme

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

// MARK: - Rich Thematic Header Garland Trim (Sits Cleanly Below Header, Never Overlaps Logo!)

struct FestiveHeaderGarland: View, Equatable {
    let theme: FestiveTheme
    let colorScheme: ColorScheme

    var body: some View {
        if theme != .classic {
            Canvas { context, size in
                let w = max(1.0, Double(size.width))
                let h = max(1.0, Double(size.height))
                let isDark = (colorScheme == .dark)

                switch theme {
                case .classic:
                    break

                case .christmas:
                    // Scalloped emerald pine garland with tiny pine sprigs & glowing colorful fairy lights
                    let segments = max(5, Int(w / 68.0))
                    let segW = w / Double(segments)
                    var cord = Path()
                    cord.move(to: CGPoint(x: 0, y: 2.0))
                    for i in 0..<segments {
                        let x0 = Double(i) * segW
                        let x1 = x0 + segW
                        cord.addQuadCurve(to: CGPoint(x: x1, y: 2.0), control: CGPoint(x: (x0 + x1) * 0.5, y: h - 3.0))
                    }
                    let pineCol = isDark
                        ? Color(red: 0.18, green: 0.74, blue: 0.40)
                        : Color(red: 0.10, green: 0.56, blue: 0.28)
                    context.stroke(cord, with: .color(pineCol.opacity(0.82)), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))

                    let bulbColors: [Color] = [
                        Color(red: 1.0, green: 0.26, blue: 0.28),
                        Color(red: 1.0, green: 0.84, blue: 0.20),
                        Color(red: 0.22, green: 0.86, blue: 0.46),
                        Color(red: 0.30, green: 0.84, blue: 1.0)
                    ]
                    for i in 0..<segments {
                        let x0 = Double(i) * segW
                        let cx = x0 + segW * 0.5
                        let cy = h * 0.56
                        // Tiny pine needle accents on left/right of bulb
                        for side in [-1.0, 1.0] {
                            let nx = cx + side * 8.0
                            let ny = cy - 2.2
                            context.fill(
                                Path(ellipseIn: CGRect(x: nx - 3.2, y: ny - 1.5, width: 6.4, height: 3.0)),
                                with: .color(pineCol.opacity(0.75))
                            )
                        }
                        let col = bulbColors[i % bulbColors.count]
                        context.fill(Path(ellipseIn: CGRect(x: cx - 5.6, y: cy - 5.6, width: 11.2, height: 11.2)), with: .color(col.opacity(isDark ? 0.34 : 0.24)))
                        context.fill(Path(ellipseIn: CGRect(x: cx - 2.8, y: cy - 2.8, width: 5.6, height: 5.6)), with: .color(col))
                        context.fill(Path(ellipseIn: CGRect(x: cx - 1.0, y: cy - 1.5, width: 1.8, height: 1.8)), with: .color(Color.white.opacity(0.85)))
                    }

                case .ocean:
                    // Layered sparkling ocean waves with white seafoam crests & floating bubbles!
                    var backWave = Path()
                    backWave.move(to: CGPoint(x: 0, y: h))
                    var x = 0.0
                    while x <= w + 6.0 {
                        let y = h * 0.44 + sin(x * 0.055 + 1.4) * 3.4
                        backWave.addLine(to: CGPoint(x: x, y: y))
                        x += 6.0
                    }
                    backWave.addLine(to: CGPoint(x: w, y: h))
                    backWave.closeSubpath()
                    context.fill(
                        backWave,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 0.14, green: 0.84, blue: 0.96).opacity(isDark ? 0.28 : 0.22),
                                Color(red: 0.04, green: 0.52, blue: 0.92).opacity(isDark ? 0.36 : 0.26)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: h)
                        )
                    )

                    var frontCrest = Path()
                    var foamCrest = Path()
                    x = 0.0
                    while x <= w + 6.0 {
                        let y = h * 0.54 + sin(x * 0.078) * 3.6
                        if x == 0.0 {
                            frontCrest.move(to: CGPoint(x: x, y: y))
                            foamCrest.move(to: CGPoint(x: x, y: y - 1.5))
                        } else {
                            frontCrest.addLine(to: CGPoint(x: x, y: y))
                            foamCrest.addLine(to: CGPoint(x: x, y: y - 1.5))
                        }
                        x += 5.0
                    }
                    context.stroke(
                        frontCrest,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 0.14, green: 0.86, blue: 0.96),
                                Color(red: 0.04, green: 0.58, blue: 0.96),
                                Color(red: 0.10, green: 0.84, blue: 0.82)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round)
                    )
                    context.stroke(
                        foamCrest,
                        with: .color(Color.white.opacity(isDark ? 0.42 : 0.72)),
                        style: StrokeStyle(lineWidth: 1.0, lineCap: .round, dash: [7, 9])
                    )

                    // Tiny sparkling sea bubbles hovering above wave troughs
                    let bCount = max(5, Int(w / 68.0))
                    let bStep = w / Double(bCount)
                    for i in 0..<bCount {
                        let bx = (Double(i) + 0.5) * bStep
                        let by = (i % 2 == 0) ? 4.2 : 5.6
                        let br: Double = (i % 2 == 0) ? 2.6 : 1.9
                        let rect = CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(Color(red: 0.44, green: 0.92, blue: 1.0).opacity(0.45)))
                        context.stroke(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.85)), lineWidth: 0.9)
                    }

                case .tet:
                    // Scalloped crimson-gold festive festoon with alternating hoa mai, hoa dao & mini lanterns
                    let segments = max(5, Int(w / 70.0))
                    let segW = w / Double(segments)
                    var festoon = Path()
                    festoon.move(to: CGPoint(x: 0, y: 2.0))
                    for i in 0..<segments {
                        let x0 = Double(i) * segW
                        let x1 = x0 + segW
                        festoon.addQuadCurve(to: CGPoint(x: x1, y: 2.0), control: CGPoint(x: (x0 + x1) * 0.5, y: h - 3.5))
                    }
                    context.stroke(
                        festoon,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 1.0, green: 0.80, blue: 0.20),
                                Color(red: 0.94, green: 0.18, blue: 0.18),
                                Color(red: 1.0, green: 0.80, blue: 0.20)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        style: StrokeStyle(lineWidth: 1.9, lineCap: .round)
                    )

                    for i in 0..<segments {
                        let cx = (Double(i) + 0.5) * segW
                        let cy = h * 0.58
                        if i % 3 == 1 {
                            // Mini red-gold Tet lantern
                            let lRect = CGRect(x: cx - 3.8, y: cy - 3.4, width: 7.6, height: 6.8)
                            context.fill(Path(roundedRect: lRect, cornerRadius: 3.0), with: .color(Color(red: 0.94, green: 0.14, blue: 0.16)))
                            context.stroke(Path(roundedRect: lRect, cornerRadius: 3.0), with: .color(Color(red: 1.0, green: 0.84, blue: 0.22)), lineWidth: 0.9)
                        } else {
                            // 5-petal golden Hoa Mai or pink Hoa Dao
                            let isMai = (i % 2 == 0)
                            let petalCol = isMai ? Color(red: 1.0, green: 0.84, blue: 0.16) : Color(red: 1.0, green: 0.52, blue: 0.72)
                            let centerCol = isMai ? Color(red: 0.92, green: 0.34, blue: 0.08) : Color(red: 1.0, green: 0.86, blue: 0.22)
                            drawGarlandBlossom(in: &context, cx: cx, cy: cy, r: 4.5, petal: petalCol, center: centerCol)
                        }
                    }

                case .midAutumn:
                    // Scalloped golden starry ribbon with glowing Mid-Autumn lanterns & 4-point stars
                    let segments = max(5, Int(w / 72.0))
                    let segW = w / Double(segments)
                    var ribbon = Path()
                    ribbon.move(to: CGPoint(x: 0, y: 2.0))
                    for i in 0..<segments {
                        let x0 = Double(i) * segW
                        let x1 = x0 + segW
                        ribbon.addQuadCurve(to: CGPoint(x: x1, y: 2.0), control: CGPoint(x: (x0 + x1) * 0.5, y: h - 3.5))
                    }
                    context.stroke(
                        ribbon,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 1.0, green: 0.76, blue: 0.22).opacity(0.85),
                                Color(red: 0.98, green: 0.46, blue: 0.12).opacity(0.85),
                                Color(red: 1.0, green: 0.76, blue: 0.22).opacity(0.85)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        style: StrokeStyle(lineWidth: 1.7, lineCap: .round)
                    )

                    for i in 0..<segments {
                        let cx = (Double(i) + 0.5) * segW
                        let cy = h * 0.56
                        if i % 2 == 0 {
                            let col = (i % 4 == 0) ? Color(red: 0.98, green: 0.38, blue: 0.10) : Color(red: 1.0, green: 0.72, blue: 0.14)
                            context.fill(Path(ellipseIn: CGRect(x: cx - 5.6, y: cy - 5.6, width: 11.2, height: 11.2)), with: .color(col.opacity(0.24)))
                            let body = CGRect(x: cx - 3.6, y: cy - 3.8, width: 7.2, height: 7.6)
                            context.fill(Path(roundedRect: body, cornerRadius: 3.2), with: .color(col))
                            context.stroke(Path(roundedRect: body, cornerRadius: 3.2), with: .color(Color(red: 1.0, green: 0.88, blue: 0.34)), lineWidth: 0.8)
                        } else {
                            drawGarlandStar(in: &context, cx: cx, cy: cy, r: 4.5, color: Color(red: 1.0, green: 0.86, blue: 0.28))
                        }
                    }

                case .space:
                    // Sweeping curved cosmic stardust arc with glowing 4-point stars & mini ringed planets
                    var orbit = Path()
                    var x = 0.0
                    while x <= w + 6.0 {
                        let y = h * 0.52 + sin(x * 0.052) * 3.6
                        if x == 0.0 { orbit.move(to: CGPoint(x: x, y: y)) }
                        else { orbit.addLine(to: CGPoint(x: x, y: y)) }
                        x += 6.0
                    }
                    context.stroke(
                        orbit,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 0.58, green: 0.34, blue: 1.0).opacity(0.75),
                                Color(red: 0.24, green: 0.84, blue: 1.0).opacity(0.90),
                                Color(red: 0.72, green: 0.40, blue: 1.0).opacity(0.75)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [8, 5])
                    )

                    let count = max(5, Int(w / 68.0))
                    let step = w / Double(count)
                    for i in 0..<count {
                        let cx = (Double(i) + 0.5) * step
                        let cy = h * 0.52 + sin(cx * 0.052) * 3.6
                        if i % 3 == 1 {
                            // Mini ringed Saturn planet
                            var ring = Path()
                            ring.addEllipse(in: CGRect(x: -6.8, y: -2.0, width: 13.6, height: 4.0))
                            var tr = CGAffineTransform(translationX: cx, y: cy)
                            tr = tr.rotated(by: -0.32)
                            context.stroke(ring.applying(tr), with: .color(Color(red: 0.42, green: 0.90, blue: 1.0)), lineWidth: 1.2)
                            context.fill(Path(ellipseIn: CGRect(x: cx - 3.6, y: cy - 3.6, width: 7.2, height: 7.2)), with: .color(Color(red: 0.66, green: 0.40, blue: 1.0)))
                        } else {
                            let sCol = (i % 2 == 0) ? Color(red: 0.42, green: 0.90, blue: 1.0) : Color(red: 1.0, green: 0.88, blue: 0.36)
                            context.fill(Path(ellipseIn: CGRect(x: cx - 5.0, y: cy - 5.0, width: 10.0, height: 10.0)), with: .color(sCol.opacity(0.22)))
                            drawGarlandStar(in: &context, cx: cx, cy: cy, r: 4.4, color: sCol)
                        }
                    }

                case .superhero:
                    // Dynamic comic zigzag energy wave (Blue -> Gold -> Red) with golden lightning bolts
                    var zig = Path()
                    let zStep = 18.0
                    var zx = 0.0
                    var up = true
                    zig.move(to: CGPoint(x: 0, y: h * 0.55))
                    while zx < w + zStep {
                        zx += zStep
                        zig.addLine(to: CGPoint(x: zx, y: up ? h * 0.28 : h * 0.76))
                        up.toggle()
                    }
                    context.stroke(
                        zig,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 0.14, green: 0.50, blue: 1.0),
                                Color(red: 1.0, green: 0.84, blue: 0.18),
                                Color(red: 0.94, green: 0.16, blue: 0.24)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                    )

                    let bCount = max(4, Int(w / 78.0))
                    let bStep = w / Double(bCount)
                    for i in 0..<bCount {
                        let cx = (Double(i) + 0.5) * bStep
                        let cy = h * 0.52
                        if i % 2 == 0 {
                            var bolt = Path()
                            bolt.move(to: CGPoint(x: cx + 1.5, y: cy - 5.4))
                            bolt.addLine(to: CGPoint(x: cx - 3.2, y: cy + 0.4))
                            bolt.addLine(to: CGPoint(x: cx + 0.2, y: cy + 0.4))
                            bolt.addLine(to: CGPoint(x: cx - 1.6, y: cy + 5.6))
                            bolt.addLine(to: CGPoint(x: cx + 3.4, y: cy - 0.8))
                            bolt.addLine(to: CGPoint(x: cx + 0.1, y: cy - 0.8))
                            bolt.closeSubpath()
                            context.fill(bolt, with: .color(Color(red: 1.0, green: 0.86, blue: 0.18)))
                        } else {
                            drawGarlandStar(in: &context, cx: cx, cy: cy, r: 4.2, color: Color(red: 1.0, green: 0.86, blue: 0.20))
                        }
                    }

                case .dinosaur:
                    // Winding emerald tropical jungle vine with alternating green fern leaves & amber berries
                    var vine = Path()
                    var x = 0.0
                    while x <= w + 6.0 {
                        let y = h * 0.52 + sin(x * 0.068) * 3.4
                        if x == 0.0 { vine.move(to: CGPoint(x: x, y: y)) }
                        else { vine.addLine(to: CGPoint(x: x, y: y)) }
                        x += 6.0
                    }
                    context.stroke(
                        vine,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 0.12, green: 0.64, blue: 0.30),
                                Color(red: 0.44, green: 0.78, blue: 0.16),
                                Color(red: 0.12, green: 0.64, blue: 0.30)
                            ]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: w, y: 0)
                        ),
                        style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round)
                    )

                    let lCount = max(5, Int(w / 62.0))
                    let lStep = w / Double(lCount)
                    for i in 0..<lCount {
                        let cx = (Double(i) + 0.5) * lStep
                        let cy = h * 0.52 + sin(cx * 0.068) * 3.4
                        if i % 3 == 1 {
                            context.fill(
                                Path(ellipseIn: CGRect(x: cx - 2.6, y: cy - 2.6, width: 5.2, height: 5.2)),
                                with: .color(Color(red: 0.98, green: 0.70, blue: 0.14))
                            )
                        } else {
                            // Paired angled jungle leaves
                            for side in [-1.0, 1.0] {
                                var ctx = context
                                ctx.translateBy(x: cx + side * 3.0, y: cy + side * 1.4)
                                ctx.rotate(by: Angle(radians: side * 0.55))
                                ctx.fill(
                                    Path(ellipseIn: CGRect(x: -4.2, y: -2.0, width: 8.4, height: 4.0)),
                                    with: .color(side > 0 ? Color(red: 0.18, green: 0.76, blue: 0.32) : Color(red: 0.36, green: 0.80, blue: 0.22))
                                )
                            }
                        }
                    }
                }
            }
            .frame(height: 16)
            .allowsHitTesting(false)
        }
    }

    private func drawGarlandBlossom(in context: inout GraphicsContext, cx: Double, cy: Double, r: Double, petal: Color, center: Color) {
        let pr = r * 0.44
        for i in 0..<5 {
            let a = (Double(i) / 5.0) * .pi * 2.0 - .pi / 2.0
            let px = cx + cos(a) * r * 0.55
            let py = cy + sin(a) * r * 0.55
            context.fill(Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)), with: .color(petal))
        }
        let cr = r * 0.32
        context.fill(Path(ellipseIn: CGRect(x: cx - cr, y: cy - cr, width: cr * 2, height: cr * 2)), with: .color(center))
    }

    private func drawGarlandStar(in context: inout GraphicsContext, cx: Double, cy: Double, r: Double, color: Color) {
        var p = Path()
        let inner = r * 0.32
        for i in 0..<8 {
            let a = Double(i) * (.pi / 4.0)
            let rad = (i % 2 == 0) ? r : inner
            let pt = CGPoint(x: cx + cos(a) * rad, y: cy + sin(a) * rad)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        context.fill(p, with: .color(color))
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
                                        KidsTubeBrandMark(compact: true, theme: theme, colorScheme: .dark).equatable()
                                            .scaleEffect(1.18)
                                            .padding(.top, 4)

                                        VStack(spacing: 2) {
                                            Text(theme.title(lang: store.language))
                                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(theme.effectLabel(lang: store.language))
                                                .font(.system(.caption, design: .rounded).weight(.semibold))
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
                            .buttonStyle(TactileVideoButtonStyle(cornerRadius: 20))
                            .accessibilityLabel("\(theme.title(lang: store.language)), \(theme.effectLabel(lang: store.language))")
                            .accessibilityAddTraits(selected ? .isSelected : [])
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

                        Toggle(isOn: Binding(
                            get: { store.frameCharactersEnabled },
                            set: { newVal in
                                HapticFeedback.selectionChanged()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                    store.frameCharactersEnabled = newVal
                                }
                                store.saveToDisk()
                            }
                        )) {
                            HStack(spacing: 10) {
                                Image(systemName: "face.smiling.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(store.festiveTheme.accentColor)
                                Text(store.language == .vi ? "Nhân vật góc khung video" : "Frame Corner Characters")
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
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(active ? store.festiveTheme.accentColor : Color(uiColor: .secondarySystemFill))
                                    .foregroundStyle(active ? Color.white : Color.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .accessibilityLabel(mode.title(lang: store.language))
                                .accessibilityAddTraits(active ? .isSelected : [])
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


// MARK: - Theme-Synchronized Animated Loading Indicator (All 8 Themes, Zero Timers, Reduce-Motion Safe)

struct ThemedLoadingIndicator: View {
    let theme: FestiveTheme
    var size: CGFloat = 44
    var showBackdrop: Bool = false
    var label: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSpinning = false
    @State private var isPulsing = false

    private var ringColors: [Color] {
        switch theme {
        case .classic:
            return [Color(red: 1.0, green: 0.30, blue: 0.28), Color(red: 1.0, green: 0.72, blue: 0.18), Color(red: 1.0, green: 0.30, blue: 0.28).opacity(0.15)]
        case .christmas:
            return [Color(red: 1.0, green: 0.24, blue: 0.30), Color(red: 0.22, green: 0.86, blue: 0.46), Color.white.opacity(0.85), Color(red: 1.0, green: 0.24, blue: 0.30).opacity(0.15)]
        case .tet:
            return [Color(red: 1.0, green: 0.86, blue: 0.20), Color(red: 0.96, green: 0.22, blue: 0.20), Color(red: 1.0, green: 0.56, blue: 0.74), Color(red: 1.0, green: 0.86, blue: 0.20).opacity(0.15)]
        case .midAutumn:
            return [Color(red: 1.0, green: 0.88, blue: 0.32), Color(red: 1.0, green: 0.50, blue: 0.14), Color(red: 0.44, green: 0.38, blue: 0.96), Color(red: 1.0, green: 0.88, blue: 0.32).opacity(0.15)]
        case .ocean:
            return [Color(red: 0.26, green: 0.92, blue: 1.0), Color(red: 0.06, green: 0.58, blue: 0.96), Color(red: 0.16, green: 0.88, blue: 0.80), Color(red: 0.26, green: 0.92, blue: 1.0).opacity(0.15)]
        case .space:
            return [Color(red: 0.44, green: 0.90, blue: 1.0), Color(red: 0.66, green: 0.36, blue: 1.0), Color(red: 1.0, green: 0.86, blue: 0.36), Color(red: 0.44, green: 0.90, blue: 1.0).opacity(0.15)]
        case .superhero:
            return [Color(red: 0.18, green: 0.56, blue: 1.0), Color(red: 1.0, green: 0.86, blue: 0.20), Color(red: 0.96, green: 0.20, blue: 0.26), Color(red: 0.18, green: 0.56, blue: 1.0).opacity(0.15)]
        case .dinosaur:
            return [Color(red: 0.24, green: 0.86, blue: 0.44), Color(red: 0.68, green: 0.88, blue: 0.22), Color(red: 1.0, green: 0.78, blue: 0.20), Color(red: 0.24, green: 0.86, blue: 0.44).opacity(0.15)]
        }
    }

    private var orbitDotColor: Color {
        switch theme {
        case .classic: return Color(red: 1.0, green: 0.84, blue: 0.24)
        case .christmas: return Color(red: 1.0, green: 0.86, blue: 0.24)
        case .tet: return Color(red: 1.0, green: 0.86, blue: 0.20)
        case .midAutumn: return Color(red: 1.0, green: 0.88, blue: 0.34)
        case .ocean: return Color.white
        case .space: return Color(red: 0.46, green: 0.92, blue: 1.0)
        case .superhero: return Color(red: 1.0, green: 0.88, blue: 0.20)
        case .dinosaur: return Color(red: 1.0, green: 0.80, blue: 0.22)
        }
    }

    private var centerSymbolName: String {
        switch theme {
        case .classic: return "play.fill"
        case .christmas: return "snowflake"
        case .tet: return "sparkles"
        case .midAutumn: return "moon.stars.fill"
        case .ocean: return "drop.fill"
        case .space: return "star.fill"
        case .superhero: return "bolt.fill"
        case .dinosaur: return "pawprint.fill"
        }
    }

    private var centerSymbolColor: Color {
        switch theme {
        case .classic: return .white
        case .christmas: return Color(red: 0.92, green: 0.98, blue: 1.0)
        case .tet: return Color(red: 1.0, green: 0.88, blue: 0.24)
        case .midAutumn: return Color(red: 1.0, green: 0.88, blue: 0.34)
        case .ocean: return Color(red: 0.56, green: 0.96, blue: 1.0)
        case .space: return Color(red: 0.64, green: 0.94, blue: 1.0)
        case .superhero: return Color(red: 1.0, green: 0.88, blue: 0.22)
        case .dinosaur: return Color(red: 0.68, green: 0.98, blue: 0.52)
        }
    }

    private var rotatesCenterEmblem: Bool {
        theme == .christmas || theme == .tet
    }

    var body: some View {
        let lineW = max(2.2, size * 0.105)
        let dotSize = max(3.6, size * 0.145)
        let ringView = ZStack {
            Circle()
                .stroke(ringColors.first?.opacity(0.22) ?? Color.white.opacity(0.2), lineWidth: lineW)
                .frame(width: size, height: size)

            Circle()
                .trim(from: 0.06, to: 0.82)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: ringColors),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineW, lineCap: .round)
                )
                .frame(width: size, height: size)
                .rotationEffect(.degrees(isSpinning ? 360 : 0))

            // Orbiting thematic highlight spark
            if size >= 24 {
                Circle()
                    .fill(orbitDotColor)
                    .frame(width: dotSize, height: dotSize)
                    .shadow(color: orbitDotColor.opacity(0.8), radius: 3)
                    .offset(y: -size * 0.5)
                    .rotationEffect(.degrees(isSpinning ? 360 : 0))
            }

            // Center Theme Emblem
            if size >= 22 {
                Image(systemName: centerSymbolName)
                    .font(.system(size: size * 0.36, weight: .black))
                    .foregroundStyle(centerSymbolColor)
                    .offset(x: theme == .classic ? size * 0.025 : 0)
                    .rotationEffect(.degrees(rotatesCenterEmblem && isSpinning ? 360 : 0))
                    .scaleEffect(isPulsing ? 1.08 : 0.92)
            }
        }
        .frame(width: size, height: size)

        Group {
            if showBackdrop || label != nil {
                VStack(spacing: 8) {
                    ringView
                    if let text = label, !text.isEmpty {
                        Text(text)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.95))
                    }
                }
                .padding(.horizontal, label == nil ? 14 : 18)
                .padding(.vertical, label == nil ? 14 : 12)
                .background(
                    ZStack {
                        Color.black.opacity(0.68)
                        LinearGradient(
                            colors: theme.previewGradientColors.map { $0.opacity(0.26) },
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: label == nil ? size : 20, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: theme.cardBorderColors(for: .dark),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: label == nil ? size : 20, style: .continuous))
                .shadow(color: theme.accentColor.opacity(0.32), radius: 12, y: 4)
            } else {
                ringView
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            isSpinning = false
            isPulsing = false
            withAnimation(.linear(duration: 1.05).repeatForever(autoreverses: false)) {
                isSpinning = true
            }
            withAnimation(.easeInOut(duration: 0.90).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
        .onDisappear {
            isSpinning = false
            isPulsing = false
        }
    }
}
