import Foundation

// MARK: - Real-Time YouTube Channel Search, Full Channel Videos & Playlist Fetcher (InnerTube + HTML + RSS)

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

private struct ParsedYouTubeVideoItem {
    let videoId: String
    let title: String
    let durationText: String
    let snippet: String
    let isShort: Bool
}

enum YouTubeSyncService {
    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.timeoutIntervalForRequest = 14
        cfg.timeoutIntervalForResource = 28
        return URLSession(configuration: cfg)
    }()

    private static let desktopUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
    private static let consentCookie = "SOCS=CAI; CONSENT=YES+cb"
    private static let innerTubeBrowseURL = URL(string: "https://www.youtube.com/youtubei/v1/browse?prettyPrint=false")
    private static let innerTubePlayerURL = URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false")
    private static let innerTubeClientVersion = "2.20250301.00.00"
    private static let channelVideosTabParams = "EgZ2aWRlb3PyBgQKAjoA"
    private static let channelPlaylistsTabParams = "EglwbGF5bGlzdHPyBgQKAkIA"
    private static let channelPlaylistsTabParamsAlt = "EglwbGF5bGlzdHM="


    // MARK: - Live Video Caption Tracks Fetcher (InnerTube /player -> Reliable Real Subtitle List)

    struct FetchedCaptionTrack: Sendable, Equatable {
        let languageCode: String
        let displayName: String
        let isAutoGenerated: Bool
        let isTranslatable: Bool
    }

    static func fetchCaptionTracks(for videoId: String) async -> [FetchedCaptionTrack] {
        guard YouTubeValidator.isValidVideoID(videoId),
              let url = innerTubePlayerURL else { return [] }

        let body: [String: Any] = [
            "context": innerTubeContext(),
            "videoId": videoId
        ]
        guard let jsonData = try? JSONSerialization.data(withJSONObject: body) else { return [] }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        req.httpMethod = "POST"
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        req.httpBody = jsonData
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(desktopUserAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("https://www.youtube.com", forHTTPHeaderField: "Origin")
        req.setValue("https://www.youtube.com/watch?v=\(videoId)", forHTTPHeaderField: "Referer")
        req.setValue("1", forHTTPHeaderField: "X-YouTube-Client-Name")
        req.setValue(innerTubeClientVersion, forHTTPHeaderField: "X-YouTube-Client-Version")
        req.setValue("vi-VN,vi;q=0.9,en-US;q=0.8,en;q=0.7", forHTTPHeaderField: "Accept-Language")
        req.setValue(consentCookie, forHTTPHeaderField: "Cookie")

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let captions = root["captions"] as? [String: Any],
                  let renderer = captions["playerCaptionsTracklistRenderer"] as? [String: Any],
                  let rawTracks = renderer["captionTracks"] as? [[String: Any]] else {
                return []
            }

            var seen = Set<String>()
            var out: [FetchedCaptionTrack] = []
            for track in rawTracks {
                guard let code = track["languageCode"] as? String, !code.isEmpty else { continue }
                let kind = (track["kind"] as? String) ?? ""
                let isASR = (kind.lowercased() == "asr")
                let key = "\(code)_\(isASR ? "asr" : "man")"
                guard seen.insert(key).inserted else { continue }

                let rawName = extractText(track["name"]) ?? code.uppercased()
                let isTranslatable = (track["isTranslatable"] as? Bool) ?? false
                out.append(
                    FetchedCaptionTrack(
                        languageCode: code,
                        displayName: rawName,
                        isAutoGenerated: isASR,
                        isTranslatable: isTranslatable
                    )
                )
            }
            return out
        } catch {
            return []
        }
    }


    // MARK: - Unrestricted Live YouTube Video + Channel Search (For Parent Profile)

    static func searchYouTubeLive(
        query: String,
        limitVideos: Int = 28,
        limitChannels: Int = 6
    ) async throws -> LiveYouTubeSearchBundle {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return LiveYouTubeSearchBundle(channels: [], videos: [])
        }

        // Direct YouTube video URL / ID paste support
        if let directVidId = YouTubeValidator.extractVideoID(from: trimmed) {
            let directVideo = ManagedVideo(
                id: directVidId,
                channelId: "direct_\(directVidId)",
                channelName: "YouTube",
                title: trimmed.hasPrefix("http") ? "YouTube Video (\(directVidId))" : trimmed,
                descriptionSnippet: nil,
                categories: [.world],
                durationText: "HD",
                publishedText: currentDateStamp(),
                status: .approved,
                isShort: YouTubeValidator.isShortURL(trimmed),
                playlistId: nil,
                isManualAdded: true
            )
            return LiveYouTubeSearchBundle(channels: [], videos: [directVideo])
        }

        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        guard let url = URL(string: "https://www.youtube.com/results?search_query=\(encoded)") else {
            return LiveYouTubeSearchBundle(channels: [], videos: [])
        }

        let html = try await fetchDesktopHTML(from: url)
        var foundChannels: [YouTubeChannelSearchResult] = []
        var seenChannelIDs = Set<String>()
        var foundVideos: [ManagedVideo] = []
        var seenVideoIDs = Set<String>()

        if let rootJSON = extractBalancedJSON(from: html, markers: ["var ytInitialData = ", "window[\"ytInitialData\"] = ", "ytInitialData = "]) {
            collectChannelRenderers(from: rootJSON, into: &foundChannels, seen: &seenChannelIDs, limit: limitChannels)
            collectLiveSearchVideos(from: rootJSON, into: &foundVideos, seen: &seenVideoIDs, limit: limitVideos)
        }

        return LiveYouTubeSearchBundle(channels: foundChannels, videos: foundVideos)
    }

    private static func collectLiveSearchVideos(
        from node: Any,
        into results: inout [ManagedVideo],
        seen: inout Set<String>,
        limit: Int,
        depth: Int = 0
    ) {
        guard results.count < limit, depth < 48 else { return }
        if let dict = node as? [String: Any] {
            if let r = (dict["videoRenderer"] as? [String: Any])
                ?? (dict["compactVideoRenderer"] as? [String: Any]) {
                if let vid = parseLiveSearchVideoRenderer(r), !seen.contains(vid.id) {
                    seen.insert(vid.id)
                    results.append(vid)
                }
                return
            }
            for value in dict.values {
                collectLiveSearchVideos(from: value, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectLiveSearchVideos(from: element, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        }
    }

    private static func parseLiveSearchVideoRenderer(_ r: [String: Any]) -> ManagedVideo? {
        guard let vid = r["videoId"] as? String, YouTubeValidator.isValidVideoID(vid),
              let title = extractText(r["title"]), !title.isEmpty else {
            return nil
        }
        let duration = extractText(r["lengthText"]) ?? "HD"
        let published = extractText(r["publishedTimeText"]) ?? currentDateStamp()

        var channelName = extractText(r["ownerText"]) ?? extractText(r["longBylineText"]) ?? "YouTube"
        if channelName.isEmpty { channelName = "YouTube" }

        var channelId = ""
        for key in ["ownerText", "longBylineText", "shortBylineText"] {
            if let ownerObj = r[key] as? [String: Any],
               let runs = ownerObj["runs"] as? [[String: Any]],
               let first = runs.first,
               let nav = first["navigationEndpoint"] as? [String: Any],
               let browse = nav["browseEndpoint"] as? [String: Any],
               let bid = browse["browseId"] as? String,
               YouTubeValidator.isValidChannelID(bid) {
                channelId = bid
                break
            }
        }
        if channelId.isEmpty {
            channelId = "yt_\(vid)"
        }

        var isShort = YouTubeValidator.looksLikeShortMetadata(title: title, description: nil)
        if let nav = r["navigationEndpoint"] as? [String: Any], nav["reelWatchEndpoint"] != nil {
            isShort = true
        }

        let cats = VideoAutoCategorizer.classifyVideo(title: title, description: nil, channelName: channelName, fallback: .world)

        return ManagedVideo(
            id: vid,
            channelId: channelId,
            channelName: channelName,
            title: title,
            descriptionSnippet: nil,
            categories: cats,
            durationText: duration.isEmpty ? (isShort ? "SHORTS" : "HD") : duration,
            publishedText: published,
            status: .approved,
            isShort: isShort,
            playlistId: nil,
            isManualAdded: false
        )
    }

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

        let html = try await fetchDesktopHTML(from: url)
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

        let html = try await fetchDesktopHTML(from: finalURL)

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

    // MARK: - Full Channel Videos Fetcher (Tier 1: InnerTube /browse + Pagination -> Tier 2: HTML -> Tier 3: RSS)

    static func fetchLatestVideos(
        for channel: ManagedChannel,
        defaultStatus: VideoApprovalStatus,
        autoCategorize: Bool,
        limit: Int = 80
    ) async throws -> [ManagedVideo] {
        async let rssEntriesTask: [ParsedRSSEntry] = fetchChannelRSSEntries(for: channel)
        async let catalogItemsTask: [ParsedYouTubeVideoItem] = fetchChannelFullCatalog(for: channel, limit: limit)

        let rssEntries = await rssEntriesTask
        let catalogItems = await catalogItemsTask

        if rssEntries.isEmpty && catalogItems.isEmpty {
            throw NSError(domain: "BapBoSync", code: -6, userInfo: [NSLocalizedDescriptionKey: "Kênh chưa phản hồi dữ liệu mới."])
        }

        let rssById = Dictionary(rssEntries.map { ($0.videoId, $0) }, uniquingKeysWith: { first, _ in first })
        let catalogById = Dictionary(catalogItems.map { ($0.videoId, $0) }, uniquingKeysWith: { first, _ in first })

        var orderedIDs: [String] = []
        var seen = Set<String>()

        // Prefer full /videos tab order first (clean 16:9 regular videos), then merge any extra RSS entries
        for item in catalogItems where !seen.contains(item.videoId) && orderedIDs.count < limit {
            seen.insert(item.videoId)
            orderedIDs.append(item.videoId)
        }
        for e in rssEntries where !seen.contains(e.videoId) && orderedIDs.count < limit {
            seen.insert(e.videoId)
            orderedIDs.append(e.videoId)
        }

        let today = currentDateStamp()
        var results: [ManagedVideo] = []
        for (idx, vid) in orderedIDs.prefix(limit).enumerated() {
            let rss = rssById[vid]
            let cat = catalogById[vid]
            let title = (cat?.title.isEmpty == false ? cat?.title : rss?.title) ?? vid
            let desc = (rss?.description.isEmpty == false ? rss?.description : cat?.snippet) ?? ""
            // Only treat as Short if YouTube explicitly flagged it as a Short (NEVER by <60s duration!)
            let isShort = (rss?.isShort ?? false) || (cat?.isShort ?? false)
            let duration: String
            if let d = cat?.durationText, !d.isEmpty {
                duration = d
            } else {
                duration = isShort ? "SHORTS" : "HD"
            }

            // Preserve chronological order cleanly
            let published: String
            if let rp = rss?.publishedText, !rp.isEmpty {
                published = rp
            } else {
                // Descending synthetic date older than current uploads so catalog order stays intact
                let daysBack = 30 + idx
                if let synthetic = Calendar.current.date(byAdding: .day, value: -daysBack, to: Date()) {
                    published = formatDateStamp(synthetic)
                } else {
                    published = today
                }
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
                    descriptionSnippet: desc.isEmpty ? nil : String(desc.prefix(120)),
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

    // MARK: - Direct In-Channel Playlist Browser (InnerTube /playlists Tab + Continuation + HTML Fallback)

    static func fetchChannelPlaylists(
        for channel: ManagedChannel,
        limit: Int = 60
    ) async throws -> [YouTubeChannelPlaylistSummary] {
        var results: [YouTubeChannelPlaylistSummary] = []
        var seen = Set<String>()

        // Tier 1A: InnerTube /browse with official /playlists tab params
        let primaryParamsCandidates = [channelPlaylistsTabParams, channelPlaylistsTabParamsAlt]
        for tabParams in primaryParamsCandidates {
            let body: [String: Any] = [
                "context": innerTubeContext(),
                "browseId": channel.id,
                "params": tabParams
            ]
            if let rootJSON = await postInnerTubeBrowse(body: body) {
                collectChannelPlaylistRenderers(from: rootJSON, into: &results, seen: &seen, limit: limit)

                // If YouTube returned channel tabs with a different dynamic playlists param, follow it once
                if results.isEmpty,
                   let dynamicParams = extractPlaylistsTabParams(from: rootJSON),
                   dynamicParams != tabParams {
                    let dynBody: [String: Any] = [
                        "context": innerTubeContext(),
                        "browseId": channel.id,
                        "params": dynamicParams
                    ]
                    if let dynJSON = await postInnerTubeBrowse(body: dynBody) {
                        collectChannelPlaylistRenderers(from: dynJSON, into: &results, seen: &seen, limit: limit)
                        if results.count < limit, let tok = extractContinuationToken(from: dynJSON) {
                            await appendChannelPlaylistContinuation(token: tok, into: &results, seen: &seen, limit: limit, maxPages: 1)
                        }
                    }
                } else if results.count < limit, let tok = extractContinuationToken(from: rootJSON) {
                    await appendChannelPlaylistContinuation(token: tok, into: &results, seen: &seen, limit: limit, maxPages: 1)
                }

                if !results.isEmpty {
                    return results
                }
            }
        }

        // Tier 1B: Query Channel root (no params) to discover dynamic /playlists tab params
        let rootBody: [String: Any] = [
            "context": innerTubeContext(),
            "browseId": channel.id
        ]
        if let rootJSON = await postInnerTubeBrowse(body: rootBody) {
            if let dynParams = extractPlaylistsTabParams(from: rootJSON) {
                let dynBody: [String: Any] = [
                    "context": innerTubeContext(),
                    "browseId": channel.id,
                    "params": dynParams
                ]
                if let dynJSON = await postInnerTubeBrowse(body: dynBody) {
                    collectChannelPlaylistRenderers(from: dynJSON, into: &results, seen: &seen, limit: limit)
                    if results.count < limit, let tok = extractContinuationToken(from: dynJSON) {
                        await appendChannelPlaylistContinuation(token: tok, into: &results, seen: &seen, limit: limit, maxPages: 1)
                    }
                    if !results.isEmpty { return results }
                }
            }
            // Also scan home tab shelves for playlist cards if channel has no dedicated Playlists tab
            collectChannelPlaylistRenderers(from: rootJSON, into: &results, seen: &seen, limit: limit)
            if !results.isEmpty { return results }
        }

        // Tier 2: Desktop HTML /channel/<UC...>/playlists with consent cookies
        if let playlistsURL = channel.playlistsPageURL,
           let html = try? await fetchDesktopHTML(from: playlistsURL),
           let rootJSON = extractBalancedJSON(from: html, markers: ["var ytInitialData = ", "window[\"ytInitialData\"] = ", "ytInitialData = "]) {
            collectChannelPlaylistRenderers(from: rootJSON, into: &results, seen: &seen, limit: limit)
            if results.count < limit, let tok = extractContinuationToken(from: rootJSON) {
                await appendChannelPlaylistContinuation(token: tok, into: &results, seen: &seen, limit: limit, maxPages: 1)
            }
        }

        return results
    }

    private static func appendChannelPlaylistContinuation(
        token: String,
        into results: inout [YouTubeChannelPlaylistSummary],
        seen: inout Set<String>,
        limit: Int,
        maxPages: Int
    ) async {
        var currentToken: String? = token
        var page = 0
        while let tok = currentToken, !tok.isEmpty, results.count < limit, page < maxPages {
            page += 1
            let body: [String: Any] = [
                "context": innerTubeContext(),
                "continuation": tok
            ]
            guard let pageJSON = await postInnerTubeBrowse(body: body) else { break }
            let before = results.count
            collectChannelPlaylistRenderers(from: pageJSON, into: &results, seen: &seen, limit: limit)
            if results.count == before { break }
            let nextTok = extractContinuationToken(from: pageJSON)
            currentToken = (nextTok == tok) ? nil : nextTok
        }
    }

    private static func extractPlaylistsTabParams(from node: Any, depth: Int = 0) -> String? {
        guard depth < 24 else { return nil }
        if let dict = node as? [String: Any] {
            if let tab = dict["tabRenderer"] as? [String: Any],
               let endpoint = tab["endpoint"] as? [String: Any],
               let browse = endpoint["browseEndpoint"] as? [String: Any],
               let canonical = browse["canonicalBaseUrl"] as? String,
               canonical.lowercased().hasSuffix("/playlists"),
               let params = browse["params"] as? String,
               !params.isEmpty {
                return params
            }
            for value in dict.values {
                if let found = extractPlaylistsTabParams(from: value, depth: depth + 1) {
                    return found
                }
            }
        } else if let array = node as? [Any] {
            for element in array {
                if let found = extractPlaylistsTabParams(from: element, depth: depth + 1) {
                    return found
                }
            }
        }
        return nil
    }

    private static func collectChannelPlaylistRenderers(
        from node: Any,
        into results: inout [YouTubeChannelPlaylistSummary],
        seen: inout Set<String>,
        limit: Int,
        depth: Int = 0
    ) {
        guard results.count < limit, depth < 48 else { return }
        if let dict = node as? [String: Any] {
            if let r = (dict["gridPlaylistRenderer"] as? [String: Any])
                ?? (dict["playlistRenderer"] as? [String: Any])
                ?? (dict["compactPlaylistRenderer"] as? [String: Any]) {
                if let item = parseChannelPlaylistRenderer(r), !seen.contains(item.id) {
                    seen.insert(item.id)
                    results.append(item)
                }
                return
            }
            if let lockup = dict["lockupViewModel"] as? [String: Any] {
                if let item = parsePlaylistLockupViewModel(lockup), !seen.contains(item.id) {
                    seen.insert(item.id)
                    results.append(item)
                }
                return
            }
            for value in dict.values {
                collectChannelPlaylistRenderers(from: value, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectChannelPlaylistRenderers(from: element, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        }
    }

    private static func parseChannelPlaylistRenderer(_ r: [String: Any]) -> YouTubeChannelPlaylistSummary? {
        guard let pid = r["playlistId"] as? String,
              YouTubeValidator.isValidPlaylistID(pid) else {
            return nil
        }
        let title = extractText(r["title"]) ?? pid
        guard !title.isEmpty else { return nil }

        let countText = extractText(r["videoCountText"])
            ?? (r["videoCount"] as? String)
            ?? extractText(r["videoCountShortText"])
            ?? ""

        var thumbURL: String? = nil
        if let thumbs = r["thumbnails"] as? [[String: Any]], let firstObj = thumbs.first {
            thumbURL = extractBestThumbnailURL(from: firstObj)
        }
        if thumbURL == nil {
            thumbURL = extractBestThumbnailURL(from: r["thumbnail"])
        }
        if thumbURL == nil {
            thumbURL = findAnyThumbnailURL(in: r["thumbnailRenderer"])
        }

        return YouTubeChannelPlaylistSummary(
            id: pid,
            title: title,
            videoCountText: countText.trimmingCharacters(in: .whitespacesAndNewlines),
            thumbnailURLString: thumbURL
        )
    }

    private static func parsePlaylistLockupViewModel(_ vm: [String: Any]) -> YouTubeChannelPlaylistSummary? {
        guard let pid = vm["contentId"] as? String,
              YouTubeValidator.isValidPlaylistID(pid) else {
            return nil
        }
        if let cType = vm["contentType"] as? String,
           !cType.uppercased().contains("PLAYLIST") && !cType.uppercased().contains("COURSE") {
            return nil
        }

        let meta = (vm["metadata"] as? [String: Any])?["lockupMetadataViewModel"] as? [String: Any]
        let titleObj = meta?["title"] as? [String: Any]
        let title = (titleObj?["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !title.isEmpty else { return nil }

        let countBadge = findBadgeDurationText(in: vm["contentImage"]) ?? ""
        let thumbURL = findAnyThumbnailURL(in: vm["contentImage"])

        return YouTubeChannelPlaylistSummary(
            id: pid,
            title: title,
            videoCountText: countBadge.trimmingCharacters(in: .whitespacesAndNewlines),
            thumbnailURLString: thumbURL
        )
    }

    private static func findAnyThumbnailURL(in node: Any?, depth: Int = 0) -> String? {
        guard let node = node, depth < 24 else { return nil }
        if let dict = node as? [String: Any] {
            if let sources = dict["sources"] as? [[String: Any]],
               let raw = (sources.last?["url"] as? String) ?? (sources.first?["url"] as? String),
               !raw.isEmpty {
                return raw.hasPrefix("//") ? "https:\(raw)" : raw
            }
            if let thumbs = dict["thumbnails"] as? [[String: Any]],
               let raw = (thumbs.last?["url"] as? String) ?? (thumbs.first?["url"] as? String),
               !raw.isEmpty {
                return raw.hasPrefix("//") ? "https:\(raw)" : raw
            }
            for value in dict.values {
                if let found = findAnyThumbnailURL(in: value, depth: depth + 1) {
                    return found
                }
            }
        } else if let array = node as? [Any] {
            for element in array {
                if let found = findAnyThumbnailURL(in: element, depth: depth + 1) {
                    return found
                }
            }
        }
        return nil
    }

    // MARK: - YouTube Playlist Video Fetcher (Tier 1: InnerTube /browse + Pagination -> Tier 2: HTML -> Tier 3: RSS)

    static func fetchPlaylistVideos(
        playlistId: String,
        for channel: ManagedChannel,
        autoCategorize: Bool,
        limit: Int = 150
    ) async throws -> FetchedYouTubePlaylist {
        let cleanId = playlistId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanId.isEmpty else {
            throw NSError(domain: "BapBoPlaylist", code: -10, userInfo: [NSLocalizedDescriptionKey: "Mã Playlist không hợp lệ."])
        }

        // Tier 1: Direct YouTube InnerTube /browse JSON API (supports up to 100-200 videos via continuation!)
        if let innerTubeResult = await fetchPlaylistViaInnerTube(playlistId: cleanId, limit: limit),
           !innerTubeResult.items.isEmpty {
            let finalTitle = innerTubeResult.title.isEmpty ? "Playlist \(channel.name)" : innerTubeResult.title
            let mapped = mapPlaylistItemsToManagedVideos(
                innerTubeResult.items,
                playlistId: cleanId,
                channel: channel,
                autoCategorize: autoCategorize
            )
            return FetchedYouTubePlaylist(playlistId: cleanId, title: finalTitle, videos: mapped)
        }

        // Tier 2: Desktop HTML /playlist page with consent cookies + continuation
        if let playlistURL = URL(string: "https://www.youtube.com/playlist?list=\(cleanId)"),
           let html = try? await fetchDesktopHTML(from: playlistURL),
           let rootJSON = extractBalancedJSON(from: html, markers: ["var ytInitialData = ", "window[\"ytInitialData\"] = ", "ytInitialData = "]) {
            let parsedTitle = extractPlaylistTitle(from: rootJSON) ?? "Playlist \(channel.name)"
            var items: [ParsedYouTubeVideoItem] = []
            var seen = Set<String>()
            collectPlaylistVideoRenderers(from: rootJSON, into: &items, seen: &seen, limit: limit)

            if items.count < limit, let token = extractContinuationToken(from: rootJSON) {
                await appendInnerTubeContinuation(token: token, isPlaylist: true, into: &items, seen: &seen, limit: limit, maxPages: 2)
            }

            if !items.isEmpty {
                let mapped = mapPlaylistItemsToManagedVideos(
                    items,
                    playlistId: cleanId,
                    channel: channel,
                    autoCategorize: autoCategorize
                )
                return FetchedYouTubePlaylist(playlistId: cleanId, title: parsedTitle, videos: mapped)
            }
        }

        // Tier 3: Official YouTube Playlist RSS Feed Fallback (latest 15 entries)
        guard let rssURL = URL(string: "https://www.youtube.com/feeds/videos.xml?playlist_id=\(cleanId)") else {
            throw NSError(domain: "BapBoPlaylist", code: -11, userInfo: [NSLocalizedDescriptionKey: "URL Playlist không hợp lệ."])
        }

        var plRssReq = URLRequest(url: rssURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 14)
        plRssReq.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        let (data, response) = try await session.data(for: plRssReq)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "BapBoPlaylist", code: -12, userInfo: [NSLocalizedDescriptionKey: "Không tải được Playlist. Hãy kiểm tra Playlist đang để Công khai (Public) hoặc Không công khai (Unlisted)."])
        }

        let feed = YouTubeRSSParser().parse(data: data)
        guard !feed.entries.isEmpty else {
            throw NSError(domain: "BapBoPlaylist", code: -13, userInfo: [NSLocalizedDescriptionKey: "Playlist trống hoặc đang ở chế độ Riêng tư (Private)."])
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
                descriptionSnippet: entry.description.isEmpty ? nil : String(entry.description.prefix(120)),
                categories: cats,
                durationText: entry.isShort ? "SHORTS" : "HD",
                publishedText: entry.publishedText,
                status: .approved,
                isShort: false, // Parent explicitly approved this Playlist -> never hide behind Shorts toggle
                playlistId: cleanId,
                isManualAdded: true
            )
        }
        return FetchedYouTubePlaylist(playlistId: cleanId, title: title, videos: videos)
    }

    // MARK: - InnerTube JSON API Helpers (Pure JSON, Zero HTML Fragility)

    private static func postInnerTubeBrowse(body: [String: Any]) async -> Any? {
        guard let url = innerTubeBrowseURL,
              let jsonData = try? JSONSerialization.data(withJSONObject: body) else {
            return nil
        }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 14)
        req.httpMethod = "POST"
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        req.httpBody = jsonData
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(desktopUserAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("https://www.youtube.com", forHTTPHeaderField: "Origin")
        req.setValue("https://www.youtube.com/", forHTTPHeaderField: "Referer")
        req.setValue("1", forHTTPHeaderField: "X-YouTube-Client-Name")
        req.setValue(innerTubeClientVersion, forHTTPHeaderField: "X-YouTube-Client-Version")
        req.setValue("vi-VN,vi;q=0.9,en-US;q=0.8,en;q=0.7", forHTTPHeaderField: "Accept-Language")
        req.setValue(consentCookie, forHTTPHeaderField: "Cookie")

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            return try? JSONSerialization.jsonObject(with: data)
        } catch {
            return nil
        }
    }

    private static func innerTubeContext() -> [String: Any] {
        [
            "client": [
                "clientName": "WEB",
                "clientVersion": innerTubeClientVersion,
                "hl": "vi",
                "gl": "VN"
            ]
        ]
    }

    private static func fetchPlaylistViaInnerTube(playlistId: String, limit: Int) async -> (title: String, items: [ParsedYouTubeVideoItem])? {
        let browseId = playlistId.hasPrefix("VL") ? playlistId : "VL\(playlistId)"
        let payload: [String: Any] = [
            "context": innerTubeContext(),
            "browseId": browseId
        ]
        guard let rootJSON = await postInnerTubeBrowse(body: payload) else {
            return nil
        }

        let title = extractPlaylistTitle(from: rootJSON) ?? ""
        var items: [ParsedYouTubeVideoItem] = []
        var seen = Set<String>()
        collectPlaylistVideoRenderers(from: rootJSON, into: &items, seen: &seen, limit: limit)

        if items.count < limit, let token = extractContinuationToken(from: rootJSON) {
            await appendInnerTubeContinuation(token: token, isPlaylist: true, into: &items, seen: &seen, limit: limit, maxPages: 2)
        }

        return (title, items)
    }

    private static func fetchChannelFullCatalog(for channel: ManagedChannel, limit: Int) async -> [ParsedYouTubeVideoItem] {
        var items: [ParsedYouTubeVideoItem] = []
        var seen = Set<String>()

        // Tier 1: InnerTube /browse for Channel's /videos tab (+ up to 2 continuation pages = ~90 videos!)
        let payload: [String: Any] = [
            "context": innerTubeContext(),
            "browseId": channel.id,
            "params": channelVideosTabParams
        ]
        if let rootJSON = await postInnerTubeBrowse(body: payload) {
            collectChannelVideoRenderers(from: rootJSON, into: &items, seen: &seen, limit: limit)
            if items.count < limit, let token = extractContinuationToken(from: rootJSON) {
                await appendInnerTubeContinuation(token: token, isPlaylist: false, into: &items, seen: &seen, limit: limit, maxPages: 2)
            }
            if !items.isEmpty {
                return items
            }
        }

        // Tier 2: Desktop HTML /videos page with consent cookie
        guard let pageURL = channel.videosPageURL,
              let html = try? await fetchDesktopHTML(from: pageURL),
              let rootJSON = extractBalancedJSON(from: html, markers: ["var ytInitialData = ", "window[\"ytInitialData\"] = ", "ytInitialData = "]) else {
            return []
        }

        collectChannelVideoRenderers(from: rootJSON, into: &items, seen: &seen, limit: limit)
        if items.count < limit, let token = extractContinuationToken(from: rootJSON) {
            await appendInnerTubeContinuation(token: token, isPlaylist: false, into: &items, seen: &seen, limit: limit, maxPages: 2)
        }
        return items
    }

    private static func appendInnerTubeContinuation(
        token: String,
        isPlaylist: Bool,
        into results: inout [ParsedYouTubeVideoItem],
        seen: inout Set<String>,
        limit: Int,
        maxPages: Int
    ) async {
        var currentToken: String? = token
        var pagesFetched = 0

        while let tok = currentToken, !tok.isEmpty, results.count < limit, pagesFetched < maxPages {
            pagesFetched += 1
            let body: [String: Any] = [
                "context": innerTubeContext(),
                "continuation": tok
            ]
            guard let pageJSON = await postInnerTubeBrowse(body: body) else { break }
            let beforeCount = results.count
            if isPlaylist {
                collectPlaylistVideoRenderers(from: pageJSON, into: &results, seen: &seen, limit: limit)
            } else {
                collectChannelVideoRenderers(from: pageJSON, into: &results, seen: &seen, limit: limit)
            }
            if results.count == beforeCount { break }
            let nextTok = extractContinuationToken(from: pageJSON)
            currentToken = (nextTok == tok) ? nil : nextTok
        }
    }

    private static func mapPlaylistItemsToManagedVideos(
        _ items: [ParsedYouTubeVideoItem],
        playlistId: String,
        channel: ManagedChannel,
        autoCategorize: Bool
    ) -> [ManagedVideo] {
        let now = Date()
        return items.enumerated().map { idx, item in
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
            // Keep playlist track order cleanly descending by date key
            let dateKey: String
            if let d = Calendar.current.date(byAdding: .day, value: -idx, to: now) {
                dateKey = formatDateStamp(d)
            } else {
                dateKey = currentDateStamp()
            }
            return ManagedVideo(
                id: item.videoId,
                channelId: channel.id,
                channelName: channel.name,
                title: item.title,
                descriptionSnippet: item.snippet.isEmpty ? nil : String(item.snippet.prefix(120)),
                categories: cats,
                durationText: item.durationText.isEmpty ? "HD" : item.durationText,
                publishedText: dateKey,
                status: .approved,
                isShort: false, // Parent explicitly approved this Playlist -> never hide behind Shorts toggle
                playlistId: playlistId,
                isManualAdded: true
            )
        }
    }

    // MARK: - Internal HTML & RSS Helpers

    private static func fetchDesktopHTML(from url: URL) async throws -> String {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 14)
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        req.setValue(desktopUserAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("vi-VN,vi;q=0.9,en-US;q=0.8,en;q=0.7", forHTTPHeaderField: "Accept-Language")
        req.setValue(consentCookie, forHTTPHeaderField: "Cookie")

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let html = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "BapBoSearch", code: -1, userInfo: [NSLocalizedDescriptionKey: "Không thể kết nối tới YouTube."])
        }
        return html
    }

    private static func fetchChannelRSSEntries(for channel: ManagedChannel) async -> [ParsedRSSEntry] {
        guard let rssURL = channel.rssURL else { return [] }
        do {
            var req = URLRequest(url: rssURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 14)
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return []
            }
            return YouTubeRSSParser().parse(data: data).entries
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
        if let header = dict["header"] as? [String: Any] {
            if let phr = header["playlistHeaderRenderer"] as? [String: Any],
               let title = extractText(phr["title"]), !title.isEmpty {
                return title
            }
            if let pgh = header["pageHeaderRenderer"] as? [String: Any],
               let title = pgh["pageTitle"] as? String, !title.isEmpty {
                return title.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return nil
    }

    private static func extractContinuationToken(from node: Any, depth: Int = 0) -> String? {
        guard depth < 48 else { return nil }
        if let dict = node as? [String: Any] {
            if let cir = dict["continuationItemRenderer"] as? [String: Any],
               let endpoint = cir["continuationEndpoint"] as? [String: Any],
               let cmd = endpoint["continuationCommand"] as? [String: Any],
               let token = cmd["token"] as? String,
               !token.isEmpty {
                return token
            }
            for value in dict.values {
                if let found = extractContinuationToken(from: value, depth: depth + 1) {
                    return found
                }
            }
        } else if let array = node as? [Any] {
            for element in array {
                if let found = extractContinuationToken(from: element, depth: depth + 1) {
                    return found
                }
            }
        }
        return nil
    }

    private static func collectPlaylistVideoRenderers(
        from node: Any,
        into results: inout [ParsedYouTubeVideoItem],
        seen: inout Set<String>,
        limit: Int,
        depth: Int = 0
    ) {
        guard results.count < limit, depth < 48 else { return }
        if let dict = node as? [String: Any] {
            if let r = (dict["playlistVideoRenderer"] as? [String: Any])
                ?? (dict["playlistPanelVideoRenderer"] as? [String: Any]) {
                if let item = parseVideoRendererDict(r), !seen.contains(item.videoId) {
                    seen.insert(item.videoId)
                    results.append(item)
                }
                return
            }
            if let lockup = dict["lockupViewModel"] as? [String: Any],
               let item = parseLockupViewModel(lockup), !seen.contains(item.videoId) {
                seen.insert(item.videoId)
                results.append(item)
                return
            }
            for value in dict.values {
                collectPlaylistVideoRenderers(from: value, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectPlaylistVideoRenderers(from: element, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        }
    }

    private static func collectChannelVideoRenderers(
        from node: Any,
        into results: inout [ParsedYouTubeVideoItem],
        seen: inout Set<String>,
        limit: Int,
        depth: Int = 0
    ) {
        guard results.count < limit, depth < 48 else { return }
        if let dict = node as? [String: Any] {
            if let r = (dict["videoRenderer"] as? [String: Any])
                ?? (dict["gridVideoRenderer"] as? [String: Any])
                ?? (dict["compactVideoRenderer"] as? [String: Any]) {
                if let item = parseVideoRendererDict(r), !seen.contains(item.videoId) {
                    seen.insert(item.videoId)
                    results.append(item)
                }
                return
            }
            if let lockup = dict["lockupViewModel"] as? [String: Any],
               let item = parseLockupViewModel(lockup), !seen.contains(item.videoId) {
                seen.insert(item.videoId)
                results.append(item)
                return
            }
            for value in dict.values {
                collectChannelVideoRenderers(from: value, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectChannelVideoRenderers(from: element, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        }
    }

    private static func parseVideoRendererDict(_ r: [String: Any]) -> ParsedYouTubeVideoItem? {
        guard let vid = r["videoId"] as? String, YouTubeValidator.isValidVideoID(vid) else {
            return nil
        }
        guard let title = extractText(r["title"]), !title.isEmpty else {
            return nil
        }
        let duration = extractText(r["lengthText"]) ?? ""
        let snippet = extractText(r["descriptionSnippet"]) ?? ""

        var explicitShort = YouTubeValidator.looksLikeShortMetadata(title: title, description: snippet)
        if let nav = r["navigationEndpoint"] as? [String: Any], nav["reelWatchEndpoint"] != nil {
            explicitShort = true
        }
        if let overlays = r["thumbnailOverlays"] as? [[String: Any]] {
            for ov in overlays {
                if let ts = ov["thumbnailOverlayTimeStatusRenderer"] as? [String: Any],
                   let style = ts["style"] as? String,
                   style.uppercased() == "SHORTS" {
                    explicitShort = true
                }
            }
        }

        return ParsedYouTubeVideoItem(
            videoId: vid,
            title: title,
            durationText: duration,
            snippet: snippet,
            isShort: explicitShort
        )
    }

    private static func parseLockupViewModel(_ vm: [String: Any]) -> ParsedYouTubeVideoItem? {
        guard let vid = vm["contentId"] as? String, YouTubeValidator.isValidVideoID(vid) else {
            return nil
        }
        let meta = (vm["metadata"] as? [String: Any])?["lockupMetadataViewModel"] as? [String: Any]
        let titleObj = meta?["title"] as? [String: Any]
        let title = (titleObj?["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !title.isEmpty else { return nil }

        let duration = findBadgeDurationText(in: vm["contentImage"]) ?? ""
        let isShort = YouTubeValidator.looksLikeShortMetadata(title: title, description: nil)
            || duration.uppercased() == "SHORTS"
        return ParsedYouTubeVideoItem(
            videoId: vid,
            title: title,
            durationText: duration,
            snippet: "",
            isShort: isShort
        )
    }

    private static func findBadgeDurationText(in node: Any?, depth: Int = 0) -> String? {
        guard let node = node, depth < 32 else { return nil }
        if let dict = node as? [String: Any] {
            if let badge = dict["thumbnailBadgeViewModel"] as? [String: Any],
               let txt = badge["text"] as? String, !txt.isEmpty {
                return txt
            }
            for value in dict.values {
                if let found = findBadgeDurationText(in: value, depth: depth + 1) {
                    return found
                }
            }
        } else if let array = node as? [Any] {
            for element in array {
                if let found = findBadgeDurationText(in: element, depth: depth + 1) {
                    return found
                }
            }
        }
        return nil
    }

    private static func formatDateStamp(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    private static func currentDateStamp() -> String {
        formatDateStamp(Date())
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
        limit: Int,
        depth: Int = 0
    ) {
        guard results.count < limit, depth < 48 else { return }

        if let dict = node as? [String: Any] {
            if let renderer = (dict["channelRenderer"] as? [String: Any]) ?? (dict["compactChannelRenderer"] as? [String: Any]) {
                if let item = parseChannelRenderer(renderer), !seen.contains(item.id) {
                    seen.insert(item.id)
                    results.append(item)
                }
                return
            }
            for value in dict.values {
                collectChannelRenderers(from: value, into: &results, seen: &seen, limit: limit, depth: depth + 1)
                if results.count >= limit { return }
            }
        } else if let array = node as? [Any] {
            for element in array {
                collectChannelRenderers(from: element, into: &results, seen: &seen, limit: limit, depth: depth + 1)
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
        if let content = dict["content"] as? String {
            return content.trimmingCharacters(in: .whitespacesAndNewlines)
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
