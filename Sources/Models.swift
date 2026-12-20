import SwiftUI

// MARK: - Brand Palette & Preferences

enum BrandPalette {
    static let red = Color(red: 0.91, green: 0.12, blue: 0.17)
    static let blue = Color(red: 0.15, green: 0.45, blue: 0.96)
    static let softYellow = Color(red: 0.98, green: 0.80, blue: 0.15)
}

enum AppThemeMode: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .system: return lang == .vi ? "Tự động" : "Auto"
        case .light: return lang == .vi ? "Sáng" : "Light"
        case .dark: return lang == .vi ? "Tối" : "Dark"
        }
    }

    var next: AppThemeMode {
        switch self {
        case .system: return .light
        case .light: return .dark
        case .dark: return .system
        }
    }
}

enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case vi
    case en
}

enum KidsTab: String, CaseIterable, Identifiable {
    case home
    case categories
    case channels
    case favorites
    case history

    var id: String { rawValue }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .home: return lang == .vi ? "Trang chủ" : "Home"
        case .categories: return lang == .vi ? "Danh mục" : "Topics"
        case .channels: return lang == .vi ? "Kênh của bé" : "Channels"
        case .favorites: return lang == .vi ? "Yêu thích" : "Favorites"
        case .history: return lang == .vi ? "Lịch sử" : "History"
        }
    }

    var iconName: String {
        switch self {
        case .home: return "house.fill"
        case .categories: return "square.grid.2x2.fill"
        case .channels: return "play.rectangle.on.rectangle.fill"
        case .favorites: return "heart.fill"
        case .history: return "clock.arrow.circlepath"
        }
    }
}

// MARK: - 7 Learning Categories

enum LearningCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case all
    case english
    case science
    case math
    case logic
    case world
    case lifeSkills
    case creativity

    var id: String { rawValue }

    static var contentCategories: [LearningCategory] {
        allCases.filter { $0 != .all }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .all: return lang == .vi ? "Dành cho bé" : "For You"
        case .english: return lang == .vi ? "Tiếng Anh" : "English"
        case .science: return lang == .vi ? "Khoa học" : "Science"
        case .math: return lang == .vi ? "Toán học" : "Math"
        case .logic: return lang == .vi ? "Tư duy" : "Logic"
        case .world: return lang == .vi ? "Khám phá" : "World"
        case .lifeSkills: return lang == .vi ? "Kỹ năng sống" : "Life Skills"
        case .creativity: return lang == .vi ? "Sáng tạo" : "Creativity"
        }
    }

    var iconName: String {
        switch self {
        case .all: return "sparkles"
        case .english: return "book.fill"
        case .science: return "atom"
        case .math: return "function"
        case .logic: return "puzzlepiece.fill"
        case .world: return "globe.asia.australia.fill"
        case .lifeSkills: return "heart.circle.fill"
        case .creativity: return "paintpalette.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .all: return BrandPalette.red
        case .english: return Color(red: 0.11, green: 0.65, blue: 0.34)
        case .science: return Color(red: 0.05, green: 0.58, blue: 0.56)
        case .math: return BrandPalette.blue
        case .logic: return Color(red: 0.49, green: 0.25, blue: 0.90)
        case .world: return Color(red: 0.02, green: 0.52, blue: 0.78)
        case .lifeSkills: return Color(red: 0.91, green: 0.42, blue: 0.12)
        case .creativity: return Color(red: 0.86, green: 0.18, blue: 0.48)
        }
    }

    var defaultColorHex: String {
        switch self {
        case .all: return "E52D27"
        case .english: return "16A34A"
        case .science: return "0D9488"
        case .math: return "2563EB"
        case .logic: return "7C3AED"
        case .world: return "0284C7"
        case .lifeSkills: return "EA580C"
        case .creativity: return "DB2777"
        }
    }

    func subtopics(lang: AppLanguage) -> [String] {
        switch self {
        case .all: return []
        case .english:
            return lang == .vi
                ? ["Mầm non", "Tiểu học", "Phát âm", "Từ vựng", "Giao tiếp", "Bài hát & Truyện"]
                : ["Preschool", "Primary", "Phonics", "Vocabulary", "Speaking", "Songs & Stories"]
        case .science:
            return lang == .vi
                ? ["Động vật", "Thực vật", "Cơ thể người", "Vũ trụ", "Đại dương", "Thí nghiệm vui"]
                : ["Animals", "Plants", "Human Body", "Space", "Ocean", "Experiments"]
        case .math:
            return lang == .vi
                ? ["Toán cơ bản", "Phép tính", "Hình học", "Toán tư duy", "Toán thực tế"]
                : ["Basic Math", "Arithmetic", "Geometry", "Math Thinking", "Real-World Math"]
        case .logic:
            return lang == .vi
                ? ["Giải đố", "Tìm quy luật", "Ghi nhớ", "Tư duy phản biện", "Giải quyết vấn đề"]
                : ["Riddles", "Patterns", "Memory", "Critical Thinking", "Problem Solving"]
        case .world:
            return lang == .vi
                ? ["Địa lý", "Lịch sử", "Văn hóa", "Các quốc gia", "Thiên nhiên"]
                : ["Geography", "History", "Culture", "Countries", "Nature"]
        case .lifeSkills:
            return lang == .vi
                ? ["Giao tiếp", "Tự lập", "Quản lý cảm xúc", "Ứng xử", "An toàn cá nhân"]
                : ["Communication", "Independence", "Emotions", "Manners", "Personal Safety"]
        case .creativity:
            return lang == .vi
                ? ["Hội họa", "Âm nhạc", "Thủ công", "Nghệ thuật", "Sáng tạo"]
                : ["Drawing", "Music", "Crafts", "Arts", "Creativity"]
        }
    }
}

// MARK: - Child, Channel, Video & Live Search Models

enum ChannelStatus: String, Codable, CaseIterable, Sendable {
    case approved
    case pending
    case locked

    func title(lang: AppLanguage) -> String {
        switch self {
        case .approved: return lang == .vi ? "Đang bật" : "Active"
        case .pending: return lang == .vi ? "Chờ duyệt" : "Pending"
        case .locked: return lang == .vi ? "Đang khóa" : "Locked"
        }
    }
}

enum ChannelModerationMode: String, Codable, CaseIterable, Sendable {
    case modeAAuto      // Mặc định: Tự động hiển thị tất cả video của kênh
    case modeBPending   // Đưa video mới vào danh sách chờ phụ huynh duyệt
    case modeCManual    // Chỉ phát video / playlist phụ huynh thêm thủ công

    func title(lang: AppLanguage) -> String {
        switch self {
        case .modeAAuto: return lang == .vi ? "Mặc định: Tự hiện tất cả video" : "Default: Show all channel videos"
        case .modeBPending: return lang == .vi ? "Chờ phụ huynh duyệt video mới" : "Approval queue for new videos"
        case .modeCManual: return lang == .vi ? "Chỉ video thêm thủ công" : "Manual videos only"
        }
    }

    func shortTag(lang: AppLanguage) -> String {
        switch self {
        case .modeAAuto: return lang == .vi ? "Tất cả video" : "All Videos"
        case .modeBPending: return lang == .vi ? "Chờ duyệt" : "Queue"
        case .modeCManual: return lang == .vi ? "Thủ công" : "Manual"
        }
    }
}

enum VideoApprovalStatus: String, Codable, CaseIterable, Sendable {
    case approved
    case pending
    case blocked

    func title(lang: AppLanguage) -> String {
        switch self {
        case .approved: return lang == .vi ? "Đã duyệt" : "Approved"
        case .pending: return lang == .vi ? "Chờ duyệt" : "Pending"
        case .blocked: return lang == .vi ? "Đã chặn" : "Blocked"
        }
    }
}

struct YouTubeChannelSearchResult: Identifiable, Equatable, Sendable {
    let id: String // UC...
    let title: String
    let handleOrUrl: String
    let subscriberText: String
    let descriptionSnippet: String
    let avatarURL: String?
    let suggestedCategory: LearningCategory
}

struct YouTubeChannelPlaylistSummary: Identifiable, Equatable, Sendable {
    let id: String // YouTube Playlist ID (PL..., OLAK...)
    let title: String
    let videoCountText: String
    let thumbnailURLString: String?

    var thumbnailURL: URL? {
        guard let raw = thumbnailURLString else { return nil }
        return URL(string: raw)
    }
}

struct ChildProfile: Identifiable, Codable, Equatable, Sendable {
    let id: String
    var nickname: String
    var avatarSymbol: String
    var avatarColorHex: String
    var ageBand: String
    var dailyLimitMinutes: Int
    var allowedStartHour: Int
    var allowedEndHour: Int
    var enforceTimeWindow: Bool
    var isPaused: Bool
    var watchedSecondsToday: Int
    var watchedDateStamp: String
    var lastTimeResetAt: Date? = nil
    var favoriteVideoIDs: [String]

    struct AvatarPreset: Identifiable, Equatable {
        let id: String
        let symbolValue: String // "chibi:<AssetName>", "emoji:<Emoji>", or SF Symbol name
        let labelVi: String
        let labelEn: String
        let defaultHex: String

        func label(lang: AppLanguage) -> String {
            lang == .vi ? labelVi : labelEn
        }
    }

    static let chibiOptions: [AvatarPreset] = [
        AvatarPreset(id: "chibi_bap", symbolValue: "chibi:ProfileChibiBap", labelVi: "Chibi Bắp", labelEn: "Chibi Bắp", defaultHex: "FF6B35"),
        AvatarPreset(id: "chibi_bo",  symbolValue: "chibi:ProfileChibiBo",  labelVi: "Chibi Bơ",  labelEn: "Chibi Bơ",  defaultHex: "2563EB"),
        AvatarPreset(id: "chibi_dad", symbolValue: "chibi:ProfileChibiDad", labelVi: "Chibi Bố",  labelEn: "Chibi Dad", defaultHex: "0D9488"),
        AvatarPreset(id: "chibi_all", symbolValue: "chibi:BapBoAvatar",     labelVi: "Cả nhà",    labelEn: "Family",    defaultHex: "E52D27")
    ]

    static let cuteIconOptions: [AvatarPreset] = [
        AvatarPreset(id: "cute_dino",    symbolValue: "emoji:🦖", labelVi: "Khủng long", labelEn: "Dino",      defaultHex: "16A34A"),
        AvatarPreset(id: "cute_panda",   symbolValue: "emoji:🐼", labelVi: "Gấu trúc",   labelEn: "Panda",     defaultHex: "334155"),
        AvatarPreset(id: "cute_bunny",   symbolValue: "emoji:🐰", labelVi: "Thỏ con",    labelEn: "Bunny",     defaultHex: "EC4899"),
        AvatarPreset(id: "cute_lion",    symbolValue: "emoji:🦁", labelVi: "Sư tử",      labelEn: "Lion",      defaultHex: "F59E0B"),
        AvatarPreset(id: "cute_fox",     symbolValue: "emoji:🦊", labelVi: "Cáo nhỏ",    labelEn: "Fox",       defaultHex: "EA580C"),
        AvatarPreset(id: "cute_cat",     symbolValue: "emoji:🐱", labelVi: "Mèo con",    labelEn: "Kitty",     defaultHex: "F97316"),
        AvatarPreset(id: "cute_dog",     symbolValue: "emoji:🐶", labelVi: "Cún con",    labelEn: "Puppy",     defaultHex: "A16207"),
        AvatarPreset(id: "cute_unicorn", symbolValue: "emoji:🦄", labelVi: "Kỳ lân",     labelEn: "Unicorn",   defaultHex: "9333EA"),
        AvatarPreset(id: "cute_penguin", symbolValue: "emoji:🐧", labelVi: "Cánh cụt",   labelEn: "Penguin",   defaultHex: "0284C7"),
        AvatarPreset(id: "cute_frog",    symbolValue: "emoji:🐸", labelVi: "Ếch xanh",   labelEn: "Frog",      defaultHex: "22C55E"),
        AvatarPreset(id: "cute_rocket",  symbolValue: "emoji:🚀", labelVi: "Phi hành",   labelEn: "Rocket",    defaultHex: "4F46E5"),
        AvatarPreset(id: "cute_crown",   symbolValue: "emoji:👑", labelVi: "Hoàng tử",   labelEn: "Royal",     defaultHex: "EAB308")
    ]

    static let avatarColorSwatches: [String] = [
        "E52D27", "FF6B35", "F59E0B", "16A34A", "0D9488", "0284C7", "7C3AED", "EC4899"
    ]

    static let avatarOptions: [(symbol: String, hex: String)] = [
        ("chibi:ProfileChibiBap", "FF6B35"),
        ("chibi:ProfileChibiBo", "2563EB"),
        ("chibi:ProfileChibiDad", "0D9488"),
        ("emoji:🦖", "16A34A"),
        ("emoji:🐼", "334155"),
        ("emoji:🐰", "EC4899"),
        ("emoji:🦁", "F59E0B"),
        ("emoji:🦄", "9333EA"),
        ("emoji:🚀", "4F46E5")
    ]
}

struct ManagedPlaylist: Identifiable, Codable, Equatable, Sendable {
    let id: String // YouTube Playlist ID (e.g., PL..., OLAK..., UU...)
    var title: String
    var urlString: String
    var videoIDs: [String]
    var lastSyncedAt: Date? = nil
}

struct ManagedChannel: Identifiable, Codable, Equatable, Sendable {
    let id: String // YouTube UC... ID
    var name: String
    var handleOrUrl: String
    var category: LearningCategory
    var avatarColorHex: String
    var avatarURL: String?
    var ageRange: String
    var status: ChannelStatus
    var moderationMode: ChannelModerationMode
    var allowedChildIDs: [String]
    var lastSyncedAt: Date?
    var approvedPlaylists: [ManagedPlaylist]? = nil
    var restrictToPlaylists: Bool? = nil

    var playlists: [ManagedPlaylist] {
        approvedPlaylists ?? []
    }

    /// True whenever parent added Playlist(s) and playlist-only filtering is active for this channel.
    var isRestrictedToPlaylists: Bool {
        guard !playlists.isEmpty else { return false }
        return restrictToPlaylists ?? true
    }

    var allowedPlaylistVideoIDSet: Set<String> {
        Set(playlists.flatMap { $0.videoIDs })
    }

    var rssURL: URL? {
        let clean = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        return URL(string: "https://www.youtube.com/feeds/videos.xml?channel_id=\(clean)")
    }

    var videosPageURL: URL? {
        let clean = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        return URL(string: "https://www.youtube.com/channel/\(clean)/videos")
    }

    var playlistsPageURL: URL? {
        let clean = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        return URL(string: "https://www.youtube.com/channel/\(clean)/playlists")
    }
}

struct ManagedVideo: Identifiable, Codable, Equatable, Sendable {
    let id: String // 11-char YouTube Video ID
    var channelId: String
    var channelName: String
    var title: String
    var descriptionSnippet: String?
    var categories: [LearningCategory]
    var durationText: String
    var publishedText: String
    var status: VideoApprovalStatus
    var isShort: Bool? = nil
    var playlistId: String? = nil
    var isManualAdded: Bool? = nil

    var primaryCategory: LearningCategory {
        categories.first ?? .science
    }

    var isShortVideo: Bool {
        if let explicit = isShort {
            return explicit
        }
        return YouTubeValidator.looksLikeShortMetadata(title: title, description: descriptionSnippet)
    }

    var thumbnailURL: URL? {
        URL(string: "https://i.ytimg.com/vi/\(id)/maxresdefault.jpg")
    }

    /// Ordered high-to-standard YouTube thumbnail chain so Retina cards render sharp 720p HD
    /// with seamless fallback for older videos lacking maxresdefault.
    var thumbnailCandidateURLs: [URL] {
        [
            "https://i.ytimg.com/vi/\(id)/maxresdefault.jpg",
            "https://i.ytimg.com/vi/\(id)/sddefault.jpg",
            "https://i.ytimg.com/vi/\(id)/hqdefault.jpg",
            "https://i.ytimg.com/vi/\(id)/mqdefault.jpg"
        ].compactMap { URL(string: $0) }
    }
}

struct WatchHistoryEntry: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let childId: String
    let videoId: String
    var videoTitle: String
    var channelName: String
    var category: LearningCategory
    var watchedSeconds: Int
    var lastPositionSeconds: Int
    var lastWatchedAt: Date
}

struct ChannelPreset: Identifiable, Sendable {
    let id: String
    let channelId: String
    let name: String
    let handleOrUrl: String
    let category: LearningCategory
    let ageRange: String
    let avatarHex: String
    let keywords: String
}

struct FamilyBackupPayload: Codable, Sendable {
    var version: Int
    var children: [ChildProfile]
    var activeChildId: String
    var channels: [ManagedChannel]
    var videos: [ManagedVideo]
    var history: [WatchHistoryEntry]
    var themeMode: AppThemeMode
    var language: AppLanguage
    var biometricEnabled: Bool
    var defaultModerationMode: ChannelModerationMode
    var autoRefreshEnabled: Bool? = nil
    var autoRefreshIntervalMinutes: Int? = nil
    var autoCategorizeEnabled: Bool? = nil
    var allowShorts: Bool? = nil
    var festiveTheme: FestiveTheme? = nil
    var themeEffectsEnabled: Bool? = nil
    var frameCharactersEnabled: Bool? = nil
    var lastGlobalSyncAt: Date? = nil
    var syncRevision: Int? = nil
    var settingsRevision: Int? = nil
    var settingsUpdatedAt: Date? = nil
    var activityRevision: Int? = nil
    var activityUpdatedAt: Date? = nil
    var lastModifiedAt: Date? = nil
    var lastModifiedByDevice: String? = nil
    var syncedPinHashV2: String? = nil
    var syncedPinSalt: String? = nil
}

// MARK: - Curated Starter Educational Catalog

enum CuratedCatalog {
    static let presets: [ChannelPreset] = [
        ChannelPreset(id: "p1", channelId: "UCZYTClx2T1of7BRZ86-8fow", name: "SciShow Kids", handleOrUrl: "https://www.youtube.com/@SciShowKids", category: .science, ageRange: "4–9", avatarHex: "0D9488", keywords: "science experiments why nature"),
        ChannelPreset(id: "p2", channelId: "UC2dKp11Bf5_AcczMZTOrsiw", name: "Alphablocks", handleOrUrl: "https://www.youtube.com/channel/UC2dKp11Bf5_AcczMZTOrsiw", category: .english, ageRange: "3–7", avatarHex: "16A34A", keywords: "english phonics reading letters abc"),
        ChannelPreset(id: "p3", channelId: "UCsooa4yRKGN_zEE8iknghZA", name: "TED-Ed", handleOrUrl: "https://www.youtube.com/@TEDEd", category: .logic, ageRange: "8–14", avatarHex: "7C3AED", keywords: "logic riddles critical thinking"),
        ChannelPreset(id: "p4", channelId: "UCc_-hy0u9-oKlNdMKHBudcQ", name: "TheDadLab", handleOrUrl: "https://www.youtube.com/channel/UCc_-hy0u9-oKlNdMKHBudcQ", category: .creativity, ageRange: "3–8", avatarHex: "DB2777", keywords: "stem experiments crafts diy kids"),
        ChannelPreset(id: "p5", channelId: "UCbprhISv-0ReKPPyhf7-Dtw", name: "Science Max", handleOrUrl: "https://www.youtube.com/channel/UCbprhISv-0ReKPPyhf7-Dtw", category: .science, ageRange: "6–12", avatarHex: "0284C7", keywords: "science physics experiments"),
        ChannelPreset(id: "p6", channelId: "UCX6b17PVsYBQ0ip5gyeme-Q", name: "CrashCourse", handleOrUrl: "https://www.youtube.com/@crashcourse", category: .world, ageRange: "9–15", avatarHex: "0284C7", keywords: "world geography history science"),
        ChannelPreset(id: "p7", channelId: "UCYO_jab_esuFRV4b17AJtAw", name: "3Blue1Brown", handleOrUrl: "https://www.youtube.com/@3blue1brown", category: .math, ageRange: "10+", avatarHex: "2563EB", keywords: "math visual geometry logic"),
        ChannelPreset(id: "p8", channelId: "UC7_gcs09iThXybpVGJHZ_7g", name: "PBS Space Time", handleOrUrl: "https://www.youtube.com/@pbsspacetime", category: .world, ageRange: "10+", avatarHex: "1E293B", keywords: "space astronomy universe cosmos")
    ]

    static func starterChannels() -> [ManagedChannel] {
        [
            ManagedChannel(id: "UCZYTClx2T1of7BRZ86-8fow", name: "SciShow Kids", handleOrUrl: "https://www.youtube.com/@SciShowKids", category: .science, avatarColorHex: "0D9488", avatarURL: nil, ageRange: "4–9", status: .approved, moderationMode: .modeAAuto, allowedChildIDs: [], lastSyncedAt: nil),
            ManagedChannel(id: "UC2dKp11Bf5_AcczMZTOrsiw", name: "Alphablocks", handleOrUrl: "https://www.youtube.com/channel/UC2dKp11Bf5_AcczMZTOrsiw", category: .english, avatarColorHex: "16A34A", avatarURL: nil, ageRange: "3–7", status: .approved, moderationMode: .modeAAuto, allowedChildIDs: [], lastSyncedAt: nil),
            ManagedChannel(id: "UCsooa4yRKGN_zEE8iknghZA", name: "TED-Ed", handleOrUrl: "https://www.youtube.com/@TEDEd", category: .logic, avatarColorHex: "7C3AED", avatarURL: nil, ageRange: "8–14", status: .approved, moderationMode: .modeAAuto, allowedChildIDs: [], lastSyncedAt: nil),
            ManagedChannel(id: "UCc_-hy0u9-oKlNdMKHBudcQ", name: "TheDadLab", handleOrUrl: "https://www.youtube.com/channel/UCc_-hy0u9-oKlNdMKHBudcQ", category: .creativity, avatarColorHex: "DB2777", avatarURL: nil, ageRange: "3–8", status: .approved, moderationMode: .modeAAuto, allowedChildIDs: [], lastSyncedAt: nil)
        ]
    }

    static func starterVideos() -> [ManagedVideo] {
        [
            ManagedVideo(id: "1Q_4HXewiS0", channelId: "UCZYTClx2T1of7BRZ86-8fow", channelName: "SciShow Kids", title: "4 Amazing Science Experiments for a Day Inside", descriptionSnippet: "Fun science experiments kids can try at home.", categories: [.science, .creativity], durationText: "17:09", publishedText: "2020-12-28", status: .approved, isShort: false),
            ManagedVideo(id: "hHQpiCrZSIc", channelId: "UCZYTClx2T1of7BRZ86-8fow", channelName: "SciShow Kids", title: "The Amazing Science of Balloons", descriptionSnippet: "Learn how air and balloons work with fun science.", categories: [.science], durationText: "13:50", publishedText: "2023-12-04", status: .approved, isShort: false),
            ManagedVideo(id: "xg4_gWt8N_Q", channelId: "UC2dKp11Bf5_AcczMZTOrsiw", channelName: "Alphablocks", title: "The Alphabet From A - Z | Phonics For Kids", descriptionSnippet: "Learn to read with A to Z phonics songs.", categories: [.english], durationText: "02:35", publishedText: "2017-05-15", status: .approved, isShort: false),
            ManagedVideo(id: "VxBEmaaSh1c", channelId: "UC2dKp11Bf5_AcczMZTOrsiw", channelName: "Alphablocks", title: "One Syllable Words | Phonics for Kids", descriptionSnippet: "Reading phonics and English words for children.", categories: [.english], durationText: "23:07", publishedText: "2017-09-27", status: .approved, isShort: false),
            ManagedVideo(id: "7yDmGnA8Hw0", channelId: "UCsooa4yRKGN_zEE8iknghZA", channelName: "TED-Ed", title: "Can you solve the bridge riddle?", descriptionSnippet: "Classic logic and math puzzle for critical thinking.", categories: [.logic, .math], durationText: "03:50", publishedText: "2015-09-01", status: .approved, isShort: false),
            ManagedVideo(id: "7Vd1dTBVbFg", channelId: "UCsooa4yRKGN_zEE8iknghZA", channelName: "TED-Ed", title: "Can you solve the passcode riddle?", descriptionSnippet: "Logic riddle to test problem solving.", categories: [.logic, .math], durationText: "04:08", publishedText: "2016-07-07", status: .approved, isShort: false)
        ]
    }
}

// MARK: - Validators & Color Helper

enum YouTubeValidator {
    private static let allowedChars = CharacterSet(
        charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"
    )

    static func isValidVideoID(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 11 else { return false }
        return trimmed.unicodeScalars.allSatisfy { allowedChars.contains($0) }
    }

    static func isValidChannelID(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("UC"), trimmed.count >= 20, trimmed.count <= 32 else { return false }
        return trimmed.unicodeScalars.allSatisfy { allowedChars.contains($0) }
    }

    /// Extracts the first http/https URL even if the pasted string contains surrounding title text.
    private static func extractFirstURL(from input: String) -> URL? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = URL(string: trimmed), direct.host != nil {
            return direct
        }
        if let range = trimmed.range(of: #"https?://[^\s<>"']+"#, options: .regularExpression) {
            let candidate = String(trimmed[range]).trimmingCharacters(in: CharacterSet(charactersIn: ".,);]"))
            return URL(string: candidate)
        }
        return nil
    }

    static func extractVideoID(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if isValidVideoID(trimmed) { return trimmed }

        guard let url = extractFirstURL(from: trimmed), let host = url.host?.lowercased() else { return nil }
        guard host.contains("youtube.com") || host.contains("youtu.be") || host.contains("youtube-nocookie.com") else {
            return nil
        }

        if host.contains("youtu.be") {
            let candidate = url.pathComponents.last ?? ""
            return isValidVideoID(candidate) ? candidate : nil
        }

        if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
           let v = items.first(where: { $0.name == "v" })?.value,
           isValidVideoID(v) {
            return v
        }

        let parts = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
        if let idx = parts.firstIndex(where: { $0 == "embed" || $0 == "shorts" || $0 == "v" }),
           idx + 1 < parts.count,
           isValidVideoID(parts[idx + 1]) {
            return parts[idx + 1]
        }
        return nil
    }

    static func extractChannelID(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if isValidChannelID(trimmed) { return trimmed }

        if let range = trimmed.range(of: #"UC[a-zA-Z0-9_-]{18,30}"#, options: .regularExpression) {
            let candidate = String(trimmed[range])
            if isValidChannelID(candidate) { return candidate }
        }
        return nil
    }

    static func isValidPlaylistID(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 12, trimmed.count <= 64 else { return false }
        guard trimmed.unicodeScalars.allSatisfy({ allowedChars.contains($0) }) else { return false }
        let prefixes = ["PL", "UU", "LL", "FL", "OLAK", "RD", "EC", "EL", "PU", "CL"]
        return prefixes.contains { trimmed.hasPrefix($0) }
    }

    static func extractPlaylistID(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if isValidPlaylistID(trimmed) { return trimmed }

        // 1. Parse URL query `?list=...` (even if pasted with surrounding text)
        if let url = extractFirstURL(from: trimmed),
           let host = url.host?.lowercased(),
           (host.contains("youtube.com") || host.contains("youtu.be") || host.contains("youtube-nocookie.com")),
           let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
           let list = items.first(where: { $0.name == "list" })?.value {
            let cleanList = list.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleanList.count >= 10, cleanList.count <= 64,
               cleanList.unicodeScalars.allSatisfy({ allowedChars.contains($0) }) {
                return cleanList
            }
        }

        // 2. Regex fallback for `list=...` query fragment anywhere in string
        if let listRange = trimmed.range(of: #"[?&]list=([a-zA-Z0-9_-]{10,64})"#, options: .regularExpression) {
            let fragment = String(trimmed[listRange])
            if let eq = fragment.firstIndex(of: "=") {
                let candidate = String(fragment[fragment.index(after: eq)...])
                if candidate.count >= 10, candidate.count <= 64 {
                    return candidate
                }
            }
        }

        // 3. Bare playlist ID pattern inside text
        if let range = trimmed.range(of: #"(?:PL|OLAK5uy_|UU|FL|RD|EL|EC|PU|CL)[a-zA-Z0-9_-]{10,56}"#, options: .regularExpression) {
            return String(trimmed[range])
        }
        return nil
    }

    static func isShortURL(_ input: String) -> Bool {
        let lower = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower.contains("youtube.com/shorts/") || lower.contains("youtube-nocookie.com/shorts/")
    }

    static func looksLikeShortMetadata(title: String, description: String? = nil) -> Bool {
        let combined = "\(title) \(description ?? "")".lowercased()
        let markers = ["#shorts", "#short ", "#youtubeshorts", "(shorts)", "[shorts]", " yt shorts"]
        return markers.contains { combined.contains($0) } || combined.hasSuffix("#short")
    }
}

enum ColorHex {
    static func color(from hex: String) -> Color {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        return Color(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0
        )
    }
}
