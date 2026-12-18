import Foundation

// MARK: - Real-Time YouTube Channel Search, Full Channel Videos & Playlist Fetcher (Zero API Key)

private struct ParsedRSSEntry {
    let videoId: String
    let title: String
    let description: String
    let publishedText: String
    let isShort: Bool
}

private struct ParsedRSSFeed {
    let feedTitle: String
    let entries: [ParsedRSSEntry]
}

private final class YouTubeRSSParser: NSObject, XMLParserDelegate {
    private var entries: [ParsedRSSEntry] = []
    private var feedTitle = ""
    private var inEntry = false
    private var currentElement = ""
    private var currentVideoId = ""
    private var currentTitle = ""
    private var currentDescription = ""
    private var currentPublished = ""
    private var currentLinkIsShort = false

    func parse(data: Data) -> ParsedRSSFeed {
        entries = []
        feedTitle = ""
        inEntry = false
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.shouldProcessNamespaces = false
        parser.parse()
        return ParsedRSSFeed(
            feedTitle: feedTitle.trimmingCharacters(in: .whitespacesAndNewlines),
            entries: entries
        )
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
        if !inEntry {
            if currentElement == "title" && feedTitle.count < 160 {
                feedTitle += string
            }
            return
        }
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

struct FetchedYouTubePlaylist: Sendable {
    let playlistId: String
    let title: String
    let videos: [ManagedVideo]
}

private struct ParsedHTMLVideoItem {
    let videoId: String
    let title: String
    let durationText: String
    let snippet: String
    let isShort: Bool
}

enum YouTubeSyncService {
    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 14
        cfg.timeoutIntervalForResource = 24
        return URLSession(configuration: cfg)
    }()

    private static let desktopUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"

    // MARK: - Live Real-Time YouTube Channel Search

    static func searchChannelsLive(query: String, limit: Int = 15) async throws -> [YouTubeChannelSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("@") || YouTubeValidator.isValidChannelID(trimmed) {
            if let direct = try? await resolveDirectChannel(input: trimmed) {
                return [direct]
            }
        }

        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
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

    // MARK: - Full Channel Videos Fetcher (Combines /videos Page Catalog + RSS Feed)

    static func fetchLatestVideos(
        for channel: ManagedChannel,
        defaultStatus: VideoApprovalStatus,
        autoCategorize: Bool,
        limit: Int = 45
    ) async throws -> [ManagedVideo] {
        // Fetch RSS feed and /videos catalog concurrently for broad coverage + accurate dates & durations
        async let rssEntriesTask: [ParsedRSSEntry] = fetchChannelRSSEntries(for: channel)
        async let pageItemsTask: [ParsedHTMLVideoItem] = fetchChannelVideosPageItems(for: channel, limit: limit)

        let rssEntries = await rssEntriesTask
        let pageItems = await pageItemsTask

        if rssEntries.isEmpty && pageItems.isEmpty {
            throw NSError(domain: "BapBoSync", code: -6, userInfo: [NSLocalizedDescriptionKey: "Kênh chưa phản hồi dữ liệu mới."])
        }

        let rssById = Dictionary(uniqueKeysWithValues: rssEntries.map { ($0.videoId, $0) })
        let pageById = Dictionary(uniqueKeysWithValues: pageItems.map { ($0.videoId, $0) })

        var orderedIDs: [String] = []
        var seen = Set<String>()

        // Put RSS newest uploads first (preserves exact recent upload order), then append full /videos catalog
        for e in rssEntries where !seen.contains(e.videoId) {
            seen.insert(e.videoId)
            orderedIDs.append(e.videoId)
        }
        for p in pageItems where !seen.contains(p.videoId) && orderedIDs.count < limit {
            seen.insert(p.videoId)
            orderedIDs.append(p.videoId)
        }

        let today = currentDateStamp()
        var results: [ManagedVideo] = []
        for (idx, vid) in orderedIDs.prefix(limit).enumerated() {
            let rss = rssById[vid]
            let page = pageById[vid]
            let title = (page?.title.isEmpty == false ? page?.title : rss?.title) ?? vid
            let desc = (rss?.description.isEmpty == false ? rss?.description : page?.snippet) ?? ""
            let isShort = (rss?.isShort ?? false) || (page?.isShort ?? false) || YouTubeValidator.looksLikeShortMetadata(title: title, description: desc)
            let duration: String
            if let pd = page?.durationText, !pd.isEmpty {
                duration = pd
            } else {
                duration = isShort ? "SHORTS" : "HD"
            }

            // Preserve stable ordering for catalog videos beyond RSS 15-entry window
            let published: String
            if let rp = rss?.publishedText, !rp.isEmpty {
                published = rp
            } else {
                // Synthetic descending sort key older than recent RSS entries so newest always stay on top
                let rank = max(1, 99 - idx)
                published = "2020-01-\(String(format: "%02d", min(28, max(1, rank % 28 + 1))))"
                _ = today
            }

            let categories: [LearningCategory]
            if autoCategorize {
                categories = VideoAutoCategorizer.classifyVideo(
                    title: title,
                    description: desc,
                    channelName: channel.name,
                    fallback: channel.category
                )
            } else {
                categories = [channel.category]
            }

            results.append(
                ManagedVideo(
                    id: vid,
                    channelId: channel.id,
                    channelName: channel.name,
                    title: title,
                    descriptionSnippet: String(desc.prefix(240)),
                    categories: categories,
                    durationText: duration,
                    publishedText: published,
                    status: defaultStatus,
                    isShort: isShort,
                    playlistId: nil,
                    isManualAdded: false
                )
            )
        }
        return results
    }

    // MARK: - YouTube Playlist Video Fetcher (Primary /playlist ytInitialData + RSS Fallback)

    static func fetchPlaylistVideos(
        playlistId: String,
        for channel: ManagedChannel,
        autoCategorize: Bool,
        limit: Int = 80
    ) async throws -> FetchedYouTubePlaylist {
        let cleanId = playlistId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanId.isEmpty else {
            throw NSError(domain: "BapBoPlaylist", code: -10, userInfo: [NSLocalizedDescriptionKey: "Mã Playlist không hợp lệ."])
        }

        // 1. Primary: Parse full YouTube Playlist HTML page (supports up to 80-100 videos with real durations)
        if let playlistURL = URL(string: "https://www.youtube.com/playlist?list=\(cleanId)") {
            var req = URLRequest(url: playlistURL)
            req.setValue(desktopUserAgent, forHTTPHeaderField: "User-Agent")
            req.setValue("vi-VN,vi;q=0.9,en-US;q=0.8,en;q=0.7", forHTTPHeaderField: "Accept-Language")

            if let (data, response) = try? await session.data(for: req),
               let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
               let html = String(data: data, encoding: .utf8),
               let rootJSON = extractBalancedJSON(from: html, markers: ["var ytInitialData = ", "window[\"ytInitialData\"] = ", "ytInitialData = "]) {
                let parsedTitle = extractPlaylistTitle(from: rootJSON) ?? "Playlist \(channel.name)"
                var items: [ParsedHTMLVideoItem] = []
                var seen = Set<String>()
                collectPlaylistVideoRenderers(from: rootJSON, into: &items, seen: &seen, limit: limit)

                if !items.isEmpty {
                    let today = currentDateStamp()
                    let videos = items.map { item -> ManagedVideo in
                        let cats: [LearningCategory]
                        if autoCategorize {
                            cats = VideoAutoCategorizer.classifyVideo(
                                title: item.title,
                                description: item.snippet,
                                channelName: channel.name,
                                fallback: channel.category
                            )
                        } else {
                            cats = [channel.category]
                        }
                        return ManagedVideo(
                            id: item.videoId,
                            channelId: channel.id,
                            channelName: channel.name,
                            title: item.title,
                            descriptionSnippet: item.snippet.isEmpty ? nil : String(item.snippet.prefix(240)),
                            categories: cats,
                            durationText: item.durationText.isEmpty ? (item.isShort ? "SHORTS" : "HD") : item.durationText,
                            publishedText: today,
                            status: .approved,
                            isShort: item.isShort,
                            playlistId: cleanId,
                            isManualAdded: true
                        )
                    }
                    return FetchedYouTubePlaylist(playlistId: cleanId, title: parsedTitle, videos: videos)
                }
            }
        }

        // 2. Fallback: YouTube Playlist RSS Feed
        guard let rssURL = URL(string: "https://www.youtube.com/feeds/videos.xml?playlist_id=\(cleanId)") else {
            throw NSError(domain: "BapBoPlaylist", code: -11, userInfo: [NSLocalizedDescriptionKey: "URL Playlist không hợp lệ."])
        }

        let (data, response) = try await session.data(from: rssURL)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "BapBoPlaylist", code: -12, userInfo: [NSLocalizedDescriptionKey: "Không tải được Playlist. Hãy kiểm tra Playlist có ở chế độ Công khai (Public) không."])
        }

        let feed = YouTubeRSSParser().parse(data: data)
        guard !feed.entries.isEmpty else {
            throw NSError(domain: "BapBoPlaylist", code: -13, userInfo: [NSLocalizedDescriptionKey: "Playlist trống hoặc không công khai."])
        }

        let title = feed.feedTitle.isEmpty ? "Playlist \(channel.name)" : feed.feedTitle
        let videos = feed.entries.prefix(limit).map { entry -> ManagedVideo in
            let cats: [LearningCategory]
            if autoCategorize {
                cats = VideoAutoCategorizer.classifyVideo(
                    title: entry.title,
                    description: entry.description,
                    channelName: channel.name,
                    fallback: channel.category
                )
            } else {
                cats = [channel.category]
            }
            return ManagedVideo(
                id: entry.videoId,
                channelId: channel.id,
                channelName: channel.name,
                title: entry.title,
                descriptionSnippet: String(entry.description.prefix(240)),
                categories: cats,
                durationText: entry.isShort ? "SHORTS" : "HD",
                publishedText: entry.publishedText,
                status: .approved,
                isShort: entry.isShort,
                playlistId: cleanId,
                isManualAdded: true
            )
        }
        return FetchedYouTubePlaylist(playlistId: cleanId, title: title, videos: videos)
    }

    // MARK: - Internal Channel & Playlist Scraping Helpers

    private static func fetchChannelRSSEntries(for channel: ManagedChannel) async -> [ParsedRSSEntry] {
        guard let rssURL = channel.rssURL else { return [] }
        do {
            let (data, response) = try await session.data(from: rssURL)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return []
            }
            return YouTubeRSSParser().parse(data: data).entries
        } catch {
            return []
        }
    }

    private static func fetchChannelVideosPageItems(for channel: ManagedChannel, limit: Int) async -> [ParsedHTMLVideoItem] {
        guard let pageURL = channel.videosPageURL else { return [] }
        var req = URLRequest(url: pageURL)
        req.setValue(desktopUserAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("vi-VN,vi;q=0.9,en-US;q=0.8,en;q=0.7", forHTTPHeaderField: "Accept-Language")

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let html = String(data: data, encoding: .utf8),
                  let rootJSON = extractBalancedJSON(from: html, markers: ["var ytInitialData = ", "window[\"ytInitialData\"] = ", "ytInitialData = "]) else {
                return []
            }
            var items: [ParsedHTMLVideoItem] = []
            var seen = Set<String>()
            collectChannelVideoRenderers(from: rootJSON, into: &items, seen: &seen, limit: limit)
            return items
        } catch {
            return []
        }
    }

    private static func extractPlaylistTitle(from rootJSON: Any) -> String? {
        guard let dict = rootJSON as? [String: Any] else { return nil }
        if let meta = dict["metadata"] as? [String: Any],
           let pmr = meta["playlistMetadataRenderer"] as? [String: Any],
           let title = pmr["title"] as? String,
           !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let header = dict["header"] as? [String: Any],
           let phr = header["playlistHeaderRenderer"] as? [String: Any],
           let title = extractText(phr["title"]),
           !title.isEmpty {
            return title
        }
        return nil
    }

    private static func collectPlaylistVideoRenderers(
        from node: Any,
        into results: inout [ParsedHTMLVideoItem],
        seen: inout Set<String>,
        limit: Int
    ) {
        guard results.count < limit else { return }
        if let dict = node as? [String: Any] {
            if let r = dict["playlistVideoRenderer"] as? [String: Any] {
                if let item = parseVideoRendererDict(r), !seen.contains(item.videoId) {
                    seen.insert(item.videoId)
                    results.append(item)
                }
                return
            }
            for value in dict.values {
                collectPlaylistVideoRenderers(from: value, into: &results, seen: &seen, limit: limit)
                if results.count >= limit { return }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectPlaylistVideoRenderers(from: element, into: &results, seen: &seen, limit: limit)
                if results.count >= limit { return }
            }
        }
    }

    private static func collectChannelVideoRenderers(
        from node: Any,
        into results: inout [ParsedHTMLVideoItem],
        seen: inout Set<String>,
        limit: Int
    ) {
        guard results.count < limit else { return }
        if let dict = node as? [String: Any] {
            if let r = (dict["videoRenderer"] as? [String: Any]) ?? (dict["gridVideoRenderer"] as? [String: Any]) {
                if let item = parseVideoRendererDict(r), !seen.contains(item.videoId) {
                    seen.insert(item.videoId)
                    results.append(item)
                }
                return
            }
            for value in dict.values {
                collectChannelVideoRenderers(from: value, into: &results, seen: &seen, limit: limit)
                if results.count >= limit { return }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectChannelVideoRenderers(from: element, into: &results, seen: &seen, limit: limit)
                if results.count >= limit { return }
            }
        }
    }

    private static func parseVideoRendererDict(_ r: [String: Any]) -> ParsedHTMLVideoItem? {
        guard let vid = r["videoId"] as? String, YouTubeValidator.isValidVideoID(vid) else {
            return nil
        }
        guard let title = extractText(r["title"]), !title.isEmpty else {
            return nil
        }
        let duration = extractText(r["lengthText"]) ?? ""
        let snippet = extractText(r["descriptionSnippet"]) ?? ""
        let isShortDuration = looksLikeShortDuration(duration)
        let isShortMeta = YouTubeValidator.looksLikeShortMetadata(title: title, description: snippet)
        return ParsedHTMLVideoItem(
            videoId: vid,
            title: title,
            durationText: duration,
            snippet: snippet,
            isShort: isShortMeta || isShortDuration
        )
    }

    private static func looksLikeShortDuration(_ text: String) -> Bool {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        if parts.count == 2 && parts[0] == 0 && parts[1] > 0 && parts[1] <= 59 {
            return true
        }
        return false
    }

    private static let dateStampFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func currentDateStamp() -> String {
        dateStampFormatter.string(from: Date())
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
        var resolved = raw.hasPrefix("//") ? "https:\(raw)" : raw
        if resolved.contains("yt3.ggpht.com") || resolved.contains("yt3.googleusercontent.com") {
            resolved = resolved
                .replacingOccurrences(of: "=s68-", with: "=s240-")
                .replacingOccurrences(of: "=s88-", with: "=s240-")
                .replacingOccurrences(of: "=s176-", with: "=s240-")
        }
        return resolved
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
            || host == "music.youtube.com"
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
