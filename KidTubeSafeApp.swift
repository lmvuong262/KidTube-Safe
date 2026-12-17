import SwiftUI
import WebKit
import ImageIO
import UniformTypeIdentifiers

// MARK: - Models

enum AppThemeMode: String, Codable, CaseIterable {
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

enum AppLanguage: String, Codable, CaseIterable {
    case vi
    case en
}

struct ApprovedChannel: Identifiable, Codable, Equatable {
    let id: String // YouTube Channel ID (UC...) or normalized handle key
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

struct KidVideoItem: Identifiable, Codable, Equatable {
    let id: String // 11-char YouTube Video ID
    let channelId: String
    var channelName: String
    var title: String
    var category: String
    var durationText: String
    var publishedText: String

    var thumbnailURL: URL? {
        URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg")
    }

    var embedURL: URL? {
        URL(string: "https://www.youtube-nocookie.com/embed/\(id)?autoplay=1&playsinline=1&rel=0&modestbranding=1")
    }
}

struct ChannelPreset: Identifiable {
    let id: String
    let channelId: String
    let name: String
    let handleOrUrl: String
    let category: String
    let ageRange: String
    let avatarHex: String
    let keywords: String
}

struct PersistedStoreData: Codable {
    var channels: [ApprovedChannel]
    var videos: [KidVideoItem]
    var themeMode: AppThemeMode
    var language: AppLanguage
    var watchedCountToday: Int
    var watchedDateStamp: String
    var dailyLimitMinutes: Int
}

// MARK: - Security & Input Helpers

enum YouTubeValidator {
    private static let allowedVideoChars = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")
    private static let allowedChannelChars = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")

    static func isValidVideoID(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 11 else { return false }
        return trimmed.unicodeScalars.allSatisfy { allowedVideoChars.contains($0) }
    }

    static func isValidChannelID(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("UC"), trimmed.count >= 20, trimmed.count <= 32 else { return false }
        return trimmed.unicodeScalars.allSatisfy { allowedChannelChars.contains($0) }
    }

    static func extractVideoID(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if isValidVideoID(trimmed) { return trimmed }

        guard let url = URL(string: trimmed), let host = url.host?.lowercased() else { return nil }
        let isYT = host.contains("youtube.com") || host.contains("youtu.be") || host.contains("youtube-nocookie.com")
        guard isYT else { return nil }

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

// MARK: - Memory-Safe Downsampled Image Cache (iPad Air 2 / 2GB RAM)

final class DownsampledImageCache {
    static let shared = DownsampledImageCache()

    private let cache = NSCache<NSURL, UIImage>()
    private var inFlightTasks: [NSURL: URLSessionDataTask] = [:]
    private let lock = NSLock()
    private let session: URLSession

    private init() {
        cache.countLimit = 80
        cache.totalCostLimit = 22 * 1024 * 1024 // ~22MB cap for 2GB RAM devices

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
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
        lock.lock()
        cache.removeAllObjects()
        inFlightTasks.values.forEach { $0.cancel() }
        inFlightTasks.removeAll()
        lock.unlock()
    }

    func cachedImage(for url: URL) -> UIImage? {
        lock.lock()
        defer { lock.unlock() }
        return cache.object(forKey: url as NSURL)
    }

    func loadImage(from url: URL, maxPixelSize: CGFloat = 480, completion: @escaping (UIImage?) -> Void) -> URLSessionDataTask? {
        let key = url as NSURL
        if let existing = cachedImage(for: url) {
            completion(existing)
            return nil
        }

        let task = session.dataTask(with: url) { [weak self] data, response, error in
            defer {
                self?.lock.lock()
                self?.inFlightTasks.removeValue(forKey: key)
                self?.lock.unlock()
            }

            guard error == nil,
                  let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let data = data, !data.isEmpty,
                  let image = Self.downsample(data: data, maxPixelSize: maxPixelSize) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            let cost = Int(image.size.width * image.size.height * 4)
            self?.lock.lock()
            self?.cache.setObject(image, forKey: key, cost: cost)
            self?.lock.unlock()

            DispatchQueue.main.async { completion(image) }
        }

        lock.lock()
        inFlightTasks[key] = task
        lock.unlock()
        task.resume()
        return task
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
    @State private var task: URLSessionDataTask?

    var body: some View {
        ZStack {
            Color(.secondarySystemFill)
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.secondary)
            }
        }
        .clipped()
        .onAppear {
            loadIfNeeded()
        }
        .onDisappear {
            task?.cancel()
            task = nil
        }
    }

    private func loadIfNeeded() {
        guard let url = url else { return }
        if let cached = DownsampledImageCache.shared.cachedImage(for: url) {
            image = cached
            return
        }
        task = DownsampledImageCache.shared.loadImage(from: url, maxPixelSize: 480) { loaded in
            self.image = loaded
        }
    }
}

// MARK: - YouTube RSS & Channel Lookup Service (No API Key Needed)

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

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        currentElement = elementName
        if elementName == "entry" {
            inEntry = true
            currentVideoId = ""
            currentTitle = ""
            currentPublished = ""
        } else if inEntry && elementName == "yt:videoId" {
            currentVideoId = ""
        } else if inEntry && elementName == "title" {
            currentTitle = ""
        } else if inEntry && elementName == "published" {
            currentPublished = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard inEntry else { return }
        switch currentElement {
        case "yt:videoId":
            currentVideoId += string
        case "title":
            currentTitle += string
        case "published":
            currentPublished += string
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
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
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 25
        return URLSession(configuration: cfg)
    }()

    static func resolveChannelID(from input: String, completion: @escaping (Result<(channelId: String, suggestedTitle: String?), Error>) -> Void) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let directID = YouTubeValidator.extractChannelID(from: trimmed) {
            completion(.success((directID, nil)))
            return
        }

        var targetURL: URL?
        if let url = URL(string: trimmed), let scheme = url.scheme, (scheme == "http" || scheme == "https") {
            targetURL = url
        } else if trimmed.hasPrefix("@") {
            let handle = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trimmed
            targetURL = URL(string: "https://www.youtube.com/\(handle)")
        } else {
            let query = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
            targetURL = URL(string: "https://www.youtube.com/results?search_query=\(query)&sp=EgIQAg%253D%253D")
        }

        guard let finalURL = targetURL else {
            completion(.failure(NSError(domain: "KidTubeSync", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid channel URL or name."])))
            return
        }

        var req = URLRequest(url: finalURL)
        req.setValue("Mozilla/5.0 (iPad; CPU OS 15_8 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")

        session.dataTask(with: req) { data, _, error in
            if let error = error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data = data, let html = String(data: data, encoding: .utf8) else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "KidTubeSync", code: -2, userInfo: [NSLocalizedDescriptionKey: "Could not read channel page."])))
                }
                return
            }

            let patterns = [
                #""channelId":"(UC[a-zA-Z0-9_-]{18,30})""#,
                #""externalId":"(UC[a-zA-Z0-9_-]{18,30})""#,
                #"youtube\.com/channel/(UC[a-zA-Z0-9_-]{18,30})"#
            ]

            for pattern in patterns {
                if let regex = try? NSRegularExpression(pattern: pattern),
                   let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                   let r1 = Range(match.range(at: 1), in: html) {
                    let cid = String(html[r1])
                    if YouTubeValidator.isValidChannelID(cid) {
                        DispatchQueue.main.async { completion(.success((cid, nil))) }
                        return
                    }
                }
            }

            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "KidTubeSync", code: -3, userInfo: [NSLocalizedDescriptionKey: "Channel ID (UC...) not found."])))
            }
        }.resume()
    }

    static func fetchLatestVideos(for channel: ApprovedChannel, limit: Int = 15, completion: @escaping (Result<[KidVideoItem], Error>) -> Void) {
        guard let rssURL = channel.rssURL else {
            completion(.failure(NSError(domain: "KidTubeSync", code: -4, userInfo: [NSLocalizedDescriptionKey: "Invalid RSS URL."])))
            return
        }

        session.dataTask(with: rssURL) { data, _, error in
            if let error = error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data = data else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "KidTubeSync", code: -5, userInfo: [NSLocalizedDescriptionKey: "Empty RSS response."])))
                }
                return
            }

            let parsed = YouTubeRSSParser().parse(data: data).prefix(limit)
            let items = parsed.map { entry in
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
            DispatchQueue.main.async { completion(.success(items)) }
        }.resume()
    }
}

// MARK: - Curated Presets

enum CuratedChannelCatalog {
    static let presets: [ChannelPreset] = [
        ChannelPreset(id: "p1", channelId: "UCbCmjCuTUZos6Inko4u57UQ", name: "Cocomelon - Nursery Rhymes", handleOrUrl: "https://www.youtube.com/@CoComelon", category: "English", ageRange: "2–5", avatarHex: "FF4D4D", keywords: "english songs nursery rhymes baby"),
        ChannelPreset(id: "p2", channelId: "UCcdwL9DuA2hScLY1X6_5_6Q", name: "Numberblocks", handleOrUrl: "https://www.youtube.com/@Numberblocks", category: "Math", ageRange: "3–7", avatarHex: "2563EB", keywords: "math counting numbers addition"),
        ChannelPreset(id: "p3", channelId: "UC_39X2m4vP22g76G0Y4_11Q", name: "Alphablocks", handleOrUrl: "https://www.youtube.com/@officialalphablocks", category: "English", ageRange: "3–7", avatarHex: "16A34A", keywords: "english phonics reading letters"),
        ChannelPreset(id: "p4", channelId: "UCZYTClx2T1of7BRZ86-8fow", name: "SciShow Kids", handleOrUrl: "https://www.youtube.com/@SciShowKids", category: "Science", ageRange: "4–9", avatarHex: "0D9488", keywords: "science experiments why nature"),
        ChannelPreset(id: "p5", channelId: "UCsooa4yRKGN_zEE8iknghZA", name: "TED-Ed", handleOrUrl: "https://www.youtube.com/@TEDEd", category: "Logic", ageRange: "8–14", avatarHex: "DC2626", keywords: "logic riddles critical thinking science"),
        ChannelPreset(id: "p6", channelId: "UCX6b17PVsYBQ0ip5gyeme-Q", name: "CrashCourse", handleOrUrl: "https://www.youtube.com/@crashcourse", category: "Science", ageRange: "9–15", avatarHex: "7C3AED", keywords: "science history biology stem"),
        ChannelPreset(id: "p7", channelId: "UC7_gcs09iThXybpVGJHZ_7g", name: "PBS Space Time", handleOrUrl: "https://www.youtube.com/@pbsspacetime", category: "Science", ageRange: "10+", avatarHex: "1E293B", keywords: "space astronomy physics cosmos"),
        ChannelPreset(id: "p8", channelId: "UCYO_jab_esuFRV4b17AJtAw", name: "3Blue1Brown", handleOrUrl: "https://www.youtube.com/@3blue1brown", category: "Math", ageRange: "10+", avatarHex: "D97706", keywords: "math visual geometry calculus")
    ]

    static let starterChannels: [ApprovedChannel] = [
        ApprovedChannel(id: "UCZYTClx2T1of7BRZ86-8fow", name: "SciShow Kids", handleOrUrl: "https://www.youtube.com/@SciShowKids", category: "Science", avatarColorHex: "0D9488", ageRange: "4–9", lastSyncedAt: nil),
        ApprovedChannel(id: "UCsooa4yRKGN_zEE8iknghZA", name: "TED-Ed", handleOrUrl: "https://www.youtube.com/@TEDEd", category: "Logic", avatarColorHex: "DC2626", ageRange: "8–14", lastSyncedAt: nil),
        ApprovedChannel(id: "UCcdwL9DuA2hScLY1X6_5_6Q", name: "Numberblocks", handleOrUrl: "https://www.youtube.com/@Numberblocks", category: "Math", avatarColorHex: "2563EB", ageRange: "3–7", lastSyncedAt: nil)
    ]

    static let starterVideos: [KidVideoItem] = [
        KidVideoItem(id: "1Q_4HXewiS0", channelId: "UCZYTClx2T1of7BRZ86-8fow", channelName: "SciShow Kids", title: "4 Amazing Science Experiments for a Day Inside", category: "Science", durationText: "17:09", publishedText: "2020-12-28"),
        KidVideoItem(id: "7yDmGnA8Hw0", channelId: "UCsooa4yRKGN_zEE8iknghZA", channelName: "TED-Ed", title: "Can you solve the bridge riddle?", category: "Logic", durationText: "03:50", publishedText: "2015-09-01"),
        KidVideoItem(id: "G0Di8DP9f8w", channelId: "UCcdwL9DuA2hScLY1X6_5_6Q", channelName: "Numberblocks", title: "Addition! | Level 1", category: "Math", durationText: "53:38", publishedText: "2023-04-23")
    ]
}

// MARK: - Store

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
    @Published var dailyLimitMinutes: Int = 60
    @Published var isSyncing: Bool = false
    @Published var toastMessage: String? = nil
    @Published var toastIsError: Bool = false

    // Fixed: initialized to empty string; set inside init() without referencing `Self` in property initializer
    private var watchedDateStamp: String = ""
    private var toastDismissTask: Task<Void, Never>?

    private let storeFileURL: URL

    init() {
        let fm = FileManager.default
        let baseDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        let appDir = baseDir.appendingPathComponent("KidTubeSafe", isDirectory: true)
        try? fm.createDirectory(at: appDir, withIntermediateDirectories: true)
        self.storeFileURL = appDir.appendingPathComponent("kidtube_store_v1.json")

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
        let allowedChannelIDs = Set(channels.map { $0.id })
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return videos.filter { vid in
            guard allowedChannelIDs.contains(vid.channelId) else { return false }
            if let chId = selectedChannelId, vid.channelId != chId { return false }
            if selectedCategory != "All", vid.category.caseInsensitiveCompare(selectedCategory) != .orderedSame { return false }
            if !q.isEmpty {
                let hitTitle = vid.title.lowercased().contains(q)
                let hitChannel = vid.channelName.lowercased().contains(q)
                let hitCat = vid.category.lowercased().contains(q)
                return hitTitle || hitChannel || hitCat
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

    func addChannel(channelId: String, name: String, handleOrUrl: String, category: String, ageRange: String = "3–10", avatarColorHex: String = "FF0000") {
        let cleanID = channelId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard YouTubeValidator.isValidChannelID(cleanID) else {
            showToast(language == .vi ? "Mã kênh phải bắt đầu bằng UC..." : "Channel ID must start with UC...", isError: true)
            return
        }

        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? cleanID : name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCat = category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Science" : category.trimmingCharacters(in: .whitespacesAndNewlines)

        if let idx = channels.firstIndex(where: { $0.id == cleanID }) {
            channels[idx].name = cleanName
            channels[idx].category = cleanCat
            channels[idx].ageRange = ageRange
            saveToDisk()
            syncSingleChannel(channels[idx])
            return
        }

        let newChannel = ApprovedChannel(
            id: cleanID,
            name: cleanName,
            handleOrUrl: handleOrUrl.trimmingCharacters(in: .whitespacesAndNewlines),
            category: cleanCat,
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
        if selectedChannelId == channel.id {
            selectedChannelId = nil
        }
        if activeVideo?.channelId == channel.id {
            activeVideo = nil
        }
        saveToDisk()
        showToast(language == .vi ? "Đã gỡ kênh \(channel.name)" : "Removed \(channel.name)", isError: false)
    }

    func addManualVideo(urlOrId: String, title: String, category: String, channelId: String?) {
        guard let vid = YouTubeValidator.extractVideoID(from: urlOrId) else {
            showToast(language == .vi ? "Link hoặc mã video YouTube không hợp lệ." : "Invalid YouTube video URL or ID.", isError: true)
            return
        }

        let targetChannel = channels.first(where: { $0.id == channelId }) ?? channels.first
        guard let ch = targetChannel else {
            showToast(language == .vi ? "Hãy duyệt ít nhất 1 kênh trước." : "Approve at least one channel first.", isError: true)
            return
        }

        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? (language == .vi ? "Video duyệt (\(ch.name))" : "Approved Video (\(ch.name))") : cleanTitle

        let item = KidVideoItem(
            id: vid,
            channelId: ch.id,
            channelName: ch.name,
            title: finalTitle,
            category: category.isEmpty ? ch.category : category,
            durationText: "HD",
            publishedText: KidTubeStore.todayStamp()
        )

        videos.removeAll { $0.id == vid }
        videos.insert(item, at: 0)
        saveToDisk()
        showToast(language == .vi ? "Đã thêm video vào danh sách duyệt." : "Added video to approved list.", isError: false)
    }

    func syncSingleChannel(_ channel: ApprovedChannel) {
        isSyncing = true
        YouTubeSyncService.fetchLatestVideos(for: channel, limit: 15) { [weak self] result in
            guard let self = self else { return }
            self.isSyncing = false
            switch result {
            case .success(let fetched):
                self.mergeVideos(fetched, forChannelId: channel.id)
                if let idx = self.channels.firstIndex(where: { $0.id == channel.id }) {
                    self.channels[idx].lastSyncedAt = Date()
                }
                self.saveToDisk()
                self.showToast(
                    self.language == .vi
                        ? "Đã cập nhật \(fetched.count) video từ \(channel.name)"
                        : "Synced \(fetched.count) videos from \(channel.name)",
                    isError: false
                )
            case .failure:
                self.showToast(
                    self.language == .vi
                        ? "Đã lưu kênh \(channel.name) (chưa tải được RSS ngay)"
                        : "Saved \(channel.name) (RSS sync pending)",
                    isError: false
                )
            }
        }
    }

    func syncAllChannels() {
        guard !channels.isEmpty else { return }
        isSyncing = true
        let group = DispatchGroup()
        var totalAdded = 0
        let lock = NSLock()

        for ch in channels {
            group.enter()
            YouTubeSyncService.fetchLatestVideos(for: ch, limit: 15) { [weak self] result in
                defer { group.leave() }
                guard let self = self else { return }
                if case .success(let fetched) = result {
                    DispatchQueue.main.async {
                        self.mergeVideos(fetched, forChannelId: ch.id)
                        if let idx = self.channels.firstIndex(where: { $0.id == ch.id }) {
                            self.channels[idx].lastSyncedAt = Date()
                        }
                    }
                    lock.lock()
                    totalAdded += fetched.count
                    lock.unlock()
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            guard let self = self else { return }
            self.isSyncing = false
            self.saveToDisk()
            self.showToast(
                self.language == .vi
                    ? "Đã đồng bộ \(totalAdded) video mới"
                    : "Synced \(totalAdded) videos",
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

        let combinedForChannel = Array((incoming + keptOld).prefix(25))
        videos = combinedForChannel + otherChannelVideos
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
        toastDismissTask = Task { @MainActor in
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
            self.dailyLimitMinutes = decoded.dailyLimitMinutes > 0 ? decoded.dailyLimitMinutes : 60
            return
        }

        self.channels = CuratedChannelCatalog.starterChannels
        self.videos = CuratedChannelCatalog.starterVideos
        self.themeMode = .system
        self.language = .vi
        self.watchedCountToday = 0
        self.watchedDateStamp = KidTubeStore.todayStamp()
        self.dailyLimitMinutes = 60
        saveToDisk()
    }

    func saveToDisk() {
        let payload = PersistedStoreData(
            channels: channels,
            videos: videos,
            themeMode: themeMode,
            language: language,
            watchedCountToday: watchedCountToday,
            watchedDateStamp: watchedDateStamp,
            dailyLimitMinutes: dailyLimitMinutes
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
        config.mediaTypesRequiringUserActionForPlayback = []

        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.backgroundColor = .black
        webView.isOpaque = false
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
              <iframe src="https://www.youtube-nocookie.com/embed/\(videoId)?autoplay=1&playsinline=1&rel=0&modestbranding=1&iv_load_policy=3"
                      allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
                      allowfullscreen></iframe>
            </body>
            </html>
            """
            webView.loadHTMLString(html, baseURL: URL(string: "https://www.youtube-nocookie.com"))
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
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

            let isSafeEmbed = (scheme == "https") &&
                (host == "www.youtube-nocookie.com" || host == "youtube-nocookie.com" || host == "www.youtube.com") &&
                path.hasPrefix("/embed/")

            decisionHandler(isSafeEmbed ? .allow : .cancel)
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            // Block popups / new windows completely
            return nil
        }
    }
}

// MARK: - Views

struct ColorHex {
    static func color(from hex: String) -> Color {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}

struct KidTubeMainView: View {
    @ObservedObject var store: KidTubeStore
    @State private var showGate = false
    @State private var showDashboard = false

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: 270, maximum: 420), spacing: 18)]
    }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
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
                    .background(store.toastIsError ? Color.red.opacity(0.92) : Color(.label).opacity(0.9))
                    .foregroundStyle(store.toastIsError ? Color.white : Color(.systemBackground))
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
        HStack(spacing: 12) {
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
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(Capsule())

            Button {
                store.syncAllChannels()
            } label: {
                if store.isSyncing {
                    ProgressView()
                        .frame(width: 34, height: 34)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 34, height: 34)
                }
            }
            .buttonStyle(.plain)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(Circle())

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
                .background(Color(.secondarySystemGroupedBackground))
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
                    .background(Color(.secondarySystemGroupedBackground))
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
        .background(Color(.systemBackground))
    }

    private var channelStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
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
        .background(Color(.systemBackground))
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
                            .background(active ? Color.primary : Color(.secondarySystemGroupedBackground))
                            .foregroundStyle(active ? Color(.systemBackground) : Color.primary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .background(Color(.systemBackground))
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
            .background(isSelected ? Color.red.opacity(0.15) : Color(.secondarySystemGroupedBackground))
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
