import SwiftUI
import WebKit
import ImageIO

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

struct KidVideoItem: Identifiable, Codable, Equatable {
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
    private static let allowedChars = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")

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
        cache.totalCostLimit = 22 * 1024 * 1024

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

        guard let cgImage = CG
