import Foundation

// MARK: - Lightweight YouTube Channel & RSS Sync Service (Works Out-of-the-Box)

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
            throw NSError(domain: "KidsTubeSync", code: -1, userInfo: [NSLocalizedDescriptionKey: "Link hoặc tên kênh không hợp lệ."])
        }

        var req = URLRequest(url: finalURL)
        req.setValue(
            "Mozilla/5.0 (iPad; CPU OS 15_8 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )

        let (data, _) = try await session.data(for: req)
        guard let html = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "KidsTubeSync", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không đọc được thông tin kênh."])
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

        throw NSError(domain: "KidsTubeSync", code: -3, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy mã kênh (UC...). Hãy thử nhập @handle hoặc link kênh."])
    }

    static func fetchLatestVideos(
        for channel: ManagedChannel,
        defaultStatus: VideoApprovalStatus,
        limit: Int = 15
    ) async throws -> [ManagedVideo] {
        guard let rssURL = channel.rssURL else {
            throw NSError(domain: "KidsTubeSync", code: -4, userInfo: [NSLocalizedDescriptionKey: "URL RSS không hợp lệ."])
        }

        let (data, response) = try await session.data(from: rssURL)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "KidsTubeSync", code: -5, userInfo: [NSLocalizedDescriptionKey: "Kênh tạm thời chưa phản hồi RSS."])
        }

        let parsed = YouTubeRSSParser().parse(data: data).prefix(limit)
        return parsed.map { entry in
            ManagedVideo(
                id: entry.videoId,
                channelId: channel.id,
                channelName: channel.name,
                title: entry.title,
                categories: [channel.category],
                durationText: "HD",
                publishedText: entry.publishedText,
                status: defaultStatus
            )
        }
    }
}
