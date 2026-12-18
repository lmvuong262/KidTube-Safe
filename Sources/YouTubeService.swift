import Foundation

// MARK: - Real-Time YouTube Channel Search & RSS Video Fetcher (Zero API Key)

private struct ParsedRSSEntry {
    let videoId: String
    let title: String
    let description: String
    let publishedText: String
    let isShort: Bool
}

private final class YouTubeRSSParser: NSObject, XMLParserDelegate {
    private var entries: [ParsedRSSEntry] = []
    private var inEntry = false
    private var currentElement = ""
    private var currentVideoId = ""
    private var currentTitle = ""
    private var currentDescription = ""
    private var currentPublished = ""
    private var currentLinkIsShort = false

    func parse(data: Data) -> [ParsedRSSEntry] {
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
            currentDescription = ""
            currentPublished = ""
            currentLinkIsShort = false
        } else if inEntry {
            if elementName == "link", let href = attributeDict["href"] {
                if YouTubeValidator.isShortURL(href) {
                    currentLinkIsShort = true
                }
            } else if elementName == "yt:videoId" { currentVideoId = "" }
            else if elementName == "title" { currentTitle = "" }
            else if elementName == "media:description" { currentDescription = "" }
            else if elementName == "published" { currentPublished = "" }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard inEntry else { return }
        switch currentElement {
        case "yt:videoId": currentVideoId += string
        case "title": currentTitle += string
        case "media:description": currentDescription += string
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
            let desc = currentDescription.trimmingCharacters(in: .whitespacesAndNewlines)
            if YouTubeValidator.isValidVideoID(vid), !title.isEmpty {
                let shortDate = String(currentPublished.trimmingCharacters(in: .whitespacesAndNewlines).prefix(10))
                let detectedShort = currentLinkIsShort || YouTubeValidator.looksLikeShortMetadata(title: title, description: desc)
                entries.append(
                    ParsedRSSEntry(
                        videoId: vid,
                        title: title,
                        description: desc,
                        publishedText: shortDate,
                        isShort: detectedShort
                    )
                )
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

    private static let desktopUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"

    // MARK: - Live Real-Time YouTube Channel Search (Returns Rich List of Channels)

    static func searchChannelsLive(query: String, limit: Int = 15) async throws -> [YouTubeChannelSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // If parent pasted a direct URL, @handle, or UC... channel ID, resolve that channel directly
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("@") || YouTubeValidator.isValidChannelID(trimmed) {
            if let direct = try? await resolveDirectChannel(input: trimmed) {
                return [direct]
            }
        }

        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        // sp=EgIQAg%253D%253D filters YouTube search strictly to Channels
        guard let url = URL(string: "https://www.youtube.com/results?search_query=\(encoded)&sp=EgIQAg%253D%253D") else {
            return []
        }

        var req = URLRequest(url: url)
        req.setValue(desktopUserAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("vi-VN,vi;q=0.9,en-US;q=0.8,en;q=0.7", forHTTPHeaderField: "Accept-Language")

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let html = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "BapBoSearch", code: -1, userInfo: [NSLocalizedDescriptionKey: "Không thể kết nối tìm kiếm YouTube."])
        }

        if let rootJSON = extractBalancedJSON(from: html, markers: ["var ytInitialData = ", "window[\"ytInitialData\"] = ", "ytInitialData = "]) {
            var found: [YouTubeChannelSearchResult] = []
            var seenIDs = Set<String>()
            collectChannelRenderers(from: rootJSON, into: &found, seen: &seenIDs, limit: limit)
            if !found.isEmpty {
                return found
            }
        }

        // Fallback regex scan if YouTube layout changed
        return fallbackRegexChannelSearch(html: html, limit: limit)
    }

    static func resolveDirectChannel(input: String) async throws -> YouTubeChannelSearchResult {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetURL: URL?
        if let directUC = YouTubeValidator.extractChannelID(from: trimmed) {
            targetURL = URL(string: "https://www.youtube.com/channel/\(directUC)")
        } else if let url = URL(string: trimmed), isAllowedYouTubeURL(url) {
            targetURL = url
        } else if trimmed.hasPrefix("@") {
            let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trimmed
            targetURL = URL(string: "https://www.youtube.com/\(encoded)")
        } else {
            targetURL = nil
        }

        guard let finalURL = targetURL else {
            throw NSError(domain: "BapBoSearch", code: -2, userInfo: [NSLocalizedDescriptionKey: "Chỉ hỗ trợ đường dẫn kênh YouTube hợp lệ."])
        }

        var req = URLRequest(url: finalURL)
        req.setValue(desktopUserAgent, forHTTPHeaderField: "User-Agent")
        let (data, _) = try await session.data(for: req)
        guard let html = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "BapBoSearch", code: -3, userInfo: [NSLocalizedDescriptionKey: "Không đọc được trang kênh."])
        }

        if let rootJSON = extractBalancedJSON(from: html, markers: ["var ytInitialData = ", "window[\"ytInitialData\"] = ", "ytInitialData = "]),
           let meta = ((rootJSON as? [String: Any])?["metadata"] as? [String: Any])?["channelMetadataRenderer"] as? [String: Any],
           let cid = meta["externalId"] as? String,
           YouTubeValidator.isValidChannelID(cid) {
            let title = (meta["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? cid
            let desc = (meta["description"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let channelUrl = (meta["channelUrl"] as? String) ?? finalURL.absoluteString
            let avatarURL = extractBestThumbnailURL(from: meta["avatar"])
            return YouTubeChannelSearchResult(
                id: cid,
                title: title,
                handleOrUrl: channelUrl,
                subscriberText: "YouTube Channel",
                descriptionSnippet: String(desc.prefix(140)),
                avatarURL: avatarURL,
                suggestedCategory: VideoAutoCategorizer.inferChannelCategory(title: title, description: desc)
            )
        }

        if let cid = YouTubeValidator.extractChannelID(from: html) {
            return YouTubeChannelSearchResult(
                id: cid,
                title: trimmed.replacingOccurrences(of: "@", with: ""),
                handleOrUrl: finalURL.absoluteString,
                subscriberText: cid,
                descriptionSnippet: "",
                avatarURL: nil,
                suggestedCategory: VideoAutoCategorizer.inferChannelCategory(title: trimmed)
            )
        }

        throw NSError(domain: "BapBoSearch", code: -4, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy mã kênh (UC...)."])
    }

    // MARK: - RSS Feed Sync with Automatic Video Categorization

    static func fetchLatestVideos(
        for channel: ManagedChannel,
        defaultStatus: VideoApprovalStatus,
        autoCategorize: Bool,
        limit: Int = 15
    ) async throws -> [ManagedVideo] {
        guard let rssURL = channel.rssURL else {
            throw NSError(domain: "BapBoSync", code: -5, userInfo: [NSLocalizedDescriptionKey: "URL RSS không hợp lệ."])
        }

        let (data, response) = try await session.data(from: rssURL)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "BapBoSync", code: -6, userInfo: [NSLocalizedDescriptionKey: "Kênh chưa phản hồi dữ liệu mới."])
        }

        let parsed = YouTubeRSSParser().parse(data: data).prefix(limit)
        return parsed.map { entry in
            let categories: [LearningCategory]
            if autoCategorize {
                categories = VideoAutoCategorizer.classifyVideo(
                    title: entry.title,
                    description: entry.description,
                    channelName: channel.name,
                    fallback: channel.category
                )
            } else {
                categories = [channel.category]
            }

            return ManagedVideo(
                id: entry.videoId,
                channelId: channel.id,
                channelName: channel.name,
                title: entry.title,
                descriptionSnippet: String(entry.description.prefix(240)),
                categories: categories,
                durationText: entry.isShort ? "SHORTS" : "HD",
                publishedText: entry.publishedText,
                status: defaultStatus,
                isShort: entry.isShort
            )
        }
    }

    // MARK: - Robust JSON Extraction & Recursive Channel Renderer Parser

    private static func extractBalancedJSON(from html: String, markers: [String]) -> Any? {
        for marker in markers {
            guard let markerRange = html.range(of: marker) else { continue }
            var idx = markerRange.upperBound
            while idx < html.endIndex && html[idx] != "{" {
                idx = html.index(after: idx)
            }
            guard idx < html.endIndex else { continue }

            let startIdx = idx
            var depth = 0
            var inString = false
            var escaped = false

            while idx < html.endIndex {
                let ch = html[idx]
                if inString {
                    if escaped {
                        escaped = false
                    } else if ch == "\\" {
                        escaped = true
                    } else if ch == "\"" {
                        inString = false
                    }
                } else {
                    if ch == "\"" {
                        inString = true
                    } else if ch == "{" {
                        depth += 1
                    } else if ch == "}" {
                        depth -= 1
                        if depth == 0 {
                            let endIdx = html.index(after: idx)
                            let jsonStr = String(html[startIdx..<endIdx])
                            if let data = jsonStr.data(using: .utf8),
                               let obj = try? JSONSerialization.jsonObject(with: data) {
                                return obj
                            }
                            break
                        }
                    }
                }
                idx = html.index(after: idx)
            }
        }
        return nil
    }

    private static func collectChannelRenderers(
        from node: Any,
        into results: inout [YouTubeChannelSearchResult],
        seen: inout Set<String>,
        limit: Int
    ) {
        guard results.count < limit else { return }

        if let dict = node as? [String: Any] {
            if let renderer = (dict["channelRenderer"] as? [String: Any]) ?? (dict["compactChannelRenderer"] as? [String: Any]) {
                if let item = parseChannelRenderer(renderer), !seen.contains(item.id) {
                    seen.insert(item.id)
                    results.append(item)
                }
                return
            }
            for value in dict.values {
                collectChannelRenderers(from: value, into: &results, seen: &seen, limit: limit)
                if results.count >= limit { return }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectChannelRenderers(from: element, into: &results, seen: &seen, limit: limit)
                if results.count >= limit { return }
            }
        }
    }

    private static func parseChannelRenderer(_ r: [String: Any]) -> YouTubeChannelSearchResult? {
        guard let cid = r["channelId"] as? String, YouTubeValidator.isValidChannelID(cid) else {
            return nil
        }

        let title = extractText(r["title"]) ?? cid
        let subA = extractText(r["subscriberCountText"]) ?? ""
        let subB = extractText(r["videoCountText"]) ?? ""
        let desc = extractText(r["descriptionSnippet"]) ?? ""
        let avatarURL = extractBestThumbnailURL(from: r["thumbnail"])

        let metaParts = [subA, subB].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let subscriberInfo = metaParts.joined(separator: " • ")

        var canonicalUrl = "https://www.youtube.com/channel/\(cid)"
        if let nav = r["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any],
           let path = browse["canonicalBaseUrl"] as? String, !path.isEmpty {
            canonicalUrl = "https://www.youtube.com\(path)"
        }

        return YouTubeChannelSearchResult(
            id: cid,
            title: title,
            handleOrUrl: canonicalUrl,
            subscriberText: subscriberInfo.isEmpty ? "YouTube Channel" : subscriberInfo,
            descriptionSnippet: desc,
            avatarURL: avatarURL,
            suggestedCategory: VideoAutoCategorizer.inferChannelCategory(title: title, description: desc)
        )
    }

    private static func extractText(_ obj: Any?) -> String? {
        guard let dict = obj as? [String: Any] else { return nil }
        if let simple = dict["simpleText"] as? String {
            return simple.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let runs = dict["runs"] as? [[String: Any]] {
            let joined = runs.compactMap { $0["text"] as? String }.joined()
            return joined.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    private static func extractBestThumbnailURL(from obj: Any?) -> String? {
        guard let dict = obj as? [String: Any],
              let thumbs = dict["thumbnails"] as? [[String: Any]],
              let raw = (thumbs.last?["url"] as? String) ?? (thumbs.first?["url"] as? String) else {
            return nil
        }
        if raw.hasPrefix("//") {
            return "https:\(raw)"
        }
        return raw
    }

    private static let fallbackChannelRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #""channelId":"(UC[a-zA-Z0-9_-]{18,30})","title":\{"simpleText":"([^"]+)""#
    )

    private static func isAllowedYouTubeURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = url.host?.lowercased() else {
            return false
        }
        return host == "youtube.com"
            || host == "www.youtube.com"
            || host == "m.youtube.com"
            || host == "youtu.be"
    }

    private static func fallbackRegexChannelSearch(html: String, limit: Int) -> [YouTubeChannelSearchResult] {
        guard let regex = fallbackChannelRegex else { return [] }
        let matches = regex.matches(in: html, range: NSRange(html.startIndex..., in: html))
        var results: [YouTubeChannelSearchResult] = []
        var seen = Set<String>()

        for m in matches {
            guard results.count < limit,
                  let r1 = Range(m.range(at: 1), in: html),
                  let r2 = Range(m.range(at: 2), in: html) else { continue }
            let cid = String(html[r1])
            let title = String(html[r2])
            if YouTubeValidator.isValidChannelID(cid), !seen.contains(cid) {
                seen.insert(cid)
                results.append(
                    YouTubeChannelSearchResult(
                        id: cid,
                        title: title,
                        handleOrUrl: "https://www.youtube.com/channel/\(cid)",
                        subscriberText: "YouTube Channel",
                        descriptionSnippet: "",
                        avatarURL: nil,
                        suggestedCategory: VideoAutoCategorizer.inferChannelCategory(title: title)
                    )
                )
            }
        }
        return results
    }
}
