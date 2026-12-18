import SwiftUI
import WebKit
import ImageIO

// MARK: - Models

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

    func label(lang: AppLanguage) -> String {
        switch self {
        case .system: return lang == .vi ? "Tự động" : "Auto"
        case .light: return lang == .vi ? "Sáng" : "Light"
        case .dark: return lang == .vi ? "Tối" : "Dark"
        }
    }

    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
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

struct ApprovedChannel: Identifiable, Codable, Equatable, Sendable {
    let id: String
    var name: String
    var handleOrUrl: String
    var category: String
    var avatarColorHex: String
    var ageRange: String
    var lastSyncedAt: Date?

    var rssURL: URL? {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: "https://www.youtube.com/feeds/videos.xml?channel_id=\(trimmed)")
    }
}

struct KidVideoItem: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let channelId: String
    var channelName: String
    var title: String
    var category: String
    var durationText: String
    var publishedText: String

    var thumbnailURL: URL? {
        URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg")
    }
}

struct ChannelPreset: Identifiable, Sendable {
    let id: String
    let channelId: String
    let name: String
    let handleOrUrl: String
    let category: String
    let ageRange: String
    let avatarHex: String
    let keywords: String
}

struct PersistedStoreData: Codable, Sendable {
    var channels: [ApprovedChannel]
    var videos: [KidVideoItem]
    var themeMode: AppThemeMode
    var language: AppLanguage
    var watchedCountToday: Int
    var watchedDateStamp: String
}

// MARK: - Validation & Helpers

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

    static func extractVideoID(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if isValidVideoID(trimmed) { return trimmed }

        guard let url = URL(string: trimmed), let host = url.host?.lowercased() else { return nil }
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

// MARK: - Lightweight Downsampled Image Cache (iPad Air 2 / 2GB RAM)

final class DownsampledImageCache: @unchecked Sendable {
    static let shared = DownsampledImageCache()

    private let cache = NSCache<NSURL, UIImage>()
    private let session: URLSession

    private init() {
        cache.countLimit = 60
        cache.totalCostLimit = 20 * 1024 * 1024

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 18
        config.httpMaximumConnectionsPerHost = 3
        self.session = URLSession(configuration: config)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }

    @objc private func handleMemoryWarning() {
        clearCache()
    }

    func clearCache() {
        cache.removeAllObjects()
    }

    func cachedImage(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func loadImage(from url: URL, maxPixelSize: CGFloat = 480) async -> UIImage? {
        let key = url as NSURL
        if let existing = cache.object(forKey: key) {
            return existing
        }

        do {
            let (data, response) = try await session.data(from: url)
            guard !Task.isCancelled,
                  let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  !data.isEmpty,
                  let image = Self.downsample(data: data, maxPixelSize: maxPixelSize) else {
                return nil
            }
            let cost = Int(image.size.width * image.size.height * 4)
            cache.setObject(image, forKey: key, cost: cost)
            return image
        } catch {
            return nil
        }
    }

    private static func downsample(data: Data, maxPixelSize: CGFloat) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
            return UIImage(data: data)
        }
        let downsampleOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions) else {
            return UIImage(data: data)
        }
        return UIImage(cgImage: cgImage)
    }
}

struct SafeThumbnailView: View {
    let url: URL?
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color(uiColor: .secondarySystemFill)
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.secondary)
            }
        }
        .clipped()
        .task(id: url) {
            guard let url = url else {
                image = nil
                return
            }
            if let cached = DownsampledImageCache.shared.cachedImage(for: url) {
                image = cached
                return
            }
            image = await DownsampledImageCache.shared.loadImage(from: url, maxPixelSize: 480)
        }
    }
}

// MARK: - YouTube RSS & Channel Resolver (No API Key Required)

private final class YouTubeRSSParser: NSObject, XMLParserDelegate {
    private var entries: [(videoId: String, title: String, publishedText: String)] = []
    private var inEntry = false
    private var currentElement = ""
    private var currentVideoId = ""
    private var currentTitle = ""
    private var currentPublished = ""

    func parse(data: Data) -> [(videoId: String, title: String, publishedText: String)] {
        entries = []
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.shouldProcessNamespaces = false
        parser.parse()
        return entries
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        currentElement = elementName
        if elementName == "entry" {
            inEntry = true
            currentVideoId = ""
            currentTitle = ""
            currentPublished = ""
        } else if inEntry {
            if elementName == "yt:videoId" { currentVideoId = "" }
            else if elementName == "title" { currentTitle = "" }
            else if elementName == "published" { currentPublished = "" }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard inEntry else { return }
        switch currentElement {
        case "yt:videoId": currentVideoId += string
        case "title": currentTitle += string
        case "published": currentPublished += string
        default: break
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        if elementName == "entry" && inEntry {
            let vid = currentVideoId.trimmingCharacters(in: .whitespacesAndNewlines)
            let title = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            if YouTubeValidator.isValidVideoID(vid), !title.isEmpty {
                let shortDate = String(currentPublished.trimmingCharacters(in: .whitespacesAndNewlines).prefix(10))
                entries.append((videoId: vid, title: title, publishedText: shortDate))
            }
            inEntry = false
        }
        currentElement = ""
    }
}

enum YouTubeSyncService {
    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 14
        cfg.timeoutIntervalForResource = 22
        return URLSession(configuration: cfg)
    }()

    static func resolveChannelID(from input: String) async throws -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let directID = YouTubeValidator.extractChannelID(from: trimmed) {
            return directID
        }

        let targetURL: URL?
        if let url = URL(string: trimmed), let scheme = url.scheme, scheme == "http" || scheme == "https" {
            targetURL = url
        } else if trimmed.hasPrefix("@") {
            let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trimmed
            targetURL = URL(string: "https://www.youtube.com/\(encoded)")
        } else {
            let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
            targetURL = URL(string: "https://www.youtube.com/results?search_query=\(encoded)&sp=EgIQAg%253D%253D")
        }

        guard let finalURL = targetURL else {
            throw NSError(domain: "KidTubeSync", code: -1, userInfo: [NSLocalizedDescriptionKey: "Link hoặc tên kênh không hợp lệ."])
        }

        var req = URLRequest(url: finalURL)
        req.setValue(
            "Mozilla/5.0 (iPad; CPU OS 15_8 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )

        let (data, _) = try await session.data(for: req)
        guard let html = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "KidTubeSync", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không đọc được trang kênh."])
        }

        let patterns = [
            #""channelId":"(UC[a-zA-Z0-9_-]{18,30})""#,
            #""externalId":"(UC[a-zA-Z0-9_-]{18,30})""#,
            #"youtube\.com/channel/(UC[a-zA-Z0-9_-]{18,30})"#
        ]

        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
               let range = Range(match.range(at: 1), in: html) {
                let candidate = String(html[range])
                if YouTubeValidator.isValidChannelID(candidate) {
                    return candidate
                }
            }
        }

        throw NSError(domain: "KidTubeSync", code: -3, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy mã kênh (UC...)."])
    }

    static func fetchLatestVideos(for channel: ApprovedChannel, limit: Int = 15) async throws -> [KidVideoItem] {
        guard let rssURL = channel.rssURL else {
            throw NSError(domain: "KidTubeSync", code: -4, userInfo: [NSLocalizedDescriptionKey: "URL RSS không hợp lệ."])
        }

        let (data, response) = try await session.data(from: rssURL)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "KidTubeSync", code: -5, userInfo: [NSLocalizedDescriptionKey: "Kênh chưa trả về dữ liệu RSS."])
        }

        let parsed = YouTubeRSSParser().parse(data: data).prefix(limit)
        return parsed.map { entry in
            KidVideoItem(
                id: entry.videoId,
                channelId: channel.id,
                channelName: channel.name,
                title: entry.title,
                category: channel.category,
                durationText: "RSS",
                publishedText: entry.publishedText
            )
        }
    }
}

// MARK: - Verified Curated Catalog

enum CuratedChannelCatalog {
    static let presets: [ChannelPreset] = [
        ChannelPreset(id: "p1", channelId: "UCZYTClx2T1of7BRZ86-8fow", name: "SciShow Kids", handleOrUrl: "https://www.youtube.com/@SciShowKids", category: "Science", ageRange: "4–9", avatarHex: "0D9488", keywords: "science experiments why nature"),
        ChannelPreset(id: "p2", channelId: "UC2dKp11Bf5_AcczMZTOrsiw", name: "Alphablocks", handleOrUrl: "https://www.youtube.com/channel/UC2dKp11Bf5_AcczMZTOrsiw", category: "English", ageRange: "3–7", avatarHex: "16A34A", keywords: "english phonics reading letters abc"),
        ChannelPreset(id: "p3", channelId: "UCsooa4yRKGN_zEE8iknghZA", name: "TED-Ed", handleOrUrl: "https://www.youtube.com/@TEDEd", category: "Logic", ageRange: "8–14", avatarHex: "DC2626", keywords: "logic riddles critical thinking"),
        ChannelPreset(id: "p4", channelId: "UCc_-hy0u9-oKlNdMKHBudcQ", name: "TheDadLab", handleOrUrl: "https://www.youtube.com/channel/UCc_-hy0u9-oKlNdMKHBudcQ", category: "Science", ageRange: "3–8", avatarHex: "EA580C", keywords: "stem experiments crafts kids"),
        ChannelPreset(id: "p5", channelId: "UCbprhISv-0ReKPPyhf7-Dtw", name: "Science Max", handleOrUrl: "https://www.youtube.com/channel/UCbprhISv-0ReKPPyhf7-Dtw", category: "Science", ageRange: "6–12", avatarHex: "0284C7", keywords: "science physics experiments"),
        ChannelPreset(id: "p6", channelId: "UCX6b17PVsYBQ0ip5gyeme-Q", name: "CrashCourse", handleOrUrl: "https://www.youtube.com/@crashcourse", category: "Science", ageRange: "9–15", avatarHex: "7C3AED", keywords: "science geography history stem"),
        ChannelPreset(id: "p7", channelId: "UCYO_jab_esuFRV4b17AJtAw", name: "3Blue1Brown", handleOrUrl: "https://www.youtube.com/@3blue1brown", category: "Math", ageRange: "10+", avatarHex: "D97706", keywords: "math visual geometry logic"),
        ChannelPreset(id: "p8", channelId: "UC7_gcs09iThXybpVGJHZ_7g", name: "PBS Space Time", handleOrUrl: "https://www.youtube.com/@pbsspacetime", category: "Science", ageRange: "10+", avatarHex: "1E293B", keywords: "space astronomy physics cosmos")
    ]

    static let starterChannels: [ApprovedChannel] = [
        ApprovedChannel(id: "UCZYTClx2T1of7BRZ86-8fow", name: "SciShow Kids", handleOrUrl: "https://www.youtube.com/@SciShowKids", category: "Science", avatarColorHex: "0D9488", ageRange: "4–9", lastSyncedAt: nil),
        ApprovedChannel(id: "UC2dKp11Bf5_AcczMZTOrsiw", name: "Alphablocks", handleOrUrl: "https://www.youtube.com/channel/UC2dKp11Bf5_AcczMZTOrsiw", category: "English", avatarColorHex: "16A34A", ageRange: "3–7", lastSyncedAt: nil),
        ApprovedChannel(id: "UCsooa4yRKGN_zEE8iknghZA", name: "TED-Ed", handleOrUrl: "https://www.youtube.com/@TEDEd", category: "Logic", avatarColorHex: "DC2626", ageRange: "8–14", lastSyncedAt: nil)
    ]

    static let starterVideos: [KidVideoItem] = [
        KidVideoItem(id: "1Q_4HXewiS0", channelId: "UCZYTClx2T1of7BRZ86-8fow", channelName: "SciShow Kids", title: "4 Amazing Science Experiments for a Day Inside", category: "Science", durationText: "17:09", publishedText: "2020-12-28"),
        KidVideoItem(id: "hHQpiCrZSIc", channelId: "UCZYTClx2T1of7BRZ86-8fow", channelName: "SciShow Kids", title: "The Amazing Science of Balloons", category: "Science", durationText: "13:50", publishedText: "2023-12-04"),
        KidVideoItem(id: "xg4_gWt8N_Q", channelId: "UC2dKp11Bf5_AcczMZTOrsiw", channelName: "Alphablocks", title: "The Alphabet From A - Z | Phonics For Kids", category: "English", durationText: "02:35", publishedText: "2017-05-15"),
        KidVideoItem(id: "7yDmGnA8Hw0", channelId: "UCsooa4yRKGN_zEE8iknghZA", channelName: "TED-Ed", title: "Can you solve the bridge riddle?", category: "Logic", durationText: "03:50", publishedText: "2015-09-01")
    ]
}

// MARK: - Store

@MainActor
final class KidTubeStore: ObservableObject {
    @Published var channels: [ApprovedChannel] = []
    @Published var videos: [KidVideoItem] = []
    @Published var themeMode: AppThemeMode = .system
    @Published var language: AppLanguage = .vi
    @Published var selectedChannelId: String? = nil
    @Published var selectedCategory: String = "All"
    @Published var searchQuery: String = ""
    @Published var activeVideo: KidVideoItem? = nil
    @Published var watchedCountToday: Int = 0
    @Published var isSyncing: Bool = false
    @Published var toastMessage: String? = nil
    @Published var toastIsError: Bool = false

    private var watchedDateStamp: String = ""
    private var toastDismissTask: Task<Void, Never>?
    private let storeFileURL: URL

    init() {
        let fm = FileManager.default
        let baseDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        let appDir = baseDir.appendingPathComponent("KidTubeSafe", isDirectory: true)
        try? fm.createDirectory(at: appDir, withIntermediateDirectories: true)
        self.storeFileURL = appDir.appendingPathComponent("kidtube_store_v2.json")

        self.watchedDateStamp = KidTubeStore.todayStamp()
        loadFromDisk()
        resetDailyCounterIfNeeded()
    }

    static func todayStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    var categories: [String] {
        var set = Set<String>(["All"])
        for ch in channels { set.insert(ch.category) }
        for vid in videos { set.insert(vid.category) }
        let ordered = ["All", "English", "Math", "Science", "Logic"]
        let rest = set.subtracting(ordered).sorted()
        return ordered.filter { set.contains($0) } + rest
    }

    var filteredVideos: [KidVideoItem] {
        let allowedIDs = Set(channels.map { $0.id })
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return videos.filter { vid in
            guard allowedIDs.contains(vid.channelId) else { return false }
            if let chId = selectedChannelId, vid.channelId != chId { return false }
            if selectedCategory != "All",
               vid.category.caseInsensitiveCompare(selectedCategory) != .orderedSame {
                return false
            }
            if !q.isEmpty {
                return vid.title.lowercased().contains(q)
                    || vid.channelName.lowercased().contains(q)
                    || vid.category.lowercased().contains(q)
            }
            return true
        }
    }

    func playVideo(_ video: KidVideoItem) {
        let allowedIDs = Set(channels.map { $0.id })
        guard allowedIDs.contains(video.channelId), YouTubeValidator.isValidVideoID(video.id) else {
            showToast(language == .vi ? "Video không thuộc kênh đã duyệt." : "Video is not from an approved channel.", isError: true)
            return
        }
        resetDailyCounterIfNeeded()
        activeVideo = video
        watchedCountToday += 1
        saveToDisk()
    }

    func closePlayer() {
        activeVideo = nil
    }

    func cycleThemeMode() {
        themeMode = themeMode.next
        saveToDisk()
    }

    func setThemeMode(_ mode: AppThemeMode) {
        themeMode = mode
        saveToDisk()
    }

    func toggleLanguage() {
        language = (language == .vi) ? .en : .vi
        saveToDisk()
    }

    func addChannelFromPreset(_ preset: ChannelPreset) {
        addChannel(
            channelId: preset.channelId,
            name: preset.name,
            handleOrUrl: preset.handleOrUrl,
            category: preset.category,
            ageRange: preset.ageRange,
            avatarColorHex: preset.avatarHex
        )
    }

    func addChannel(
        channelId: String,
        name: String,
        handleOrUrl: String,
        category: String,
        ageRange: String = "3–10",
        avatarColorHex: String = "FF0000"
    ) {
        let cleanID = channelId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard YouTubeValidator.isValidChannelID(cleanID) else {
            showToast(language == .vi ? "Mã kênh phải bắt đầu bằng UC..." : "Channel ID must start with UC...", isError: true)
            return
        }

        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = cleanName.isEmpty ? cleanID : cleanName
        let cleanCat = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalCat = cleanCat.isEmpty ? "Science" : cleanCat

        if let idx = channels.firstIndex(where: { $0.id == cleanID }) {
            channels[idx].name = finalName
            channels[idx].category = finalCat
            channels[idx].ageRange = ageRange
            saveToDisk()
            syncSingleChannel(channels[idx])
            return
        }

        let newChannel = ApprovedChannel(
            id: cleanID,
            name: finalName,
            handleOrUrl: handleOrUrl.trimmingCharacters(in: .whitespacesAndNewlines),
            category: finalCat,
            avatarColorHex: avatarColorHex,
            ageRange: ageRange,
            lastSyncedAt: nil
        )
        channels.insert(newChannel, at: 0)
        saveToDisk()
        syncSingleChannel(newChannel)
    }

    func removeChannel(_ channel: ApprovedChannel) {
        channels.removeAll { $0.id == channel.id }
        videos.removeAll { $0.channelId == channel.id }
        if selectedChannelId == channel.id { selectedChannelId = nil }
        if activeVideo?.channelId == channel.id { activeVideo = nil }
        saveToDisk()
        showToast(language == .vi ? "Đã gỡ kênh \(channel.name)" : "Removed \(channel.name)", isError: false)
    }

    func addManualVideo(urlOrId: String, title: String, channelId: String?) {
        guard let vid = YouTubeValidator.extractVideoID(from: urlOrId) else {
            showToast(language == .vi ? "Link hoặc mã video YouTube không hợp lệ." : "Invalid YouTube video URL or ID.", isError: true)
            return
        }
        guard let ch = channels.first(where: { $0.id == channelId }) ?? channels.first else {
            showToast(language == .vi ? "Hãy duyệt ít nhất 1 kênh trước." : "Approve at least one channel first.", isError: true)
            return
        }

        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty
            ? (language == .vi ? "Video duyệt (\(ch.name))" : "Approved Video (\(ch.name))")
            : cleanTitle

        let item = KidVideoItem(
            id: vid,
            channelId: ch.id,
            channelName: ch.name,
            title: finalTitle,
            category: ch.category,
            durationText: "HD",
            publishedText: KidTubeStore.todayStamp()
        )
        videos.removeAll { $0.id == vid }
        videos.insert(item, at: 0)
        saveToDisk()
        showToast(language == .vi ? "Đã thêm video vào danh sách duyệt." : "Added video to approved list.", isError: false)
    }

    func syncSingleChannel(_ channel: ApprovedChannel) {
        Task {
            isSyncing = true
            defer { isSyncing = false }
            do {
                let fetched = try await YouTubeSyncService.fetchLatestVideos(for: channel, limit: 15)
                mergeVideos(fetched, forChannelId: channel.id)
                if let idx = channels.firstIndex(where: { $0.id == channel.id }) {
                    channels[idx].lastSyncedAt = Date()
                }
                saveToDisk()
                showToast(
                    language == .vi
                        ? "Đã cập nhật \(fetched.count) video từ \(channel.name)"
                        : "Synced \(fetched.count) videos from \(channel.name)",
                    isError: false
                )
            } catch {
                showToast(
                    language == .vi
                        ? "Đã lưu \(channel.name) (chưa tải được RSS ngay)"
                        : "Saved \(channel.name) (RSS sync pending)",
                    isError: false
                )
            }
        }
    }

    func syncAllChannels() {
        let currentChannels = channels
        guard !currentChannels.isEmpty, !isSyncing else { return }

        Task {
            isSyncing = true
            defer { isSyncing = false }

            var syncedResults: [(String, [KidVideoItem])] = []
            await withTaskGroup(of: (String, [KidVideoItem])?.self) { group in
                for ch in currentChannels {
                    group.addTask {
                        guard let items = try? await YouTubeSyncService.fetchLatestVideos(for: ch, limit: 15) else {
                            return nil
                        }
                        return (ch.id, items)
                    }
                }
                for await pair in group {
                    if let pair = pair {
                        syncedResults.append(pair)
                    }
                }
            }

            var totalCount = 0
            for (channelId, fetched) in syncedResults {
                mergeVideos(fetched, forChannelId: channelId)
                totalCount += fetched.count
                if let idx = channels.firstIndex(where: { $0.id == channelId }) {
                    channels[idx].lastSyncedAt = Date()
                }
            }

            saveToDisk()
            showToast(
                language == .vi
                    ? "Đã đồng bộ \(totalCount) video mới"
                    : "Synced \(totalCount) videos",
                isError: false
            )
        }
    }

    private func mergeVideos(_ incoming: [KidVideoItem], forChannelId channelId: String) {
        guard !incoming.isEmpty else { return }
        let existingForChannel = videos.filter { $0.channelId == channelId }
        let incomingIDs = Set(incoming.map { $0.id })
        let keptOld = existingForChannel.filter { !incomingIDs.contains($0.id) }
        let otherChannelVideos = videos.filter { $0.channelId != channelId }
        videos = Array((incoming + keptOld).prefix(25)) + otherChannelVideos
    }

    private func resetDailyCounterIfNeeded() {
        let today = KidTubeStore.todayStamp()
        if watchedDateStamp != today {
            watchedDateStamp = today
            watchedCountToday = 0
        }
    }

    func showToast(_ message: String, isError: Bool) {
        toastDismissTask?.cancel()
        toastMessage = message
        toastIsError = isError
        toastDismissTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if !Task.isCancelled {
                self.toastMessage = nil
            }
        }
    }

    private func loadFromDisk() {
        if let data = try? Data(contentsOf: storeFileURL),
           let decoded = try? JSONDecoder().decode(PersistedStoreData.self, from: data),
           !decoded.channels.isEmpty {
            self.channels = decoded.channels
            self.videos = decoded.videos
            self.themeMode = decoded.themeMode
            self.language = decoded.language
            self.watchedCountToday = decoded.watchedCountToday
            self.watchedDateStamp = decoded.watchedDateStamp.isEmpty ? KidTubeStore.todayStamp() : decoded.watchedDateStamp
            return
        }

        self.channels = CuratedChannelCatalog.starterChannels
        self.videos = CuratedChannelCatalog.starterVideos
        self.themeMode = .system
        self.language = .vi
        self.watchedCountToday = 0
        self.watchedDateStamp = KidTubeStore.todayStamp()
        saveToDisk()
    }

    func saveToDisk() {
        let payload = PersistedStoreData(
            channels: channels,
            videos: videos,
            themeMode: themeMode,
            language: language,
            watchedCountToday: watchedCountToday,
            watchedDateStamp: watchedDateStamp
        )
        guard let encoded = try? JSONEncoder().encode(payload) else { return }
        try? encoded.write(to: storeFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

// MARK: - Locked Non-Persistent YouTube Embed Player (iPadOS 15+)

struct LockedYouTubePlayerView: UIViewRepresentable {
    let videoId: String

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.backgroundColor = .black
        webView.isOpaque = false
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        context.coordinator.load(videoId: videoId, in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.currentVideoID != videoId {
            context.coordinator.load(videoId: videoId, in: webView)
        }
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.loadHTMLString("", baseURL: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private static let containerHost = "kidtubesafe.local"
        private static let containerURL = URL(string: "https://kidtubesafe.local")!

        var currentVideoID: String = ""

        func load(videoId: String, in webView: WKWebView) {
            guard YouTubeValidator.isValidVideoID(videoId) else { return }
            currentVideoID = videoId
            let html = """
            <!DOCTYPE html>
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>
              * { box-sizing: border-box; margin: 0; padding: 0; }
              html, body { width: 100%; height: 100%; background: #000; overflow: hidden; }
              iframe { position: absolute; top: 0; left: 0; width: 100%; height: 100%; border: 0; }
            </style>
            </head>
            <body>
              <iframe
                src="https://www.youtube-nocookie.com/embed/\(videoId)?autoplay=1&playsinline=1&rel=0&modestbranding=1&iv_load_policy=3"
                referrerpolicy="strict-origin-when-cross-origin"
                allow="accelerometer; autoplay; encrypted-media; gyroscope; picture-in-picture; fullscreen"
                allowfullscreen>
              </iframe>
            </body>
            </html>
            """
            webView.loadHTMLString(html, baseURL: Self.containerURL)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            // Chặn hoàn toàn thao tác bé bấm ra trang ngoài YouTube
            if navigationAction.navigationType == .linkActivated {
                decisionHandler(.cancel)
                return
            }

            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            let scheme = (url.scheme ?? "").lowercased()
            let host = (url.host ?? "").lowercased()
            let path = url.path.lowercased()

            if scheme == "about" || scheme == "data" {
                decisionHandler(.allow)
                return
            }

            if scheme == "https" && host == Self.containerHost {
                decisionHandler(.allow)
                return
            }

            let isAllowedEmbed = scheme == "https"
                && (host == "www.youtube-nocookie.com" || host == "youtube-nocookie.com" || host == "www.youtube.com")
                && path.hasPrefix("/embed/")

            decisionHandler(isAllowedEmbed ? .allow : .cancel)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            return nil
        }
    }
}

// MARK: - Main Interface

struct KidTubeMainView: View {
    @ObservedObject var store: KidTubeStore
    @State private var showGate = false
    @State private var showDashboard = false

    private let columns = [GridItem(.adaptive(minimum: 270, maximum: 420), spacing: 18)]

    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                channelStrip
                categoryStrip
                videoFeed
            }

            if let video = store.activeVideo {
                LockedPlayerOverlay(video: video, store: store)
                    .transition(.opacity)
                    .zIndex(10)
            }

            if let toast = store.toastMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: store.toastIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        Text(toast)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(store.toastIsError ? Color.red.opacity(0.92) : Color(uiColor: .label).opacity(0.9))
                    .foregroundStyle(store.toastIsError ? Color.white : Color(uiColor: .systemBackground))
                    .clipShape(Capsule())
                    .padding(.bottom, 20)
                }
                .zIndex(20)
            }
        }
        .preferredColorScheme(store.themeMode.colorScheme)
        .sheet(isPresented: $showGate) {
            MathParentalGateSheet(language: store.language) {
                showGate = false
                showDashboard = true
            }
        }
        .sheet(isPresented: $showDashboard) {
            ParentalDashboardSheet(store: store)
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                store.selectedChannelId = nil
                store.selectedCategory = "All"
                store.searchQuery = ""
            } label: {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.red)
                            .frame(width: 34, height: 24)
                        Image(systemName: "play.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    Text("KidTube")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                }
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(
                    store.language == .vi ? "Tìm trong kênh đã duyệt..." : "Search approved videos...",
                    text: $store.searchQuery
                )
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)

                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(Capsule())

            Button {
                store.syncAllChannels()
            } label: {
                Group {
                    if store.isSyncing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
                .frame(width: 34, height: 34)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Button {
                store.cycleThemeMode()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: store.themeMode.iconName)
                    Text(store.themeMode.label(lang: store.language))
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                store.toggleLanguage()
            } label: {
                Text(store.language == .vi ? "VI" : "EN")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                showGate = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "lock.shield.fill")
                    Text(store.language == .vi ? "Phụ huynh" : "Parents")
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.red.opacity(0.14))
                .foregroundStyle(Color.red)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(uiColor: .systemBackground))
    }

    private var channelStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ChannelFilterPill(
                    title: store.language == .vi ? "Tất cả" : "All",
                    color: .red,
                    isSelected: store.selectedChannelId == nil
                ) {
                    store.selectedChannelId = nil
                }

                ForEach(store.channels) { ch in
                    ChannelFilterPill(
                        title: ch.name,
                        color: ColorHex.color(from: ch.avatarColorHex),
                        isSelected: store.selectedChannelId == ch.id
                    ) {
                        store.selectedChannelId = (store.selectedChannelId == ch.id) ? nil : ch.id
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Color(uiColor: .systemBackground))
    }

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.categories, id: \.self) { cat in
                    let active = store.selectedCategory == cat
                    Button {
                        store.selectedCategory = cat
                    } label: {
                        Text(cat == "All" ? (store.language == .vi ? "Tất cả chủ đề" : "All Topics") : cat)
                            .font(.subheadline.weight(active ? .semibold : .regular))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(active ? Color.primary : Color(uiColor: .secondarySystemGroupedBackground))
                            .foregroundStyle(active ? Color(uiColor: .systemBackground) : Color.primary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .background(Color(uiColor: .systemBackground))
    }

    private var videoFeed: some View {
        ScrollView {
            let items = store.filteredVideos
            if items.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tv.slash")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    Text(store.language == .vi ? "Chưa có video nào trong bộ lọc hiện tại" : "No videos match current filter")
                        .font(.headline)
                    Button(store.language == .vi ? "Mở Cổng Phụ Huynh" : "Open Parental Gate") {
                        showGate = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
            } else {
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(items) { vid in
                        VideoCardView(video: vid) {
                            store.playVideo(vid)
                        }
                    }
                }
                .padding(16)
            }
        }
    }
}

private struct ChannelFilterPill: View {
    let title: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Circle()
                    .fill(color)
                    .frame(width: 22, height: 22)
                    .overlay(
                        Text(String(title.prefix(1)).uppercased())
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                    )
                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isSelected ? Color.red.opacity(0.15) : Color(uiColor: .secondarySystemGroupedBackground))
            .overlay(
                Capsule()
                    .stroke(isSelected ? Color.red : Color.clear, lineWidth: 1.5)
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct VideoCardView: View {
    let video: KidVideoItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottomTrailing) {
                    SafeThumbnailView(url: video.thumbnailURL)
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)

                    Text(video.durationText)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.78))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .padding(6)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(video.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 6) {
                        Text(video.channelName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text("•")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(video.category)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(8)
            .background(Color(uiColor: .systemBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color(uiColor: .separator).opacity(0.25), lineWidth: 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Locked Player Overlay

private struct LockedPlayerOverlay: View {
    let video: KidVideoItem
    @ObservedObject var store: KidTubeStore

    private var siblingVideos: [KidVideoItem] {
        Array(store.filteredVideos.filter { $0.id != video.id }.prefix(8))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    store.closePlayer()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                        Text(store.language == .vi ? "Quay lại" : "Back")
                    }
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.14))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                Text(video.channelName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            LockedYouTubePlayerView(videoId: video.id)
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .frame(maxWidth: 960)
                .background(Color.black)

            VStack(alignment: .leading, spacing: 6) {
                Text(video.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(2)

                Text(store.language == .vi ? "Kênh đã duyệt • Chỉ phát nội dung an toàn" : "Approved Channel • Safe Playback Only")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            if !siblingVideos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(siblingVideos) { nextVid in
                            Button {
                                store.playVideo(nextVid)
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    SafeThumbnailView(url: nextVid.thumbnailURL)
                                        .frame(width: 168, height: 95)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    Text(nextVid.title)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.white)
                                        .lineLimit(2)
                                        .frame(width: 168, alignment: .leading)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            Spacer()
        }
        .background(Color.black.ignoresSafeArea())
    }
}

// MARK: - Math Parental Gate

private struct MathParentalGateSheet: View {
    let language: AppLanguage
    let onUnlock: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var a = Int.random(in: 7...14)
    @State private var b = Int.random(in: 6...12)
    @State private var answerText = ""
    @State private var failed = false

    var body: some View {
        NavigationView {
            VStack(spacing: 18) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(.red)

                Text(language == .vi ? "Xác thực phụ huynh" : "Parental Gate")
                    .font(.title2.weight(.bold))

                Text(language == .vi ? "Giải phép tính sau để mở cài đặt kênh:" : "Solve this math check to open channel settings:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Text("\(a) × \(b) = ?")
                    .font(.system(size: 32, weight: .bold, design: .rounded))

                TextField(language == .vi ? "Nhập kết quả" : "Enter answer", text: $answerText)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 180)
                    .multilineTextAlignment(.center)

                if failed {
                    Text(language == .vi ? "Kết quả chưa đúng, thử lại nhé." : "Incorrect answer, try again.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button {
                    if Int(answerText.trimmingCharacters(in: .whitespaces)) == a * b {
                        onUnlock()
                    } else {
                        failed = true
                        answerText = ""
                    }
                } label: {
                    Text(language == .vi ? "Mở khóa" : "Unlock")
                        .font(.headline)
                        .frame(maxWidth: 220)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)

                Spacer()
            }
            .padding(24)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language == .vi ? "Đóng" : "Close") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Parental Dashboard

private struct ParentalDashboardSheet: View {
    @ObservedObject var store: KidTubeStore
    @Environment(\.dismiss) private var dismiss

    @State private var searchKeyword = ""
    @State private var selectedPresetCategory = "All"
    @State private var isResolving = false

    @State private var customChannelInput = ""
    @State private var customChannelName = ""
    @State private var customChannelCategory = "Science"

    @State private var manualVideoInput = ""
    @State private var manualVideoTitle = ""
    @State private var manualVideoChannelId: String = ""

    private var filteredPresets: [ChannelPreset] {
        let q = searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return CuratedChannelCatalog.presets.filter { p in
            let catOk = selectedPresetCategory == "All" || p.category == selectedPresetCategory
            let qOk = q.isEmpty || p.name.lowercased().contains(q) || p.category.lowercased().contains(q) || p.keywords.contains(q)
            return catOk && qOk
        }
    }

    var body: some View {
        NavigationView {
            Form {
                Section(store.language == .vi ? "Giao diện & Hiệu năng" : "Appearance & Performance") {
                    Picker(store.language == .vi ? "Chế độ sáng/tối" : "Theme mode", selection: Binding(
                        get: { store.themeMode },
                        set: { store.setThemeMode($0) }
                    )) {
                        ForEach(AppThemeMode.allCases, id: \.self) { mode in
                            Text(mode.label(lang: store.language)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text(store.language == .vi ? "Số video đã xem hôm nay" : "Videos watched today")
                        Spacer()
                        Text("\(store.watchedCountToday)")
                            .font(.headline)
                    }

                    Button(store.language == .vi ? "Xả bộ nhớ đệm ảnh (giải phóng RAM)" : "Clear Thumbnail Cache") {
                        DownsampledImageCache.shared.clearCache()
                        store.showToast(store.language == .vi ? "Đã dọn bộ nhớ đệm ảnh." : "Thumbnail cache cleared.", isError: false)
                    }
                }

                Section(store.language == .vi ? "Tìm & Duyệt kênh gợi ý" : "Find & Approve Channels") {
                    TextField(
                        store.language == .vi ? "Tìm tên kênh hoặc chủ đề (English, Math, Science...)" : "Search channel name or topic...",
                        text: $searchKeyword
                    )
                    .textInputAutocapitalization(.never)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(["All", "English", "Math", "Science", "Logic"], id: \.self) { cat in
                                let active = selectedPresetCategory == cat
                                Button {
                                    selectedPresetCategory = cat
                                } label: {
                                    Text(cat)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(active ? Color.red : Color(uiColor: .secondarySystemFill))
                                        .foregroundStyle(active ? Color.white : Color.primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    ForEach(filteredPresets) { preset in
                        let alreadyApproved = store.channels.contains { $0.id == preset.channelId }
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.name).font(.subheadline.weight(.semibold))
                                Text("\(preset.category) • \(preset.ageRange)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                store.addChannelFromPreset(preset)
                            } label: {
                                Text(
                                    alreadyApproved
                                        ? (store.language == .vi ? "Đồng bộ lại" : "Re-sync")
                                        : (store.language == .vi ? "+ Duyệt" : "+ Approve")
                                )
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.red.opacity(0.14))
                                .foregroundStyle(Color.red)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                Section(store.language == .vi ? "Thêm kênh bằng Link / @handle / UC..." : "Add Channel by URL / @handle / UC...") {
                    TextField(
                        store.language == .vi ? "VD: https://www.youtube.com/@SciShowKids hoặc UC..." : "e.g. https://www.youtube.com/@SciShowKids or UC...",
                        text: $customChannelInput
                    )
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    TextField(store.language == .vi ? "Tên kênh hiển thị" : "Display channel name", text: $customChannelName)
                    TextField(store.language == .vi ? "Chủ đề (Science, Math, English...)" : "Category", text: $customChannelCategory)

                    Button {
                        resolveAndAddChannel()
                    } label: {
                        if isResolving {
                            ProgressView()
                        } else {
                            Text(store.language == .vi ? "Dò mã & Duyệt kênh" : "Resolve & Approve Channel")
                        }
                    }
                    .disabled(isResolving || customChannelInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                Section(store.language == .vi ? "Thêm nhanh 1 video vào kênh đã duyệt" : "Add Single Video to Approved Channel") {
                    TextField(
                        store.language == .vi ? "Link hoặc ID video YouTube (11 ký tự)" : "YouTube video URL or 11-char ID",
                        text: $manualVideoInput
                    )
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    TextField(store.language == .vi ? "Tiêu đề video" : "Video title", text: $manualVideoTitle)

                    if !store.channels.isEmpty {
                        Picker(store.language == .vi ? "Thuộc kênh" : "Channel", selection: $manualVideoChannelId) {
                            ForEach(store.channels) { ch in
                                Text(ch.name).tag(ch.id)
                            }
                        }
                    }

                    Button(store.language == .vi ? "Thêm video" : "Add Video") {
                        let chosenId = manualVideoChannelId.isEmpty ? store.channels.first?.id : manualVideoChannelId
                        store.addManualVideo(urlOrId: manualVideoInput, title: manualVideoTitle, channelId: chosenId)
                        manualVideoInput = ""
                        manualVideoTitle = ""
                    }
                    .disabled(store.channels.isEmpty || manualVideoInput.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                Section(store.language == .vi ? "Kênh đang được phép xem (\(store.channels.count))" : "Approved Channels (\(store.channels.count))") {
                    ForEach(store.channels) { ch in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ch.name).font(.subheadline.weight(.semibold))
                                Text("\(ch.category) • \(ch.id)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                store.syncSingleChannel(ch)
                            } label: {
                                Image(systemName: "arrow.clockwise")
                            }
                            .buttonStyle(.borderless)

                            Button(role: .destructive) {
                                store.removeChannel(ch)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
            .navigationTitle(store.language == .vi ? "Bảng điều khiển Phụ huynh" : "Parental Controls")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.language == .vi ? "Xong" : "Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                if manualVideoChannelId.isEmpty {
                    manualVideoChannelId = store.channels.first?.id ?? ""
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func resolveAndAddChannel() {
        let raw = customChannelInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }

        Task {
            isResolving = true
            defer { isResolving = false }
            do {
                let channelId = try await YouTubeSyncService.resolveChannelID(from: raw)
                let displayName = customChannelName.trimmingCharacters(in: .whitespacesAndNewlines)
                store.addChannel(
                    channelId: channelId,
                    name: displayName.isEmpty ? channelId : displayName,
                    handleOrUrl: raw,
                    category: customChannelCategory
                )
                customChannelInput = ""
                customChannelName = ""
            } catch {
                store.showToast(error.localizedDescription, isError: true)
            }
        }
    }
}

// MARK: - App Entry Point

@main
struct KidTubeSafeApp: App {
    @StateObject private var store = KidTubeStore()

    var body: some Scene {
        WindowGroup {
            KidTubeMainView(store: store)
        }
    }
}
