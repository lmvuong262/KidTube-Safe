// ============================================================================
// KidTube Safe — Ứng dụng xem YouTube an toàn cho trẻ em (Swift thuần)
// ============================================================================
// Tối ưu đặc biệt cho: iPad Air 2 (chip A8X, 2GB RAM, iPadOS 15.0+) và các dòng iPad mới.
//
// TÍNH NĂNG CHÍNH:
// 1. 100% giao diện SwiftUI gốc mượt mà 60fps, hỗ trợ Light/Dark mode & Tiếng Việt/Anh.
// 2. Chỉ hiển thị video thuộc các kênh YouTube do phụ huynh đăng ký.
// 3. Tự động đồng bộ video mới từ YouTube RSS (không cần API key) & tự tìm mã UC...
//    khi phụ huynh dán link @handle (ví dụ: https://www.youtube.com/@natgeokids).
// 4. Trình phát WKWebView đơn thể (chỉ tạo khi xem và giải phóng RAM ngay khi đóng),
//    khóa cứng điều hướng để bé không thể bấm thoát sang trang YouTube bên ngoài.
// 5. Cổng Phụ Huynh bảo vệ bằng phép tính người lớn, lưu trữ dữ liệu JSON bền vững
//    trong bộ nhớ cục bộ của iPad.
//
// HƯỚNG DẪN TẠO FILE .IPA BẰNG XCODE (TRÊN MACOS):
// 1. Mở Xcode -> File -> New -> Project -> iOS -> App.
//    - Product Name: KidTubeSafe
//    - Interface: SwiftUI | Language: Swift
// 2. Ở mục Target -> General -> Minimum Deployments: chọn "iOS 15.0", chọn hỗ trợ "iPad".
// 3. Xóa file ContentView.swift mặc định và thay toàn bộ nội dung file KidTubeSafeApp.swift
//    bằng mã nguồn này.
// 4. Chọn Signing & Capabilities -> chọn Apple ID (Personal Team) hoặc tài khoản Developer.
// 5. Cắm iPad Air 2 và bấm Run (Cmd + R) để cài trực tiếp, HOẶC chọn:
//    Product -> Archive -> Distribute App -> Ad Hoc / Development để xuất ra file .ipa.
// ============================================================================

import SwiftUI
import WebKit
import Foundation
import ImageIO
// ============================================================================
// MARK: - APP ENTRY POINT
// ============================================================================

@main
struct KidTubeSafeApp: App {
    @StateObject private var store = KidTubeStore()

    var body: some Scene {
        WindowGroup {
            MainKidTubeView()
                .environmentObject(store)
                .preferredColorScheme(store.themeMode.preferredColorScheme)
        }
    }
}

// ============================================================================
// MARK: - DATA MODELS & LOCALIZATION
// ============================================================================

enum AppLanguage: String, Codable, CaseIterable {
    case vi
    case en
}

/// Chế độ hiển thị giao diện: Tự động theo hệ thống iPadOS, Sáng hoặc Tối.
enum AppThemeMode: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    /// Trả về `nil` khi chọn `.system` để SwiftUI tự theo giao diện hệ thống iPadOS.
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var sfSymbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var nextMode: AppThemeMode {
        switch self {
        case .system: return .light
        case .light: return .dark
        case .dark: return .system
        }
    }

    func title(lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.system, .vi): return "Tự động"
        case (.light, .vi): return "Sáng"
        case (.dark, .vi): return "Tối"
        case (.system, .en): return "Auto"
        case (.light, .en): return "Light"
        case (.dark, .en): return "Dark"
        }
    }

    func fullDescription(lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.system, .vi): return "Tự động theo hệ thống"
        case (.light, .vi): return "Chế độ Sáng"
        case (.dark, .vi): return "Chế độ Tối"
        case (.system, .en): return "Auto (System)"
        case (.light, .en): return "Light Mode"
        case (.dark, .en): return "Dark Mode"
        }
    }
}

enum ChannelCategory: String, Codable, CaseIterable, Identifiable {
    case english
    case science
    case math
    case logic
    case music

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .english: return "🇬🇧"
        case .science: return "🔬"
        case .math: return "🔢"
        case .logic: return "🧠"
        case .music: return "🎵"
        }
    }

    func title(lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.english, .vi): return "Tiếng Anh"
        case (.science, .vi): return "Khoa học"
        case (.math, .vi): return "Toán học"
        case (.logic, .vi): return "Tư duy & Đố vui"
        case (.music, .vi): return "Nhạc tiếng Anh"
        case (.english, .en): return "English"
        case (.science, .en): return "Science"
        case (.math, .en): return "Math"
        case (.logic, .en): return "Logic & Riddles"
        case (.music, .en): return "Kids Songs"
        }
    }
}

struct ApprovedChannel: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var rawInput: String
    var handle: String?
    /// Mã kênh YouTube chuẩn bắt đầu bằng "UC..." dùng để đồng bộ RSS tự động.
    var youtubeChannelID: String?
    var category: ChannelCategory
    var accentHex: String
    var note: String? = nil
}

struct ApprovedVideo: Identifiable, Codable, Equatable {
    let id: String
    let channelID: String
    var title: String
    var youtubeVideoID: String
    var publishedDate: String
    var isManual: Bool

    var thumbnailURL: URL? {
        URL(string: "https://i.ytimg.com/vi/\(youtubeVideoID)/hqdefault.jpg")
    }
}

struct PersistedDatabase: Codable {
    var language: AppLanguage
    var themeMode: AppThemeMode?
    var isDarkMode: Bool?
    var watchedTodayCount: Int
    var watchedDateStamp: String
    var channels: [ApprovedChannel]
    var videos: [ApprovedVideo]
}

struct MathChallenge {
    let question: String
    let answer: Int

    static func generate() -> MathChallenge {
        if Bool.random() {
            let a = Int.random(in: 4...9)
            let b = Int.random(in: 3...8)
            return MathChallenge(question: "\(a) × \(b) = ?", answer: a * b)
        } else {
            let a = Int.random(in: 12...28)
            let b = Int.random(in: 6...17)
            return MathChallenge(question: "\(a) + \(b) = ?", answer: a + b)
        }
    }
}

// ============================================================================
// MARK: - MEMORY-SAFE THUMBNAIL CACHE (OPTIMIZED FOR IPAD AIR 2 2GB RAM)
// ============================================================================

final class ThumbnailCache {
    static let shared = ThumbnailCache()
    private let cache = NSCache<NSString, UIImage>()
    private var memoryWarningObserver: NSObjectProtocol?

    private init() {
        // Giới hạn chặt RAM cho iPad Air 2 (tối đa ~18MB, 60 ảnh thu nhỏ đã downsample)
        cache.countLimit = 60
        cache.totalCostLimit = 18 * 1024 * 1024

        // Tự động giải phóng bộ đệm ảnh khi iPadOS cảnh báo thiếu RAM
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.cache.removeAllObjects()
        }
    }

    deinit {
        if let observer = memoryWarningObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func image(for key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func store(_ image: UIImage, for key: String) {
        let cost = Int(image.size.width * image.size.height * image.scale * 4)
        cache.setObject(image, forKey: key as NSString, cost: cost)
    }

    /// Giải mã và thu gọn kích thước ảnh ngay từ dữ liệu nén (giảm ~60% RAM trên chip A8X).
    static func downsample(imageData: Data, maxPixelSize: CGFloat = 480) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(imageData as CFData, sourceOptions as CFDictionary) else {
            return UIImage(data: imageData)
        }
        let downsampleOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions as CFDictionary) else {
            return UIImage(data: imageData)
        }
        return UIImage(cgImage: cgImage)
    }
}

struct CachedThumbnailView: View {
    let url: URL?
    let fallbackText: String

    @State private var loadedImage: UIImage?
    @State private var loadTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color(UIColor.secondarySystemBackground)

            if let image = loadedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 30))
                        .foregroundColor(Color.red.opacity(0.75))
                    Text(fallbackText)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                }
            }
        }
        .clipped()
        .onAppear {
            loadIfNeeded()
        }
        .onDisappear {
            // Hủy tác vụ tải nếu bé cuộn nhanh qua để tiết kiệm CPU/mạng
            loadTask?.cancel()
            loadTask = nil
        }
    }

    private func loadIfNeeded() {
        guard let url = url, loadedImage == nil, loadTask == nil else { return }
        let key = url.absoluteString
        if let cached = ThumbnailCache.shared.image(for: key) {
            self.loadedImage = cached
            return
        }

        loadTask = Task(priority: .utility) {
            defer { Task { @MainActor in self.loadTask = nil } }
            do {
                var request = URLRequest(url: url)
                request.timeoutInterval = 10
                request.cachePolicy = .returnCacheDataElseLoad
                let (data, response) = try await URLSession.shared.data(for: request)
                guard !Task.isCancelled,
                      let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      let uiImage = ThumbnailCache.downsample(imageData: data, maxPixelSize: 480) else {
                    return
                }
                ThumbnailCache.shared.store(uiImage, for: key)
                await MainActor.run {
                    self.loadedImage = uiImage
                }
            } catch {
                // Giữ giao diện placeholder gọn nhẹ khi mất mạng hoặc bị hủy
            }
        }
    }
}

// ============================================================================
// MARK: - YOUTUBE IDENTIFIER PARSER & NATIVE XML RSS FETCHER
// ============================================================================

struct ParsedChannelInfo {
    let handle: String?
    let youtubeChannelID: String?
}

struct YouTubeRSSResult {
    let feedTitle: String?
    let videos: [ApprovedVideo]
}

struct ChannelSearchResult: Identifiable, Equatable {
    let id: String
    let name: String
    let handle: String?
    let youtubeChannelID: String?
    let description: String
    let suggestedCategory: ChannelCategory
    let accentHex: String
    let isLiveYouTubeResult: Bool
}

enum YouTubeParser {
    /// Danh bạ kênh giáo dục gợi ý sẵn (hoạt động tức thì ngay cả khi mạng chậm hoặc phụ huynh tìm theo chủ đề).
    static let curatedDiscoveryCatalog: [ChannelSearchResult] = [
        ChannelSearchResult(
            id: "cat_khan_kids",
            name: "Khan Academy Kids",
            handle: "@KhanAcademyKids",
            youtubeChannelID: nil,
            description: "2–7 tuổi • Đọc hiểu tiếng Anh, toán tư duy & kỹ năng sống",
            suggestedCategory: .english,
            accentHex: "#0EA5E9",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_pbs_kids",
            name: "PBS KIDS",
            handle: "@PBSKIDS",
            youtubeChannelID: nil,
            description: "3–8 tuổi • Hoạt hình giáo dục chuẩn Mỹ (Wild Kratts, Daniel Tiger)",
            suggestedCategory: .english,
            accentHex: "#16A34A",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_singing_walrus",
            name: "The Singing Walrus",
            handle: "@TheSingingWalrus",
            youtubeChannelID: nil,
            description: "2–7 tuổi • Bài hát tiếng Anh dạy chữ cái, số đếm & ngày tháng",
            suggestedCategory: .music,
            accentHex: "#F97316",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_scratch_garden",
            name: "Scratch Garden",
            handle: "@ScratchGarden",
            youtubeChannelID: nil,
            description: "4–9 tuổi • Toán học, tư duy lập trình cơ bản & khoa học hài hước",
            suggestedCategory: .math,
            accentHex: "#EC4899",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_thedadlab",
            name: "TheDadLab",
            handle: "@TheDadLab",
            youtubeChannelID: "UCc_-hy0u9-oKlNdMKHBudcQ",
            description: "4–10 tuổi • Thí nghiệm khoa học STEM dễ làm tại nhà",
            suggestedCategory: .science,
            accentHex: "#2563EB",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_science_max",
            name: "Science Max",
            handle: "@ScienceMax",
            youtubeChannelID: "UCbprhISv-0ReKPPyhf7-Dtw",
            description: "6–12 tuổi • Khám phá các thí nghiệm vật lý & khoa học vui",
            suggestedCategory: .science,
            accentHex: "#7C3AED",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_smile_learn",
            name: "Smile and Learn - English",
            handle: "@SmileandLearnEnglish",
            youtubeChannelID: nil,
            description: "4–10 tuổi • Khoa học, toán & tiếng Anh minh họa trực quan",
            suggestedCategory: .science,
            accentHex: "#10B981",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_art_hub",
            name: "Art for Kids Hub",
            handle: "@artforkidshub",
            youtubeChannelID: nil,
            description: "4–12 tuổi • Hướng dẫn bé tập vẽ từng bước rèn sự tập trung",
            suggestedCategory: .logic,
            accentHex: "#E11D48",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_storyline",
            name: "Storyline Online",
            handle: "@StorylineOnline",
            youtubeChannelID: nil,
            description: "4–10 tuổi • Nghe kể chuyện sách tranh tiếng Anh giọng chuẩn",
            suggestedCategory: .english,
            accentHex: "#D97706",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_bluey",
            name: "Bluey - Official Channel",
            handle: "@BlueyOfficialChannel",
            youtubeChannelID: nil,
            description: "3–8 tuổi • Hoạt hình gia đình nhẹ nhàng, giáo dục cảm xúc",
            suggestedCategory: .english,
            accentHex: "#3B82F6",
            isLiveYouTubeResult: false
        ),
        ChannelSearchResult(
            id: "cat_vtv7_kids",
            name: "VTV7 KIDS",
            handle: "@VTV7KIDS",
            youtubeChannelID: nil,
            description: "4–11 tuổi • Chương trình giáo dục thiếu nhi tiếng Việt chuẩn",
            suggestedCategory: .logic,
            accentHex: "#DC2626",
            isLiveYouTubeResult: false
        )
    ]

    /// Tìm kiếm trực tiếp tên kênh trên YouTube (bộ lọc Channel `sp=EgIQAg%3D%3D`) và gộp với danh bạ giáo dục.
    /// Không cần YouTube API key và giới hạn tối đa 10 kết quả để tiết kiệm RAM cho iPad Air 2.
    static func searchChannels(query: String, fallbackCategory: ChannelCategory = .english) async -> [ChannelSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return Array(curatedDiscoveryCatalog.prefix(6))
        }

        let lowered = trimmed.lowercased()
        let localMatches = curatedDiscoveryCatalog.filter { item in
            item.name.lowercased().contains(lowered)
                || (item.handle?.lowercased().contains(lowered) ?? false)
                || item.description.lowercased().contains(lowered)
        }

        var liveResults: [ChannelSearchResult] = []

        if let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let url = URL(string: "https://www.youtube.com/results?search_query=\(encoded)&sp=EgIQAg%253D%253D") {
            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            request.setValue(
                "Mozilla/5.0 (iPad; CPU OS 15_8 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 Mobile/15E148 Safari/604.1",
                forHTTPHeaderField: "User-Agent"
            )
            request.setValue("en-US,en;q=0.9,vi;q=0.8", forHTTPHeaderField: "Accept-Language")

            if let (data, response) = try? await URLSession.shared.data(for: request),
               let http = response as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let html = String(data: data, encoding: .utf8) {
                liveResults = parseChannelRenderers(from: html, suggestedCategory: fallbackCategory, limit: 8)
            }
        }

        // Gộp kết quả không trùng mã UC hoặc tên kênh (ưu tiên kết quả trực tiếp có mã UC từ YouTube)
        var merged: [ChannelSearchResult] = []
        var seenKeys = Set<String>()

        for item in liveResults + localMatches {
            let key = (item.youtubeChannelID ?? item.handle ?? item.name).lowercased()
            if !seenKeys.contains(key) {
                seenKeys.insert(key)
                merged.append(item)
            }
        }

        return Array(merged.prefix(12))
    }

    /// Trích xuất gọn nhẹ các khối `channelRenderer` từ JSON nhúng trong trang kết quả YouTube.
    private static func parseChannelRenderers(from html: String, suggestedCategory: ChannelCategory, limit: Int) -> [ChannelSearchResult] {
        let palette = ["#E53935", "#1E88E5", "#43A047", "#FB8C00", "#8E24AA", "#00897B", "#3949AB"]
        let marker = "\"channelRenderer\":{"
        var results: [ChannelSearchResult] = []
        var seenUC = Set<String>()
        var searchStart = html.startIndex

        while results.count < limit,
              let range = html.range(of: marker, range: searchStart..<html.endIndex) {
            let sliceStart = range.upperBound
            let sliceEnd = html.index(sliceStart, offsetBy: 2400, limitedBy: html.endIndex) ?? html.endIndex
            let snippet = String(html[sliceStart..<sliceEnd])
            searchStart = range.upperBound

            guard let ucID = firstRegexGroup(in: snippet, pattern: "\"channelId\":\"(UC[A-Za-z0-9_-]{16,32})\""),
                  !seenUC.contains(ucID) else {
                continue
            }

            let rawTitle = firstRegexGroup(in: snippet, pattern: "\"title\":\\{\"simpleText\":\"([^\"]{1,120})\"")
                ?? firstRegexGroup(in: snippet, pattern: "\"title\":\\{\"runs\":\\[\\{\"text\":\"([^\"]{1,120})\"")
            guard let title = rawTitle?.decodingJSONEscapes(), !title.isEmpty else {
                continue
            }

            let rawHandle = firstRegexGroup(in: snippet, pattern: "\"canonicalBaseUrl\":\"/(@[A-Za-z0-9._-]{2,60})\"")
            let subInfo = firstRegexGroup(in: snippet, pattern: "\"subscriberCountText\":\\{\"simpleText\":\"([^\"]{1,60})\"")
                ?? firstRegexGroup(in: snippet, pattern: "\"videoCountText\":\\{\"simpleText\":\"([^\"]{1,60})\"")

            seenUC.insert(ucID)
            let desc = [rawHandle, subInfo?.decodingJSONEscapes()]
                .compactMap { $0 }
                .joined(separator: " • ")

            results.append(
                ChannelSearchResult(
                    id: "yt_\(ucID)",
                    name: title,
                    handle: rawHandle,
                    youtubeChannelID: ucID,
                    description: desc.isEmpty ? "Kênh tìm trực tiếp từ YouTube" : desc,
                    suggestedCategory: suggestedCategory,
                    accentHex: palette[results.count % palette.count],
                    isLiveYouTubeResult: true
                )
            )
        }

        return results
    }

    private static func firstRegexGroup(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }

    /// Trích xuất @handle và/hoặc mã UC... từ link kênh YouTube hoặc chuỗi nhập vào.
    static func parseChannelIdentifier(_ raw: String) -> ParsedChannelInfo? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }

        var handle: String? = nil
        var ucID: String? = nil

        if let range = cleaned.range(of: "@[A-Za-z0-9._-]{2,60}", options: .regularExpression) {
            handle = String(cleaned[range])
        }

        if let range = cleaned.range(of: "UC[A-Za-z0-9_-]{10,40}", options: .regularExpression) {
            ucID = String(cleaned[range])
        }

        // Nếu người dùng nhập chữ liền không dấu cách, coi như @handle
        if handle == nil && ucID == nil {
            let plainPattern = "^[A-Za-z0-9._-]{2,50}$"
            if cleaned.range(of: plainPattern, options: .regularExpression) != nil {
                handle = "@\(cleaned.replacingOccurrences(of: "@", with: ""))"
            }
        }

        guard handle != nil || ucID != nil else { return nil }
        return ParsedChannelInfo(handle: handle, youtubeChannelID: ucID)
    }

    /// Trích xuất mã video YouTube 11 ký tự từ watch URL, youtu.be, shorts, embed hoặc mã trực tiếp.
    static func extractVideoID(from raw: String) -> String? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }

        let idRegex = "^[A-Za-z0-9_-]{11}$"
        if cleaned.range(of: idRegex, options: .regularExpression) != nil {
            return cleaned
        }

        let markers = ["v=", "youtu.be/", "/embed/", "/shorts/", "/live/"]
        for marker in markers {
            if let range = cleaned.range(of: marker) {
                let tail = cleaned[range.upperBound...]
                let candidate = String(tail.prefix(11))
                if candidate.range(of: idRegex, options: .regularExpression) != nil {
                    return candidate
                }
            }
        }
        return nil
    }

    /// Tự động phân giải mã UC... từ link @handle của YouTube (nếu có mạng).
    static func resolveYouTubeChannelID(fromHandle handle: String) async -> String? {
        let cleanHandle = handle.hasPrefix("@") ? handle : "@\(handle)"
        guard let url = URL(string: "https://www.youtube.com/\(cleanHandle)") else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue(
            "Mozilla/5.0 (iPad; CPU OS 15_8 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let html = String(data: data, encoding: .utf8) else {
                return nil
            }

            let patterns = [
                "\"externalId\":\"(UC[A-Za-z0-9_-]{16,32})\"",
                "\"channelId\":\"(UC[A-Za-z0-9_-]{16,32})\"",
                "youtube\\.com/channel/(UC[A-Za-z0-9_-]{16,32})"
            ]

            for pattern in patterns {
                if let regex = try? NSRegularExpression(pattern: pattern),
                   let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                   match.numberOfRanges > 1,
                   let idRange = Range(match.range(at: 1), in: html) {
                    return String(html[idRange])
                }
            }
        } catch {
            return nil
        }

        return nil
    }

    /// Tải và phân tích nguồn RSS công khai của một kênh YouTube đã duyệt.
    static func fetchRSSVideos(youtubeChannelID: String, internalChannelID: String, limit: Int = 15) async throws -> YouTubeRSSResult {
        guard let url = URL(string: "https://www.youtube.com/feeds/videos.xml?channel_id=\(youtubeChannelID)") else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let delegate = YouTubeRSSXMLDelegate(internalChannelID: internalChannelID, limit: limit)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()

        return YouTubeRSSResult(feedTitle: delegate.feedTitle, videos: delegate.videos)
    }
}

/// Trình đọc XML nguyên bản của Apple (tiêu thụ RAM siêu thấp cho iPad Air 2).
private final class YouTubeRSSXMLDelegate: NSObject, XMLParserDelegate {
    private let internalChannelID: String
    private let limit: Int

    var feedTitle: String?
    var videos: [ApprovedVideo] = []

    private var inEntry = false
    private var currentElement = ""
    private var currentText = ""

    private var entryVideoID = ""
    private var entryTitle = ""
    private var entryPublished = ""

    init(internalChannelID: String, limit: Int) {
        self.internalChannelID = internalChannelID
        self.limit = limit
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        currentElement = elementName
        currentText = ""

        if elementName == "entry" {
            inEntry = true
            entryVideoID = ""
            entryTitle = ""
            entryPublished = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let trimmed = currentText.trimmingCharacters(in: .whitespacesAndNewlines)

        if !inEntry {
            if elementName == "title" && feedTitle == nil && !trimmed.isEmpty {
                feedTitle = trimmed
            }
            return
        }

        switch elementName {
        case "yt:videoId":
            entryVideoID = trimmed
        case "title":
            entryTitle = trimmed
        case "published":
            entryPublished = String(trimmed.prefix(10))
        case "entry":
            inEntry = false
            if videos.count < limit,
               entryVideoID.count == 11,
               !entryTitle.isEmpty {
                let video = ApprovedVideo(
                    id: "vid_\(internalChannelID)_\(entryVideoID)",
                    channelID: internalChannelID,
                    title: entryTitle,
                    youtubeVideoID: entryVideoID,
                    publishedDate: entryPublished.isEmpty ? "Mới" : entryPublished,
                    isManual: false
                )
                videos.append(video)
            }
        default:
            break
        }
    }
}

// ============================================================================
// MARK: - CENTRAL APP STORE (PERSISTENCE + STRICT WHITELIST FILTERING)
// ============================================================================

@MainActor
final class KidTubeStore: ObservableObject {
    @Published var language: AppLanguage = .vi
    @Published var themeMode: AppThemeMode = .system
    @Published var watchedTodayCount: Int = 0
    @Published var channels: [ApprovedChannel] = []
    @Published var videos: [ApprovedVideo] = []

    @Published var selectedChannelID: String? = nil // nil = Tất cả kênh
    @Published var selectedCategory: ChannelCategory? = nil // nil = Mọi chủ đề
    @Published var searchQuery: String = ""
    @Published var activeVideo: ApprovedVideo? = nil

    @Published var isSyncing: Bool = false
    @Published var isSearchingChannels: Bool = false
    @Published var channelSearchResults: [ChannelSearchResult] = YouTubeParser.curatedDiscoveryCatalog
    @Published var toastMessage: String? = nil
    @Published var toastIsError: Bool = false

    private var watchedDateStamp: String = Self.todayStamp()
    private var toastDismissTask: Task<Void, Never>?

    private let accentPalette = ["#E53935", "#1E88E5", "#43A047", "#FB8C00", "#8E24AA", "#00897B"]

    init() {
        loadFromDisk()
        refreshDailyWatchStampIfNeeded()
    }

    // MARK: - Computed Strictly Approved Videos

    /// Chỉ trả về video thuộc các kênh đang nằm trong danh sách phụ huynh duyệt.
    var filteredApprovedVideos: [ApprovedVideo] {
        let approvedMap = Dictionary(uniqueKeysWithValues: channels.map { ($0.id, $0) })
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return videos.filter { video in
            guard let channel = approvedMap[video.channelID] else { return false }

            if let selectedID = selectedChannelID, channel.id != selectedID {
                return false
            }

            if let selectedCat = selectedCategory, channel.category != selectedCat {
                return false
            }

            if !q.isEmpty {
                let matchTitle = video.title.lowercased().contains(q)
                let matchChannel = channel.name.lowercased().contains(q)
                if !matchTitle && !matchChannel { return false }
            }

            return true
        }
    }

    func channel(for video: ApprovedVideo) -> ApprovedChannel? {
        channels.first(where: { $0.id == video.channelID })
    }

    func relatedApprovedVideos(for video: ApprovedVideo) -> [ApprovedVideo] {
        let approvedIDs = Set(channels.map { $0.id })
        let sameChannel = videos.filter {
            approvedIDs.contains($0.channelID) && $0.channelID == video.channelID && $0.id != video.id
        }
        if !sameChannel.isEmpty {
            return Array(sameChannel.prefix(10))
        }
        return Array(videos.filter { approvedIDs.contains($0.channelID) && $0.id != video.id }.prefix(8))
    }

    // MARK: - Playback & Daily Counter

    func playVideo(_ video: ApprovedVideo) {
        // Kiểm tra lại kênh duyệt một lần nữa trước khi phát
        guard channels.contains(where: { $0.id == video.channelID }) else { return }
        refreshDailyWatchStampIfNeeded()
        watchedTodayCount += 1
        activeVideo = video
        saveToDisk()
    }

    func resetWatchCounter() {
        watchedTodayCount = 0
        watchedDateStamp = Self.todayStamp()
        saveToDisk()
        showToast(language == .vi ? "Đã đặt lại số video xem hôm nay." : "Daily watch counter reset.")
    }

    // MARK: - Theme & Language

    func cycleThemeMode() {
        themeMode = themeMode.nextMode
        saveToDisk()
        showToast(
            language == .vi
            ? "Giao diện: \(themeMode.fullDescription(lang: language))"
            : "Appearance: \(themeMode.fullDescription(lang: language))"
        )
    }

    func setThemeMode(_ mode: AppThemeMode) {
        themeMode = mode
        saveToDisk()
    }

    func toggleLanguage() {
        language = (language == .vi) ? .en : .vi
        saveToDisk()
    }

    // MARK: - Parental Actions: Add / Remove / Sync

    func addApprovedChannel(name: String, rawIdentifier: String, category: ChannelCategory) async -> Bool {
        guard let parsed = YouTubeParser.parseChannelIdentifier(rawIdentifier) else {
            showToast(
                language == .vi
                ? "Link kênh, @handle hoặc mã UC... không hợp lệ."
                : "Invalid YouTube channel URL, @handle, or UC channel ID.",
                isError: true
            )
            return false
        }

        isSyncing = true
        defer { isSyncing = false }

        var resolvedUC = parsed.youtubeChannelID
        if resolvedUC == nil, let handle = parsed.handle {
            resolvedUC = await YouTubeParser.resolveYouTubeChannelID(fromHandle: handle)
        }

        let internalID = "ch_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 100...999))"
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let accent = accentPalette[channels.count % accentPalette.count]

        var newChannel = ApprovedChannel(
            id: internalID,
            name: cleanName.isEmpty ? (parsed.handle ?? resolvedUC ?? "YouTube Channel") : cleanName,
            rawInput: rawIdentifier.trimmingCharacters(in: .whitespacesAndNewlines),
            handle: parsed.handle,
            youtubeChannelID: resolvedUC,
            category: category,
            accentHex: accent,
            note: nil
        )

        // Tự động đồng bộ ngay các video mới nhất nếu đã có mã UC...
        var syncedCount = 0
        if let uc = resolvedUC {
            if let rss = try? await YouTubeParser.fetchRSSVideos(youtubeChannelID: uc, internalChannelID: internalID, limit: 15) {
                if cleanName.isEmpty, let feedTitle = rss.feedTitle, !feedTitle.isEmpty {
                    newChannel.name = feedTitle
                }
                videos.insert(contentsOf: rss.videos, at: 0)
                syncedCount = rss.videos.count
            }
        }

        channels.append(newChannel)
        saveToDisk()

        if syncedCount > 0 {
            showToast(
                language == .vi
                ? "Đã thêm \(newChannel.name) & tải \(syncedCount) video!"
                : "Added \(newChannel.name) & synced \(syncedCount) videos!"
            )
        } else {
            showToast(
                language == .vi
                ? "Đã thêm kênh \(newChannel.name). Bạn có thể thêm video thủ công hoặc bấm đồng bộ."
                : "Added \(newChannel.name). You can sync or add videos manually."
            )
        }

        return true
    }

    /// Tìm kiếm kênh YouTube theo tên dành cho phụ huynh.
    func searchChannelsForParent(query: String, preferredCategory: ChannelCategory) async {
        isSearchingChannels = true
        defer { isSearchingChannels = false }
        channelSearchResults = await YouTubeParser.searchChannels(
            query: query,
            fallbackCategory: preferredCategory
        )
    }

    /// Kiểm tra kênh tìm thấy đã có trong danh sách duyệt hay chưa.
    func isAlreadyApproved(_ item: ChannelSearchResult) -> Bool {
        channels.contains { ch in
            if let uc = item.youtubeChannelID, let existingUC = ch.youtubeChannelID, uc == existingUC {
                return true
            }
            if let h = item.handle?.lowercased(), let existingH = ch.handle?.lowercased(), h == existingH {
                return true
            }
            return ch.name.lowercased() == item.name.lowercased()
        }
    }

    /// Duyệt nhanh 1 chạm kênh tìm được & tự tải video mới qua YouTube RSS.
    func approveDiscoveredChannel(_ item: ChannelSearchResult, category: ChannelCategory) async -> Bool {
        if isAlreadyApproved(item) {
            showToast(
                language == .vi ? "Kênh \(item.name) đã có trong danh sách duyệt." : "\(item.name) is already approved."
            )
            return false
        }
        let identifier = item.youtubeChannelID ?? item.handle ?? item.name
        return await addApprovedChannel(
            name: item.name,
            rawIdentifier: identifier,
            category: category
        )
    }

    func removeChannel(_ channel: ApprovedChannel) {
        channels.removeAll { $0.id == channel.id }
        videos.removeAll { $0.channelID == channel.id }
        if selectedChannelID == channel.id {
            selectedChannelID = nil
        }
        if let active = activeVideo, active.channelID == channel.id {
            activeVideo = nil
        }
        saveToDisk()
        showToast(language == .vi ? "Đã xóa kênh \(channel.name)." : "Removed \(channel.name).")
    }

    func addManualVideo(channelID: String, title: String, rawVideoInput: String) -> Bool {
        guard channels.contains(where: { $0.id == channelID }) else {
            showToast(language == .vi ? "Vui lòng chọn kênh đã duyệt." : "Select an approved channel first.", isError: true)
            return false
        }

        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            showToast(language == .vi ? "Vui lòng nhập tên video." : "Please enter a video title.", isError: true)
            return false
        }

        guard let ytID = YouTubeParser.extractVideoID(from: rawVideoInput) else {
            showToast(language == .vi ? "Link hoặc mã video YouTube 11 ký tự không hợp lệ." : "Invalid YouTube video URL or 11-char ID.", isError: true)
            return false
        }

        let video = ApprovedVideo(
            id: "vid_\(Int(Date().timeIntervalSince1970))_\(ytID)",
            channelID: channelID,
            title: cleanTitle,
            youtubeVideoID: ytID,
            publishedDate: Self.todayStamp(),
            isManual: true
        )

        videos.insert(video, at: 0)
        saveToDisk()
        showToast(language == .vi ? "Đã thêm video vào kênh duyệt!" : "Video added to approved channel!")
        return true
    }

    func removeVideo(_ video: ApprovedVideo) {
        videos.removeAll { $0.id == video.id }
        if activeVideo?.id == video.id {
            activeVideo = nil
        }
        saveToDisk()
    }

    func syncSingleChannel(_ channel: ApprovedChannel) async {
        isSyncing = true
        defer { isSyncing = false }

        var ucID = channel.youtubeChannelID
        if ucID == nil, let handle = channel.handle {
            ucID = await YouTubeParser.resolveYouTubeChannelID(fromHandle: handle)
            if let found = ucID, let idx = channels.firstIndex(where: { $0.id == channel.id }) {
                channels[idx].youtubeChannelID = found
            }
        }

        guard let validUC = ucID else {
            showToast(
                language == .vi
                ? "Kênh \(channel.name) chưa có mã UC... để đồng bộ tự động."
                : "\(channel.name) needs a UC... channel ID to auto-sync.",
                isError: true
            )
            return
        }

        do {
            let result = try await YouTubeParser.fetchRSSVideos(youtubeChannelID: validUC, internalChannelID: channel.id, limit: 15)
            var added = 0
            for fetched in result.videos.reversed() {
                let exists = videos.contains(where: {
                    $0.channelID == channel.id && $0.youtubeVideoID == fetched.youtubeVideoID
                })
                if !exists {
                    videos.insert(fetched, at: 0)
                    added += 1
                }
            }
            saveToDisk()
            showToast(
                language == .vi
                ? "Đồng bộ \(channel.name): +\(added) video mới."
                : "Synced \(channel.name): +\(added) new videos."
            )
        } catch {
            showToast(
                language == .vi
                ? "Không thể kết nối YouTube RSS cho \(channel.name)."
                : "Could not reach YouTube RSS for \(channel.name).",
                isError: true
            )
        }
    }

    func syncAllChannels() async {
        guard !channels.isEmpty else { return }
        isSyncing = true
        defer { isSyncing = false }

        var totalAdded = 0
        for idx in channels.indices {
            var ch = channels[idx]
            if ch.youtubeChannelID == nil, let handle = ch.handle {
                if let resolved = await YouTubeParser.resolveYouTubeChannelID(fromHandle: handle) {
                    channels[idx].youtubeChannelID = resolved
                    ch.youtubeChannelID = resolved
                }
            }

            guard let uc = ch.youtubeChannelID else { continue }
            if let result = try? await YouTubeParser.fetchRSSVideos(youtubeChannelID: uc, internalChannelID: ch.id, limit: 12) {
                for fetched in result.videos.reversed() {
                    let exists = videos.contains(where: {
                        $0.channelID == ch.id && $0.youtubeVideoID == fetched.youtubeVideoID
                    })
                    if !exists {
                        videos.insert(fetched, at: 0)
                        totalAdded += 1
                    }
                }
            }
        }

        saveToDisk()
        showToast(
            language == .vi
            ? "Đã đồng bộ tất cả kênh: +\(totalAdded) video mới."
            : "Synced all channels: +\(totalAdded) new videos."
        )
    }

    func restoreSampleData() {
        channels = Self.defaultSampleChannels
        videos = Self.defaultSampleVideos
        selectedChannelID = nil
        selectedCategory = nil
        saveToDisk()
        showToast(language == .vi ? "Đã khôi phục các kênh giáo dục mẫu!" : "Sample educational channels restored!")
    }

    func clearAllData() {
        channels = []
        videos = []
        selectedChannelID = nil
        selectedCategory = nil
        activeVideo = nil
        saveToDisk()
        showToast(language == .vi ? "Đã xóa toàn bộ kênh và video." : "All channels and videos cleared.")
    }

    // MARK: - Toast Notification

    func showToast(_ message: String, isError: Bool = false) {
        toastDismissTask?.cancel()
        toastMessage = message
        toastIsError = isError
        toastDismissTask = Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if !Task.isCancelled {
                self.toastMessage = nil
            }
        }
    }

    // MARK: - Local JSON Persistence

    private var storageURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return dir.appendingPathComponent("kidtube_safe_db_v2.json")
    }

    private func loadFromDisk() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode(PersistedDatabase.self, from: data) else {
            channels = Self.defaultSampleChannels
            videos = Self.defaultSampleVideos
            saveToDisk()
            return
        }
        language = decoded.language
        if let savedMode = decoded.themeMode {
            themeMode = savedMode
        } else if let legacyDark = decoded.isDarkMode {
            themeMode = legacyDark ? .dark : .light
        } else {
            themeMode = .system
        }
        watchedTodayCount = decoded.watchedTodayCount
        watchedDateStamp = decoded.watchedDateStamp
        channels = decoded.channels
        videos = decoded.videos
    }

    private func saveToDisk() {
        let snapshot = PersistedDatabase(
            language: language,
            themeMode: themeMode,
            isDarkMode: themeMode == .dark,
            watchedTodayCount: watchedTodayCount,
            watchedDateStamp: watchedDateStamp,
            channels: channels,
            videos: videos
        )
        if let encoded = try? JSONEncoder().encode(snapshot) {
            try? encoded.write(
                to: storageURL,
                options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
            )
        }
    }

    private func refreshDailyWatchStampIfNeeded() {
        let today = Self.todayStamp()
        if watchedDateStamp != today {
            watchedDateStamp = today
            watchedTodayCount = 0
            saveToDisk()
        }
    }

    private static func todayStamp() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: Date())
    }

    // MARK: - Curated Safe Default Channels (10 kênh chuẩn Tiếng Anh, Khoa học, Toán, Tư duy)

    static let defaultSampleChannels: [ApprovedChannel] = [
        ApprovedChannel(
            id: "ch_alphablocks",
            name: "Alphablocks",
            rawInput: "https://www.youtube.com/@officialalphablocks",
            handle: "@officialalphablocks",
            youtubeChannelID: "UC_qs3c0ehDvZkbiEbOj6Drg",
            category: .english,
            accentHex: "#E53935",
            note: "3–7 tuổi • Ghép âm Phonics & tập đọc tiếng Anh chuẩn BBC"
        ),
        ApprovedChannel(
            id: "ch_english_singsing",
            name: "English Singsing",
            rawInput: "https://www.youtube.com/@EnglishSingsing",
            handle: "@EnglishSingsing",
            youtubeChannelID: "UCGwA4GjY4nGMIYvaJiA0EGA",
            category: .english,
            accentHex: "#D81B60",
            note: "4–9 tuổi • Hội thoại giao tiếp, từ vựng & truyện tiếng Anh có phụ đề"
        ),
        ApprovedChannel(
            id: "ch_supersimple",
            name: "Super Simple Songs",
            rawInput: "https://www.youtube.com/@SuperSimpleSongs",
            handle: "@SuperSimpleSongs",
            youtubeChannelID: "UCLsooMJoIpl_7ux2jvdPB-Q",
            category: .music,
            accentHex: "#FB8C00",
            note: "2–6 tuổi • Nhạc tiếng Anh tiết tấu chậm, dễ nghe & dễ hát theo"
        ),
        ApprovedChannel(
            id: "ch_numberblocks",
            name: "Numberblocks",
            rawInput: "https://www.youtube.com/@Numberblocks",
            handle: "@Numberblocks",
            youtubeChannelID: "UCPlwvN0w4qFSP1FllALB92w",
            category: .math,
            accentHex: "#43A047",
            note: "3–8 tuổi • Học đếm, cộng trừ nhân chia & tư duy số học trực quan"
        ),
        ApprovedChannel(
            id: "ch_mathantics",
            name: "Math Antics",
            rawInput: "https://www.youtube.com/@mathantics",
            handle: "@mathantics",
            youtubeChannelID: "UCBuMwlP7kHkNxdPAqtFSJTw",
            category: .math,
            accentHex: "#00897B",
            note: "7–12 tuổi • Giảng giải toán tiểu học (phân số, nhân chia, hình học)"
        ),
        ApprovedChannel(
            id: "ch_scishow_kids",
            name: "SciShow Kids",
            rawInput: "https://www.youtube.com/@SciShowKids",
            handle: "@SciShowKids",
            youtubeChannelID: nil,
            category: .science,
            accentHex: "#1E88E5",
            note: "4–9 tuổi • Giải đáp câu hỏi Vì sao & thí nghiệm khoa học vui"
        ),
        ApprovedChannel(
            id: "ch_peekaboo_kidz",
            name: "Peekaboo Kidz (Dr. Binocs)",
            rawInput: "https://www.youtube.com/@Peekaboo_Kidz",
            handle: "@Peekaboo_Kidz",
            youtubeChannelID: "UCxlJ45KjG4XVcQ_hd8j227A",
            category: .science,
            accentHex: "#8E24AA",
            note: "5–10 tuổi • Bác sĩ Binocs giải thích vũ trụ, cơ thể người & thiên nhiên"
        ),
        ApprovedChannel(
            id: "ch_natgeo_kids",
            name: "Nat Geo Kids",
            rawInput: "https://www.youtube.com/@natgeokids",
            handle: "@natgeokids",
            youtubeChannelID: "UCXVCgDuD_QCkI7gTKU7-tpg",
            category: .science,
            accentHex: "#F59E0B",
            note: "5–11 tuổi • Khám phá thế giới động vật, đại dương & địa lý tự nhiên"
        ),
        ApprovedChannel(
            id: "ch_crashcourse_kids",
            name: "Crash Course Kids",
            rawInput: "https://www.youtube.com/@crashcoursekids",
            handle: "@crashcoursekids",
            youtubeChannelID: "UCONtPx56PSebXJOxbFv-2jQ",
            category: .science,
            accentHex: "#0284C7",
            note: "7–12 tuổi • Khoa học Trái Đất, Không gian & STEM chuẩn tiểu học Mỹ"
        ),
        ApprovedChannel(
            id: "ch_ted_ed",
            name: "TED-Ed",
            rawInput: "https://www.youtube.com/@TEDEd",
            handle: "@TEDEd",
            youtubeChannelID: "UCsooa4yRKGN_zEE8iknghZA",
            category: .logic,
            accentHex: "#3949AB",
            note: "8–14 tuổi • Câu đố tư duy logic (Riddles) & hoạt hình kích thích trí tò mò"
        )
    ]

    static let defaultSampleVideos: [ApprovedVideo] = [
        ApprovedVideo(id: "vid_alpha_1", channelID: "ch_alphablocks", title: "The Alphabet From A - Z | Phonics For Kids - Learn To Read", youtubeVideoID: "xg4_gWt8N_Q", publishedDate: "Phonics", isManual: true),
        ApprovedVideo(id: "vid_alpha_2", channelID: "ch_alphablocks", title: "One Syllable Words | Phonics for Kids - Learn To Read", youtubeVideoID: "VxBEmaaSh1c", publishedDate: "Phonics", isManual: true),
        ApprovedVideo(id: "vid_es_1", channelID: "ch_english_singsing", title: "Good Morning + Kids Dialogues | Easy English Conversation", youtubeVideoID: "8irSFvoyLHQ", publishedDate: "ESL", isManual: true),
        ApprovedVideo(id: "vid_es_2", channelID: "ch_english_singsing", title: "What's This? What's That? | ESL Song & Story for Kids", youtubeVideoID: "0QrcDQSxfCY", publishedDate: "ESL", isManual: true),
        ApprovedVideo(id: "vid_sss_1", channelID: "ch_supersimple", title: "One Little Finger | Kids Song | Super Simple Songs", youtubeVideoID: "eBVqcTEC3zQ", publishedDate: "Song", isManual: true),
        ApprovedVideo(id: "vid_sss_2", channelID: "ch_supersimple", title: "Five Little Ducks | Counting Song | Super Simple Songs", youtubeVideoID: "pZw9veQ76fo", publishedDate: "Song", isManual: true),
        ApprovedVideo(id: "vid_nb_1", channelID: "ch_numberblocks", title: "Addition! | Level 1 | Learn Math with Numberblocks", youtubeVideoID: "G0Di8DP9f8w", publishedDate: "Toán", isManual: true),
        ApprovedVideo(id: "vid_nb_2", channelID: "ch_numberblocks", title: "Learn to Add & Count | Numberblocks Compilation", youtubeVideoID: "jft6MQeq9sY", publishedDate: "Toán", isManual: true),
        ApprovedVideo(id: "vid_ma_1", channelID: "ch_mathantics", title: "What Are Fractions? | Math Antics", youtubeVideoID: "I1u3pM9g9o8", publishedDate: "Toán", isManual: true),
        ApprovedVideo(id: "vid_ma_2", channelID: "ch_mathantics", title: "Multi-Digit Multiplication Pt 1 | Math Antics", youtubeVideoID: "FJ5qLWP3Fqo", publishedDate: "Toán", isManual: true),
        ApprovedVideo(id: "vid_sci_1", channelID: "ch_scishow_kids", title: "4 Amazing Science Experiments for a Day Inside | SciShow Kids", youtubeVideoID: "1Q_4HXewiS0", publishedDate: "Thí nghiệm", isManual: true),
        ApprovedVideo(id: "vid_sci_2", channelID: "ch_scishow_kids", title: "The Amazing Science of Balloons | SciShow Kids", youtubeVideoID: "hHQpiCrZSIc", publishedDate: "Khoa học", isManual: true),
        ApprovedVideo(id: "vid_binocs_1", channelID: "ch_peekaboo_kidz", title: "Planets of Our Solar System | The Dr. Binocs Show", youtubeVideoID: "mRzasmJ_RmU", publishedDate: "Vũ trụ", isManual: true),
        ApprovedVideo(id: "vid_binocs_2", channelID: "ch_peekaboo_kidz", title: "Why Is Space Black? | The Dr. Binocs Show", youtubeVideoID: "IgFcU02FpM4", publishedDate: "Vũ trụ", isManual: true),
        ApprovedVideo(id: "vid_natgeo_1", channelID: "ch_natgeo_kids", title: "How Do Animals Talk Without Words? | Nat Geo Kids", youtubeVideoID: "cJghbzC4dAA", publishedDate: "Động vật", isManual: true),
        ApprovedVideo(id: "vid_natgeo_2", channelID: "ch_natgeo_kids", title: "Gorilla | Amazing Animals | Nat Geo Kids", youtubeVideoID: "rHhSCO5-3Pg", publishedDate: "Động vật", isManual: true),
        ApprovedVideo(id: "vid_cck_1", channelID: "ch_crashcourse_kids", title: "Earth's Rotation & Revolution | Crash Course Kids", youtubeVideoID: "l64YwNl1wr0", publishedDate: "STEM", isManual: true),
        ApprovedVideo(id: "vid_cck_2", channelID: "ch_crashcourse_kids", title: "Space Science Compilation | Crash Course Kids", youtubeVideoID: "Td_A9H69eE8", publishedDate: "STEM", isManual: true),
        ApprovedVideo(id: "vid_ted_1", channelID: "ch_ted_ed", title: "Can You Solve the Bridge Riddle? | Logic Puzzle | TED-Ed", youtubeVideoID: "7yDmGnA8Hw0", publishedDate: "Tư duy", isManual: true),
        ApprovedVideo(id: "vid_ted_2", channelID: "ch_ted_ed", title: "Can You Solve the Passcode Riddle? | Logic Puzzle | TED-Ed", youtubeVideoID: "7Vd1dTBVbFg", publishedDate: "Tư duy", isManual: true)
    ]
}

// ============================================================================
// MARK: - SAFE WKWEBVIEW YOUTUBE PLAYER (LOCKED TO APPROVED VIDEO ID)
// ============================================================================

struct SafeYouTubeWebView: UIViewRepresentable {
    let videoID: String

    func makeCoordinator() -> Coordinator {
        Coordinator(allowedVideoID: Self.sanitizedVideoID(videoID))
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Chế độ không lưu vết: không lưu cookie/lịch sử theo dõi trẻ em & không phình bộ nhớ đệm
        config.websiteDataStore = .nonPersistent()
        config.allowsInlineMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = false
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        loadEmbed(in: webView, videoID: Self.sanitizedVideoID(videoID))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let safeID = Self.sanitizedVideoID(videoID)
        if context.coordinator.allowedVideoID != safeID {
            context.coordinator.allowedVideoID = safeID
            loadEmbed(in: webView, videoID: safeID)
        }
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        // Giải phóng hoàn toàn bộ đệm video WebKit khi đóng trình phát (tối ưu cho iPad Air 2 2GB RAM)
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.load(URLRequest(url: URL(string: "about:blank")!))
    }

    /// Kiểm tra nghiêm ngặt mã video 11 ký tự để chống chèn mã độc (XSS/URL injection).
    private static func sanitizedVideoID(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let regex = "^[A-Za-z0-9_-]{11}$"
        guard trimmed.range(of: regex, options: .regularExpression) != nil else {
            return ""
        }
        return trimmed
    }

    private func loadEmbed(in webView: WKWebView, videoID: String) {
        guard !videoID.isEmpty else {
            webView.load(URLRequest(url: URL(string: "about:blank")!))
            return
        }
        let embedURL = "https://www.youtube-nocookie.com/embed/\(videoID)?playsinline=1&rel=0&modestbranding=1&iv_load_policy=3&fs=1&autoplay=1"
        let html = """
        <!DOCTYPE html>
        <html>
        <head>
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
          <style>
            html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: #000; overflow: hidden; }
            iframe { width: 100%; height: 100%; border: 0; }
          </style>
        </head>
        <body>
          <iframe
            src="\(embedURL)"
            allow="accelerometer; autoplay; encrypted-media; gyroscope; picture-in-picture"
            referrerpolicy="strict-origin-when-cross-origin"
            allowfullscreen>
          </iframe>
        </body>
        </html>
        """
        webView.loadHTMLString(html, baseURL: URL(string: "https://www.youtube-nocookie.com"))
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var allowedVideoID: String

        init(allowedVideoID: String) {
            self.allowedVideoID = allowedVideoID
        }

        // Chặn tuyệt đối các liên kết mở tab mới / popup (target="_blank") từ khung YouTube
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            return nil
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            let absolute = url.absoluteString.lowercased()

            // Chỉ cho phép trang khung an toàn và đúng đường dẫn embed của video đã duyệt
            if absolute == "about:blank"
                || (!allowedVideoID.isEmpty && absolute.hasPrefix("https://www.youtube-nocookie.com/embed/\(allowedVideoID.lowercased())"))
                || absolute == "https://www.youtube-nocookie.com/"
                || absolute == "https://www.youtube-nocookie.com" {
                decisionHandler(.allow)
                return
            }

            // Chặn toàn bộ thao tác bấm ra ngoài YouTube, trang quảng cáo hay kênh lạ
            if navigationAction.navigationType == .linkActivated {
                decisionHandler(.cancel)
                return
            }

            // Chỉ cho phép tài nguyên nội bộ của trình phát trong iframe con
            if let target = navigationAction.targetFrame, !target.isMainFrame {
                if absolute.contains("youtube-nocookie.com")
                    || absolute.contains("googlevideo.com")
                    || absolute.contains("ytimg.com") {
                    decisionHandler(.allow)
                    return
                }
            }

            decisionHandler(.cancel)
        }
    }
}

// ============================================================================
// MARK: - MAIN YOUTUBE-STYLE KID INTERFACE
// ============================================================================

struct MainKidTubeView: View {
    @EnvironmentObject private var store: KidTubeStore

    @State private var showMathGate = false
    @State private var showParentDashboard = false

    private let gridColumns = [
        GridItem(.adaptive(minimum: 290, maximum: 420), spacing: 20, alignment: .top)
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(UIColor.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topYouTubeHeader
                Divider()

                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 18) {
                        channelChipsBar
                        topicChipsBar
                        sectionHeaderRow

                        if store.filteredApprovedVideos.isEmpty {
                            emptyStateCard
                        } else {
                            LazyVGrid(columns: gridColumns, spacing: 22) {
                                ForEach(store.filteredApprovedVideos) { video in
                                    VideoFeedCard(
                                        video: video,
                                        channel: store.channel(for: video)
                                    ) {
                                        store.playVideo(video)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 100)
                }
            }

            bottomFloatingDock

            if let toast = store.toastMessage {
                ToastBannerView(message: toast, isError: store.toastIsError)
                    .padding(.bottom, 86)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        .sheet(isPresented: $showMathGate) {
            ParentalMathGateSheet {
                showMathGate = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    showParentDashboard = true
                }
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showParentDashboard) {
            ParentalDashboardSheet()
                .environmentObject(store)
        }
        .fullScreenCover(item: $store.activeVideo) { selectedVideo in
            SafeVideoPlayerScreen(video: selectedVideo)
                .environmentObject(store)
        }
    }

    // MARK: - Top YouTube-Inspired Bar

    private var topYouTubeHeader: some View {
        HStack(spacing: 12) {
            // Biểu tượng YouTube Kids cá nhân (tối giản, bấm để về trang chủ)
            Button {
                store.selectedChannelID = nil
                store.selectedCategory = nil
                store.searchQuery = ""
            } label: {
                HStack(spacing: 9) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#FF2A2A"), Color(hex: "#CC0000")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 38, height: 27)

                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .offset(x: 1)
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top, spacing: 3) {
                            Text("YouTube")
                                .font(.system(size: 20, weight: .heavy, design: .default))
                                .tracking(-0.7)
                                .foregroundColor(.primary)
                            Text("KIDS")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)
                                .padding(.top, 2)
                        }
                        Text(store.language == .vi ? "Chỉ kênh đã duyệt" : "Approved Only")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)

            // Thanh tìm kiếm dạng viên thuốc gọn nhẹ (co giãn mượt cho cả iPad dọc & ngang)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                TextField(
                    store.language == .vi ? "Tìm trong kênh đã duyệt..." : "Search approved videos...",
                    text: $store.searchQuery
                )
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .disableAutocorrection(true)

                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(Color(UIColor.secondarySystemBackground))
            .clipShape(Capsule())
            .frame(maxWidth: 340)

            Spacer(minLength: 4)

            // Các nút điều khiển tối giản bên phải (Đồng bộ, Sáng/Tối/Tự động, Ngôn ngữ, Phụ huynh)
            HStack(spacing: 8) {
                Button {
                    Task { await store.syncAllChannels() }
                } label: {
                    Group {
                        if store.isSyncing {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 14, weight: .semibold))
                        }
                    }
                    .foregroundColor(.primary)
                    .frame(width: 38, height: 38)
                    .background(Color(UIColor.secondarySystemBackground))
                    .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(store.isSyncing)

                Button {
                    store.cycleThemeMode()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.themeMode.sfSymbol)
                            .font(.system(size: 13, weight: .semibold))
                        Text(store.themeMode.title(lang: store.language))
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 11)
                    .frame(height: 38)
                    .background(Color(UIColor.secondarySystemBackground))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    store.toggleLanguage()
                } label: {
                    Text(store.language == .vi ? "VI" : "EN")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .background(Color(UIColor.secondarySystemBackground))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)

                Button {
                    showMathGate = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.red)
                        Text(store.language == .vi ? "Phụ huynh" : "Parents")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.primary)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(Color(UIColor.secondarySystemBackground))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color(UIColor.systemBackground))
    }

    // MARK: - Horizontal Approved Channels Strip

    private var channelChipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ChannelFilterChip(
                    title: store.language == .vi ? "Tất cả kênh" : "All Channels",
                    initial: nil,
                    accentHex: nil,
                    isSelected: store.selectedChannelID == nil
                ) {
                    store.selectedChannelID = nil
                }

                ForEach(store.channels) { channel in
                    ChannelFilterChip(
                        title: channel.name,
                        initial: String(channel.name.prefix(1)).uppercased(),
                        accentHex: channel.accentHex,
                        isSelected: store.selectedChannelID == channel.id
                    ) {
                        store.selectedChannelID = (store.selectedChannelID == channel.id) ? nil : channel.id
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Horizontal Topic Filter Chips

    private var topicChipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                TopicChip(
                    label: store.language == .vi ? "Mọi chủ đề" : "All Topics",
                    isSelected: store.selectedCategory == nil
                ) {
                    store.selectedCategory = nil
                }

                ForEach(ChannelCategory.allCases) { category in
                    TopicChip(
                        label: "\(category.icon) \(category.title(lang: store.language))",
                        isSelected: store.selectedCategory == category
                    ) {
                        store.selectedCategory = (store.selectedCategory == category) ? nil : category
                    }
                }
            }
        }
    }

    // MARK: - Section Title & Daily Watch Star Counter

    private var sectionHeaderRow: some View {
        HStack {
            HStack(spacing: 10) {
                Text(store.language == .vi ? "Video đã được duyệt" : "Approved Videos")
                    .font(.system(size: 20, weight: .bold))
                Text("\(store.filteredApprovedVideos.count)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color(UIColor.secondarySystemBackground))
                    .clipShape(Capsule())
            }

            Spacer()

            HStack(spacing: 6) {
                Text("⭐")
                Text(
                    store.language == .vi
                    ? "Đã xem hôm nay: \(store.watchedTodayCount)"
                    : "Watched today: \(store.watchedTodayCount)"
                )
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.red)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.red.opacity(0.1))
            .clipShape(Capsule())
        }
    }

    // MARK: - Empty State

    private var emptyStateCard: some View {
        VStack(spacing: 14) {
            Text(store.channels.isEmpty ? "🛡️" : "🔎")
                .font(.system(size: 46))

            Text(
                store.channels.isEmpty
                ? (store.language == .vi ? "Chưa có kênh được duyệt" : "No Approved Channels Yet")
                : (store.language == .vi ? "Không tìm thấy video phù hợp" : "No Matching Videos")
            )
            .font(.system(size: 22, weight: .bold))

            Text(
                store.channels.isEmpty
                ? (store.language == .vi
                   ? "Bấm nút Phụ huynh ở góc trên để thêm các kênh YouTube an toàn cho bé."
                   : "Tap Parents at the top right to approve YouTube channels for your child.")
                : (store.language == .vi
                   ? "Thử từ khóa khác hoặc bấm Xem tất cả video."
                   : "Try another search term or show all approved videos.")
            )
            .font(.system(size: 15))
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 420)

            Button {
                if store.channels.isEmpty {
                    showMathGate = true
                } else {
                    store.selectedChannelID = nil
                    store.selectedCategory = nil
                    store.searchQuery = ""
                }
            } label: {
                Text(
                    store.channels.isEmpty
                    ? (store.language == .vi ? "Mở Cổng Phụ Huynh" : "Open Parental Gate")
                    : (store.language == .vi ? "Xem tất cả video" : "Show All Videos")
                )
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(Color.red)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .padding(.horizontal, 24)
        .background(Color(UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: - Floating Bottom Dock

    private var bottomFloatingDock: some View {
        HStack(spacing: 8) {
            Button {
                store.selectedChannelID = nil
                store.selectedCategory = nil
                store.searchQuery = ""
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "house.fill")
                    Text(store.language == .vi ? "Trang chủ" : "Home")
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(store.selectedChannelID == nil ? Color(UIColor.systemBackground) : .primary)
                .padding(.horizontal, 20)
                .frame(height: 44)
                .background(store.selectedChannelID == nil ? Color.primary : Color.clear)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                if let first = store.channels.first {
                    if store.selectedChannelID == nil {
                        store.selectedChannelID = first.id
                    } else if let idx = store.channels.firstIndex(where: { $0.id == store.selectedChannelID }) {
                        let nextIdx = (idx + 1) % store.channels.count
                        store.selectedChannelID = store.channels[nextIdx].id
                    }
                } else {
                    showMathGate = true
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.square.stack.fill")
                    Text(store.language == .vi ? "Chuyển kênh" : "Switch Channel")
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(store.selectedChannelID != nil ? Color(UIColor.systemBackground) : .primary)
                .padding(.horizontal, 20)
                .frame(height: 44)
                .background(store.selectedChannelID != nil ? Color.primary : Color.clear)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(6)
        .background(Color(UIColor.secondarySystemBackground).opacity(0.96))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.14), radius: 14, x: 0, y: 6)
        .padding(.bottom, 14)
    }
}

// ============================================================================
// MARK: - REUSABLE YOUTUBE-STYLE FEED COMPONENTS
// ============================================================================

struct ChannelFilterChip: View {
    let title: String
    let initial: String?
    let accentHex: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let initial = initial {
                    Text(initial)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 24, height: 24)
                        .background(Color(hex: accentHex ?? "#E53935"))
                        .clipShape(Circle())
                }
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? Color(UIColor.systemBackground) : .primary)
            .padding(.horizontal, initial == nil ? 16 : 12)
            .frame(height: 40)
            .background(isSelected ? Color.primary : Color(UIColor.secondarySystemBackground))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct TopicChip: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(isSelected ? .white : .primary)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(isSelected ? Color.red : Color(UIColor.secondarySystemBackground))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct VideoFeedCard: View {
    let video: ApprovedVideo
    let channel: ApprovedChannel?
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                // Khung hình thu nhỏ 16:9 chuẩn YouTube với viền siêu mảnh hiện đại
                ZStack(alignment: .bottomTrailing) {
                    CachedThumbnailView(
                        url: video.thumbnailURL,
                        fallbackText: channel?.name ?? "YouTube Kids"
                    )
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                    )

                    Text(video.publishedDate)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.76))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(8)
                }

                // Avatar kênh + Tiêu đề 2 dòng + Dấu tích kênh duyệt
                HStack(alignment: .top, spacing: 11) {
                    Text(String((channel?.name ?? "Y").prefix(1)).uppercased())
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(Color(hex: channel?.accentHex ?? "#E53935"))
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 3) {
                        Text(video.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        HStack(spacing: 4) {
                            Text(channel?.name ?? "")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.secondary)
                                .lineLimit(1)

                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer(minLength: 0)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ToastBannerView: View {
    let message: String
    let isError: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundColor(isError ? .yellow : .green)
            Text(message)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.88))
        .clipShape(Capsule())
        .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 4)
    }
}

// ============================================================================
// MARK: - FULL-SCREEN SAFE VIDEO PLAYER SCREEN
// ============================================================================

struct SafeVideoPlayerScreen: View {
    @EnvironmentObject private var store: KidTubeStore
    @Environment(\.dismiss) private var dismiss

    @State var currentVideo: ApprovedVideo

    init(video: ApprovedVideo) {
        _currentVideo = State(initialValue: video)
    }

    var body: some View {
        let channel = store.channel(for: currentVideo)
        let nextVideos = store.relatedApprovedVideos(for: currentVideo)

        VStack(spacing: 0) {
            // Thanh điều hướng trình phát to rõ cho trẻ em
            HStack {
                Button {
                    store.activeVideo = nil
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                        Text(store.language == .vi ? "Quay lại danh sách" : "Back to Videos")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(Color(UIColor.secondarySystemBackground))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundColor(.green)
                    Text(channel?.name ?? (store.language == .vi ? "Kênh đã duyệt" : "Approved Channel"))
                        .font(.system(size: 14, weight: .bold))
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(Color.green.opacity(0.12))
                .clipShape(Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 18) {
                    // Khung phát YouTube an toàn 16:9
                    SafeYouTubeWebView(videoID: currentVideo.youtubeVideoID)
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                        )

                    VStack(alignment: .leading, spacing: 6) {
                        Text(currentVideo.title)
                            .font(.system(size: 22, weight: .bold))

                        Text(
                            store.language == .vi
                            ? "Đang phát an toàn từ kênh \(channel?.name ?? ""). Các liên kết ngoài đã bị khóa."
                            : "Playing safely from approved channel \(channel?.name ?? ""). External navigation is locked."
                        )
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                    }

                    if !nextVideos.isEmpty {
                        Divider()

                        Text(store.language == .vi ? "Video khác trong danh sách đã duyệt" : "More Approved Videos")
                            .font(.system(size: 18, weight: .bold))

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 240, maximum: 340), spacing: 16)],
                            spacing: 18
                        ) {
                            ForEach(nextVideos) { nextVid in
                                VideoFeedCard(
                                    video: nextVid,
                                    channel: store.channel(for: nextVid)
                                ) {
                                    currentVideo = nextVid
                                    store.playVideo(nextVid)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 36)
            }
        }
        .background(Color(UIColor.systemBackground).ignoresSafeArea())
    }
}

// ============================================================================
// MARK: - PARENTAL GATE (MATH CHALLENGE MODAL)
// ============================================================================

struct ParentalMathGateSheet: View {
    @EnvironmentObject private var store: KidTubeStore
    @Environment(\.dismiss) private var dismiss

    let onUnlocked: () -> Void

    @State private var challenge = MathChallenge.generate()
    @State private var userInput = ""
    @State private var showError = false

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundColor(.orange)
                    Text(store.language == .vi ? "Cổng Phụ Huynh" : "Parental Gate")
                        .font(.system(size: 14, weight: .bold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.15))
                .clipShape(Capsule())

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.primary)
                        .frame(width: 36, height: 36)
                        .background(Color(UIColor.secondarySystemBackground))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 8) {
                Text(store.language == .vi ? "Xác nhận người lớn" : "Adult Verification")
                    .font(.system(size: 26, weight: .bold))

                Text(
                    store.language == .vi
                    ? "Giải phép tính ngắn dưới đây để quản lý kênh YouTube đã duyệt."
                    : "Solve this quick math problem to manage approved YouTube channels."
                )
                .font(.system(size: 15))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            }

            VStack(spacing: 8) {
                Text(store.language == .vi ? "TÍNH ĐỂ MỞ KHÓA" : "SOLVE TO UNLOCK")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.secondary)
                Text(challenge.question)
                    .font(.system(size: 38, weight: .heavy, design: .rounded))
                    .foregroundColor(.red)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .background(Color(UIColor.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                TextField(
                    store.language == .vi ? "Nhập đáp án..." : "Enter answer...",
                    text: $userInput
                )
                .keyboardType(.numberPad)
                .font(.system(size: 20, weight: .bold))
                .padding(.horizontal, 16)
                .frame(height: 52)
                .background(Color(UIColor.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                if showError {
                    Text(store.language == .vi ? "Đáp án chưa đúng, vui lòng thử lại." : "Incorrect answer. Please try again.")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.red)
                }
            }

            HStack(spacing: 12) {
                Button {
                    challenge = MathChallenge.generate()
                    userInput = ""
                    showError = false
                } label: {
                    Text(store.language == .vi ? "Đổi câu hỏi" : "New Question")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 18)
                        .frame(height: 50)
                        .background(Color(UIColor.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    verifyAnswer()
                } label: {
                    Text(store.language == .vi ? "Mở khóa" : "Unlock")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.red)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Spacer()
        }
        .padding(28)
        .background(Color(UIColor.systemBackground).ignoresSafeArea())
    }

    private func verifyAnswer() {
        let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if Int(trimmed) == challenge.answer {
            showError = false
            onUnlocked()
        } else {
            showError = true
        }
    }
}

// ============================================================================
// MARK: - PARENTAL DASHBOARD (CHANNEL & VIDEO WHITELIST MANAGER)
// ============================================================================

struct ParentalDashboardSheet: View {
    @EnvironmentObject private var store: KidTubeStore
    @Environment(\.dismiss) private var dismiss

    // Channel Name Finder state
    @State private var finderQuery = ""
    @State private var finderCategory: ChannelCategory = .english

    // Add Channel state
    @State private var channelName = ""
    @State private var channelInput = ""
    @State private var channelCategory: ChannelCategory = .english

    // Add Manual Video state
    @State private var selectedChannelForVideo = ""
    @State private var manualVideoTitle = ""
    @State private var manualVideoURL = ""

    // Inline confirmation for Clear All
    @State private var showConfirmClear = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                HStack(spacing: 12) {
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 24))
                        .foregroundColor(.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.language == .vi ? "Bảng điều khiển Phụ huynh" : "Parental Controls")
                            .font(.system(size: 20, weight: .bold))
                        Text(
                            store.language == .vi
                            ? "Quản lý kênh đăng ký & tự đồng bộ video mới từ YouTube"
                            : "Manage approved channels & auto-sync videos from YouTube"
                        )
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text(store.language == .vi ? "Xong" : "Done")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .background(Color.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(20)
            .background(Color(UIColor.secondarySystemBackground))

            Divider()

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 22) {
                    appearanceSettingsSection
                    channelFinderSection
                    addChannelSection
                    addManualVideoSection
                    approvedChannelsListSection
                }
                .padding(20)
            }
        }
        .background(Color(UIColor.systemBackground).ignoresSafeArea())
        .onAppear {
            if selectedChannelForVideo.isEmpty, let first = store.channels.first {
                selectedChannelForVideo = first.id
            }
        }
    }

    // MARK: - Section: Appearance Mode (Auto / Light / Dark)

    private var appearanceSettingsSection: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.language == .vi ? "🌓 Giao diện hiển thị" : "🌓 Appearance")
                    .font(.system(size: 16, weight: .bold))
                Text(
                    store.language == .vi
                    ? "Chọn Tự động để đổi sáng/tối theo cài đặt iPadOS của thiết bị."
                    : "Choose Auto to match your iPadOS Light/Dark system appearance."
                )
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            }

            Spacer()

            Picker(
                store.language == .vi ? "Giao diện" : "Appearance",
                selection: Binding(
                    get: { store.themeMode },
                    set: { store.setThemeMode($0) }
                )
            ) {
                ForEach(AppThemeMode.allCases) { mode in
                    Text(mode.title(lang: store.language)).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 260)
        }
        .padding(16)
        .background(Color(UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Section 0: Search YouTube Channels by Name

    private var channelFinderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.language == .vi ? "🔍 Tìm tên kênh YouTube cho bé" : "🔍 Search YouTube Channels by Name")
                        .font(.system(size: 17, weight: .bold))
                    Text(
                        store.language == .vi
                        ? "Gõ tên kênh bất kỳ (VD: Bluey, Khan Academy, PBS Kids, VTV7...) để tìm trực tiếp & duyệt trong 1 chạm."
                        : "Type any channel name (e.g., Bluey, Khan Academy, PBS Kids...) to search YouTube & approve in 1 tap."
                    )
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                }

                Spacer()

                Picker(store.language == .vi ? "Chủ đề" : "Topic", selection: $finderCategory) {
                    ForEach(ChannelCategory.allCases) { cat in
                        Text("\(cat.icon) \(cat.title(lang: store.language))").tag(cat)
                    }
                }
                .pickerStyle(.menu)
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(Color(UIColor.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField(
                        store.language == .vi ? "Nhập tên kênh muốn tìm..." : "Enter YouTube channel name...",
                        text: $finderQuery
                    )
                    .disableAutocorrection(true)
                    .onSubmit {
                        Task {
                            await store.searchChannelsForParent(
                                query: finderQuery,
                                preferredCategory: finderCategory
                            )
                        }
                    }

                    if !finderQuery.isEmpty {
                        Button {
                            finderQuery = ""
                            store.channelSearchResults = Array(YouTubeParser.curatedDiscoveryCatalog.prefix(6))
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color(UIColor.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    Task {
                        await store.searchChannelsForParent(
                            query: finderQuery,
                            preferredCategory: finderCategory
                        )
                    }
                } label: {
                    HStack(spacing: 6) {
                        if store.isSearchingChannels {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "magnifyingglass")
                        }
                        Text(store.language == .vi ? "Tìm kênh" : "Search")
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(Color.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(store.isSearchingChannels)
            }

            if store.channelSearchResults.isEmpty {
                Text(
                    store.language == .vi
                    ? "Không tìm thấy kênh phù hợp. Thử gõ tên tiếng Anh hoặc dán trực tiếp link kênh ở mục 1 bên dưới."
                    : "No matching channels found. Try another name or paste the channel URL below."
                )
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .padding(.vertical, 6)
            } else {
                VStack(spacing: 8) {
                    ForEach(store.channelSearchResults) { result in
                        let approved = store.isAlreadyApproved(result)
                        HStack(spacing: 12) {
                            Text(String(result.name.prefix(1)).uppercased())
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Color(hex: result.accentHex))
                                .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(result.name)
                                        .font(.system(size: 15, weight: .bold))
                                        .lineLimit(1)
                                    if result.isLiveYouTubeResult {
                                        Text("YouTube")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(.red)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.red.opacity(0.12))
                                            .clipShape(Capsule())
                                    }
                                }
                                Text(result.description)
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            if approved {
                                Label(store.language == .vi ? "Đã duyệt" : "Approved", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.green)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color.green.opacity(0.12))
                                    .clipShape(Capsule())
                            } else {
                                Button {
                                    Task {
                                        let targetCat = result.isLiveYouTubeResult ? finderCategory : result.suggestedCategory
                                        _ = await store.approveDiscoveredChannel(result, category: targetCat)
                                    }
                                } label: {
                                    Label(store.language == .vi ? "Duyệt kênh" : "Approve", systemImage: "plus.circle.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Color.green)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .disabled(store.isSyncing)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(UIColor.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
        .padding(16)
        .background(Color(UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.blue.opacity(0.22), lineWidth: 1)
        )
    }

    // MARK: - Section 1: Add Approved Channel

    private var addChannelSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(store.language == .vi ? "1. Đăng ký kênh YouTube cho bé" : "1. Approve a YouTube Channel")
                .font(.system(size: 17, weight: .bold))

            HStack(spacing: 12) {
                TextField(
                    store.language == .vi ? "Tên kênh (tùy chọn, tự lấy nếu bỏ trống)" : "Channel Name (optional)",
                    text: $channelName
                )
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color(UIColor.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                TextField(
                    store.language == .vi ? "Link kênh, @handle hoặc mã UC..." : "Channel URL, @handle, or UC...",
                    text: $channelInput
                )
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color(UIColor.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            HStack(spacing: 12) {
                Picker(
                    store.language == .vi ? "Chủ đề" : "Topic",
                    selection: $channelCategory
                ) {
                    ForEach(ChannelCategory.allCases) { cat in
                        Text("\(cat.icon) \(cat.title(lang: store.language))").tag(cat)
                    }
                }
                .pickerStyle(.segmented)

                Button {
                    Task {
                        let ok = await store.addApprovedChannel(
                            name: channelName,
                            rawIdentifier: channelInput,
                            category: channelCategory
                        )
                        if ok {
                            channelName = ""
                            channelInput = ""
                            if selectedChannelForVideo.isEmpty, let first = store.channels.first {
                                selectedChannelForVideo = first.id
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if store.isSyncing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "plus.circle.fill")
                        }
                        Text(store.language == .vi ? "Duyệt & Tải video" : "Approve & Sync")
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .frame(height: 42)
                    .background(Color.green)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(store.isSyncing)
            }

            Text(
                store.language == .vi
                ? "Mẹo: Dán thẳng link kênh (ví dụ: https://www.youtube.com/@natgeokids) hoặc mã UC... App sẽ tự tìm mã kênh và tải 15 video mới nhất."
                : "Tip: Paste a channel URL (e.g., https://www.youtube.com/@natgeokids) or UC... ID. The app auto-resolves and syncs up to 15 latest videos."
            )
            .font(.system(size: 12))
            .foregroundColor(.secondary)
        }
        .padding(16)
        .background(Color(UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Section 2: Add Single Video Manually

    private var addManualVideoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(store.language == .vi ? "2. Thêm video lẻ vào kênh đã duyệt" : "2. Add Single Video to Approved Channel")
                .font(.system(size: 17, weight: .bold))

            if store.channels.isEmpty {
                Text(store.language == .vi ? "Hãy thêm ít nhất 1 kênh ở mục trên trước." : "Approve at least one channel above first.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            } else {
                HStack(spacing: 12) {
                    Picker(store.language == .vi ? "Kênh" : "Channel", selection: $selectedChannelForVideo) {
                        ForEach(store.channels) { ch in
                            Text(ch.name).tag(ch.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(Color(UIColor.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    TextField(
                        store.language == .vi ? "Tiêu đề video" : "Video Title",
                        text: $manualVideoTitle
                    )
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Color(UIColor.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    TextField(
                        store.language == .vi ? "Link hoặc ID video" : "Video URL or ID",
                        text: $manualVideoURL
                    )
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Color(UIColor.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Button {
                        let targetID = selectedChannelForVideo.isEmpty ? (store.channels.first?.id ?? "") : selectedChannelForVideo
                        let ok = store.addManualVideo(
                            channelID: targetID,
                            title: manualVideoTitle,
                            rawVideoInput: manualVideoURL
                        )
                        if ok {
                            manualVideoTitle = ""
                            manualVideoURL = ""
                        }
                    } label: {
                        Text(store.language == .vi ? "+ Thêm" : "+ Add")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .background(Color.blue)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(Color(UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Section 3: Manage Approved Channels & Bulk Actions

    private var approvedChannelsListSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(
                    store.language == .vi
                    ? "3. Danh sách kênh đã duyệt (\(store.channels.count))"
                    : "3. Approved Channels (\(store.channels.count))"
                )
                .font(.system(size: 17, weight: .bold))

                Spacer()

                Button {
                    store.resetWatchCounter()
                } label: {
                    Text(store.language == .vi ? "Đặt lại số lượt xem" : "Reset Watch Count")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(UIColor.secondarySystemBackground))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    Task { await store.syncAllChannels() }
                } label: {
                    Text(store.language == .vi ? "Đồng bộ tất cả" : "Sync All")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    store.restoreSampleData()
                } label: {
                    Text(store.language == .vi ? "Khôi phục mẫu" : "Restore Samples")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.green)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.green.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    showConfirmClear.toggle()
                } label: {
                    Text(store.language == .vi ? "Xóa tất cả" : "Clear All")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.red.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            if showConfirmClear {
                HStack {
                    Text(
                        store.language == .vi
                        ? "Xóa TOÀN BỘ kênh và video đã duyệt khỏi iPad này?"
                        : "Remove ALL approved channels and videos from this iPad?"
                    )
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.red)

                    Spacer()

                    Button {
                        store.clearAllData()
                        showConfirmClear = false
                    } label: {
                        Text(store.language == .vi ? "Xác nhận xóa" : "Yes, Clear")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.red)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        showConfirmClear = false
                    } label: {
                        Text(store.language == .vi ? "Hủy" : "Cancel")
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color(UIColor.systemBackground))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
                .background(Color.red.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            ForEach(store.channels) { ch in
                let chVideos = store.videos.filter { $0.channelID == ch.id }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(String(ch.name.prefix(1)).uppercased())
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(Color(hex: ch.accentHex))
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(ch.name)
                                    .font(.system(size: 16, weight: .bold))
                                Text("\(ch.category.icon) \(ch.category.title(lang: store.language))")
                                    .font(.system(size: 11, weight: .semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.15))
                                    .clipShape(Capsule())
                            }
                            Text("\(ch.handle ?? ch.rawInput) • \(chVideos.count) video")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            if let note = ch.note, !note.isEmpty {
                                Text(note)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.green)
                            }
                        }

                        Spacer()

                        Button {
                            Task { await store.syncSingleChannel(ch) }
                        } label: {
                            Label(store.language == .vi ? "Đồng bộ" : "Sync", systemImage: "arrow.clockwise")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.blue)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.blue.opacity(0.12))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.removeChannel(ch)
                        } label: {
                            Text(store.language == .vi ? "Xóa kênh" : "Remove")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.red)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.red.opacity(0.12))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if !chVideos.isEmpty {
                        VStack(spacing: 6) {
                            ForEach(chVideos.prefix(6)) { vid in
                                HStack {
                                    Text(vid.title)
                                        .font(.system(size: 13, weight: .medium))
                                        .lineLimit(1)
                                    Spacer()
                                    Text(vid.youtubeVideoID)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(.secondary)
                                    Button {
                                        store.removeVideo(vid)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 12))
                                            .foregroundColor(.red)
                                            .padding(6)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color(UIColor.systemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }

                            if chVideos.count > 6 {
                                Text(
                                    store.language == .vi
                                    ? "+ \(chVideos.count - 6) video khác trong kênh này"
                                    : "+ \(chVideos.count - 6) more videos in this channel"
                                )
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 4)
                            }
                        }
                    }
                }
                .padding(16)
                .background(Color(UIColor.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }
}

// ============================================================================
// MARK: - COLOR HEX & STRING ESCAPE HELPERS
// ============================================================================

private extension String {
    func decodingJSONEscapes() -> String {
        let wrapped = "\"\(self)\""
        if let data = wrapped.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(String.self, from: data) {
            return decoded
        }
        return self
            .replacingOccurrences(of: "\\u0026", with: "&")
            .replacingOccurrences(of: "\\\"", with: "\"")
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}