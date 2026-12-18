import SwiftUI
import Combine

// MARK: - Core App Store (Multi-Child Profiles, Mode A/B/C Moderation, Live Screen Time)

@MainActor
final class KidsTubeStore: ObservableObject {
    @Published var children: [ChildProfile] = []
    @Published var activeChildId: String = ""
    @Published var channels: [ManagedChannel] = []
    @Published var videos: [ManagedVideo] = []
    @Published var history: [WatchHistoryEntry] = []

    @Published var themeMode: AppThemeMode = .system
    @Published var language: AppLanguage = .vi
    @Published var biometricEnabled: Bool = true
    @Published var defaultModerationMode: ChannelModerationMode = .modeBPending

    // Kids Mode Navigation & Filters
    @Published var selectedTab: KidsTab = .home
    @Published var selectedCategory: LearningCategory = .all
    @Published var selectedChannelId: String? = nil
    @Published var searchQuery: String = ""

    // Active Playback & Live Timer State
    @Published var activeVideo: ManagedVideo? = nil
    @Published var activeResumeSeconds: Int = 0
    @Published var isTimeLimitLocked: Bool = false
    @Published var timeLockReason: String = ""

    @Published var isSyncing: Bool = false
    @Published var toastMessage: String? = nil
    @Published var toastIsError: Bool = false

    private let storeFileURL: URL
    private var toastDismissTask: Task<Void, Never>?
    private var screenTimeTimer: AnyCancellable?

    init() {
        let fm = FileManager.default
        let baseDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        let appDir = baseDir.appendingPathComponent("KidsTube", isDirectory: true)
        try? fm.createDirectory(at: appDir, withIntermediateDirectories: true)
        self.storeFileURL = appDir.appendingPathComponent("kidstube_data_v1.json")

        loadFromDisk()
        refreshDailyCountersIfNeeded()
        evaluateScreenTimeLock()
        startScreenTimeTicker()
    }

    static func todayStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    // MARK: - Active Child Computed Helpers

    var activeChild: ChildProfile {
        if let found = children.first(where: { $0.id == activeChildId }) {
            return found
        }
        if let first = children.first {
            return first
        }
        return ChildProfile(
            id: "default-kid",
            nickname: "Bé yêu",
            avatarSymbol: "face.smiling.fill",
            avatarColorHex: "E52D27",
            ageBand: "6-8",
            dailyLimitMinutes: 45,
            allowedStartHour: 7,
            allowedEndHour: 21,
            enforceTimeWindow: false,
            isPaused: false,
            watchedSecondsToday: 0,
            watchedDateStamp: KidsTubeStore.todayStamp(),
            favoriteVideoIDs: []
        )
    }

    var remainingSecondsToday: Int {
        let limit = max(5, activeChild.dailyLimitMinutes) * 60
        return max(0, limit - activeChild.watchedSecondsToday)
    }

    var approvedChannelsForActiveChild: [ManagedChannel] {
        let cid = activeChild.id
        return channels.filter { ch in
            ch.status == .approved && (ch.allowedChildIDs.isEmpty || ch.allowedChildIDs.contains(cid))
        }
    }

    var approvedVideosForActiveChild: [ManagedVideo] {
        let allowedChannelIDs = Set(approvedChannelsForActiveChild.map { $0.id })
        return videos.filter { vid in
            vid.status == .approved && allowedChannelIDs.contains(vid.channelId)
        }
    }

    var filteredKidsVideos: [ManagedVideo] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return approvedVideosForActiveChild.filter { vid in
            if let chId = selectedChannelId, vid.channelId != chId {
                return false
            }
            if selectedCategory != .all, !vid.categories.contains(selectedCategory) {
                return false
            }
            if !q.isEmpty {
                let hitTitle = vid.title.lowercased().contains(q)
                let hitChannel = vid.channelName.lowercased().contains(q)
                let hitCat = vid.categories.contains {
                    $0.title(lang: .vi).lowercased().contains(q) || $0.title(lang: .en).lowercased().contains(q)
                }
                return hitTitle || hitChannel || hitCat
            }
            return true
        }
    }

    var favoriteVideosForActiveChild: [ManagedVideo] {
        let favSet = Set(activeChild.favoriteVideoIDs)
        return approvedVideosForActiveChild.filter { favSet.contains($0.id) }
    }

    var historyForActiveChild: [WatchHistoryEntry] {
        let cid = activeChild.id
        let approvedIDs = Set(approvedVideosForActiveChild.map { $0.id })
        return history
            .filter { $0.childId == cid && approvedIDs.contains($0.videoId) }
            .sorted { $0.lastWatchedAt > $1.lastWatchedAt }
    }

    var continueWatchingVideos: [(video: ManagedVideo, position: Int)] {
        let byId = Dictionary(uniqueKeysWithValues: approvedVideosForActiveChild.map { ($0.id, $0) })
        return historyForActiveChild.compactMap { entry in
            guard entry.lastPositionSeconds >= 10, let vid = byId[entry.videoId] else { return nil }
            return (vid, entry.lastPositionSeconds)
        }
    }

    var pendingVideos: [ManagedVideo] {
        videos.filter { $0.status == .pending }
    }

    var categoryWatchStats: [(category: LearningCategory, minutes: Int)] {
        var totals: [LearningCategory: Int] = [:]
        for entry in history where entry.childId == activeChild.id {
            totals[entry.category, default: 0] += entry.watchedSeconds
        }
        return totals
            .map { ($0.key, max(1, $0.value / 60)) }
            .sorted { $0.minutes > $1.minutes }
    }

    func channelColor(for channelId: String) -> Color {
        if let hex = channels.first(where: { $0.id == channelId })?.avatarColorHex {
            return ColorHex.color(from: hex)
        }
        return BrandPalette.red
    }

    func isFavorite(_ videoId: String) -> Bool {
        activeChild.favoriteVideoIDs.contains(videoId)
    }

    // MARK: - Kids Actions

    func switchActiveChild(_ childId: String) {
        guard children.contains(where: { $0.id == childId }) else { return }
        activeChildId = childId
        selectedChannelId = nil
        selectedCategory = .all
        activeVideo = nil
        refreshDailyCountersIfNeeded()
        evaluateScreenTimeLock()
        saveToDisk()
    }

    func toggleFavorite(_ video: ManagedVideo) {
        guard let idx = children.firstIndex(where: { $0.id == activeChild.id }) else { return }
        if let existing = children[idx].favoriteVideoIDs.firstIndex(of: video.id) {
            children[idx].favoriteVideoIDs.remove(at: existing)
        } else {
            children[idx].favoriteVideoIDs.insert(video.id, at: 0)
        }
        saveToDisk()
    }

    func playVideo(_ video: ManagedVideo) {
        refreshDailyCountersIfNeeded()
        evaluateScreenTimeLock()
        guard !isTimeLimitLocked else { return }

        guard approvedVideosForActiveChild.contains(where: { $0.id == video.id }),
              YouTubeValidator.isValidVideoID(video.id) else {
            showToast(language == .vi ? "Video chưa được phụ huynh phê duyệt." : "Video is not approved.", isError: true)
            return
        }

        let histKey = "\(activeChild.id)_\(video.id)"
        let resume = history.first(where: { $0.id == histKey })?.lastPositionSeconds ?? 0
        activeResumeSeconds = resume
        activeVideo = video
        recordWatchStart(video: video)
    }

    func closePlayer() {
        activeVideo = nil
        saveToDisk()
    }

    func playNextApprovedVideo(after current: ManagedVideo) {
        let queue = filteredKidsVideos.isEmpty ? approvedVideosForActiveChild : filteredKidsVideos
        guard !queue.isEmpty else {
            closePlayer()
            return
        }
        if let idx = queue.firstIndex(where: { $0.id == current.id }), idx + 1 < queue.count {
            playVideo(queue[idx + 1])
        } else if let first = queue.first, first.id != current.id {
            playVideo(first)
        } else {
            closePlayer()
        }
    }

    func updatePlaybackProgress(videoId: String, positionSeconds: Int, completed: Bool) {
        let histKey = "\(activeChild.id)_\(videoId)"
        if let idx = history.firstIndex(where: { $0.id == histKey }) {
            history[idx].lastPositionSeconds = completed ? 0 : max(0, positionSeconds)
            history[idx].lastWatchedAt = Date()
        }
    }

    private func recordWatchStart(video: ManagedVideo) {
        let histKey = "\(activeChild.id)_\(video.id)"
        if let idx = history.firstIndex(where: { $0.id == histKey }) {
            history[idx].lastWatchedAt = Date()
        } else {
            let entry = WatchHistoryEntry(
                id: histKey,
                childId: activeChild.id,
                videoId: video.id,
                videoTitle: video.title,
                channelName: video.channelName,
                category: video.primaryCategory,
                watchedSeconds: 0,
                lastPositionSeconds: 0,
                lastWatchedAt: Date()
            )
            history.insert(entry, at: 0)
            if history.count > 120 {
                history = Array(history.prefix(120))
            }
        }
        saveToDisk()
    }

    // MARK: - Live Screen Time Engine

    private func startScreenTimeTicker() {
        screenTimeTimer = Timer.publish(every: 5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tickScreenTime()
            }
    }

    private func tickScreenTime() {
        refreshDailyCountersIfNeeded()
        if let playing = activeVideo,
           let idx = children.firstIndex(where: { $0.id == activeChild.id }) {
            children[idx].watchedSecondsToday += 5
            let histKey = "\(activeChild.id)_\(playing.id)"
            if let hIdx = history.firstIndex(where: { $0.id == histKey }) {
                history[hIdx].watchedSeconds += 5
                history[hIdx].lastWatchedAt = Date()
            }
            saveToDisk()
        }
        evaluateScreenTimeLock()
    }

    func evaluateScreenTimeLock() {
        let child = activeChild
        if child.isPaused {
            isTimeLimitLocked = true
            timeLockReason = language == .vi
                ? "Phụ huynh đang tạm dừng ứng dụng cho \(child.nickname)."
                : "App is currently paused by parent for \(child.nickname)."
            activeVideo = nil
            return
        }

        if child.enforceTimeWindow {
            let hour = Calendar.current.component(.hour, from: Date())
            if hour < child.allowedStartHour || hour >= child.allowedEndHour {
                isTimeLimitLocked = true
                timeLockReason = language == .vi
                    ? "Khung giờ xem của \(child.nickname) là \(child.allowedStartHour):00 – \(child.allowedEndHour):00."
                    : "Allowed viewing hours: \(child.allowedStartHour):00 – \(child.allowedEndHour):00."
                activeVideo = nil
                return
            }
        }

        let limitSec = max(5, child.dailyLimitMinutes) * 60
        if child.watchedSecondsToday >= limitSec {
            isTimeLimitLocked = true
            timeLockReason = language == .vi
                ? "Đã đến giờ nghỉ ngơi rồi! Bé hãy đứng dậy vận động và thư giãn nhé!"
                : "Time for a break! Let's stretch, move around, and rest your eyes."
            activeVideo = nil
            return
        }

        isTimeLimitLocked = false
        timeLockReason = ""
    }

    func refreshDailyCountersIfNeeded() {
        let today = KidsTubeStore.todayStamp()
        var changed = false
        for idx in children.indices {
            if children[idx].watchedDateStamp != today {
                children[idx].watchedDateStamp = today
                children[idx].watchedSecondsToday = 0
                changed = true
            }
        }
        if changed { saveToDisk() }
    }

    // MARK: - Parent Management Actions

    func addChildProfile(nickname: String, avatarSymbol: String, avatarHex: String, ageBand: String, dailyLimitMinutes: Int) {
        let clean = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let profile = ChildProfile(
            id: UUID().uuidString,
            nickname: clean,
            avatarSymbol: avatarSymbol,
            avatarColorHex: avatarHex,
            ageBand: ageBand,
            dailyLimitMinutes: max(5, dailyLimitMinutes),
            allowedStartHour: 7,
            allowedEndHour: 21,
            enforceTimeWindow: false,
            isPaused: false,
            watchedSecondsToday: 0,
            watchedDateStamp: KidsTubeStore.todayStamp(),
            favoriteVideoIDs: []
        )
        children.append(profile)
        activeChildId = profile.id
        saveToDisk()
        showToast(language == .vi ? "Đã tạo hồ sơ cho \(clean)" : "Created profile for \(clean)", isError: false)
    }

    func updateChild(_ updated: ChildProfile) {
        guard let idx = children.firstIndex(where: { $0.id == updated.id }) else { return }
        children[idx] = updated
        evaluateScreenTimeLock()
        saveToDisk()
    }

    func deleteChild(_ child: ChildProfile) {
        guard children.count > 1 else {
            showToast(language == .vi ? "Cần giữ ít nhất 1 hồ sơ bé." : "At least one child profile is required.", isError: true)
            return
        }
        children.removeAll { $0.id == child.id }
        history.removeAll { $0.childId == child.id }
        if activeChildId == child.id {
            activeChildId = children.first?.id ?? ""
        }
        evaluateScreenTimeLock()
        saveToDisk()
    }

    func grantExtraMinutes(_ minutes: Int, for childId: String) {
        guard let idx = children.firstIndex(where: { $0.id == childId }) else { return }
        children[idx].dailyLimitMinutes += minutes
        children[idx].isPaused = false
        evaluateScreenTimeLock()
        saveToDisk()
        showToast(language == .vi ? "Đã cộng thêm \(minutes) phút" : "Added \(minutes) extra minutes", isError: false)
    }

    func resetTodayWatchTime(for childId: String) {
        guard let idx = children.firstIndex(where: { $0.id == childId }) else { return }
        children[idx].watchedSecondsToday = 0
        children[idx].isPaused = false
        evaluateScreenTimeLock()
        saveToDisk()
    }

    func clearHistory(for childId: String) {
        history.removeAll { $0.childId == childId }
        saveToDisk()
        showToast(language == .vi ? "Đã xóa lịch sử xem." : "Watch history cleared.", isError: false)
    }

    func addChannelFromPreset(_ preset: ChannelPreset) {
        addChannel(
            channelId: preset.channelId,
            name: preset.name,
            handleOrUrl: preset.handleOrUrl,
            category: preset.category,
            ageRange: preset.ageRange,
            avatarColorHex: preset.avatarHex,
            moderationMode: defaultModerationMode
        )
    }

    func addChannel(
        channelId: String,
        name: String,
        handleOrUrl: String,
        category: LearningCategory,
        ageRange: String = "4–10",
        avatarColorHex: String = "E52D27",
        moderationMode: ChannelModerationMode? = nil
    ) {
        let cleanID = channelId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard YouTubeValidator.isValidChannelID(cleanID) else {
            showToast(language == .vi ? "Mã kênh phải bắt đầu bằng UC..." : "Channel ID must start with UC...", isError: true)
            return
        }

        let mode = moderationMode ?? defaultModerationMode
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = cleanName.isEmpty ? cleanID : cleanName

        if let idx = channels.firstIndex(where: { $0.id == cleanID }) {
            channels[idx].name = finalName
            channels[idx].category = category
            channels[idx].status = .approved
            channels[idx].moderationMode = mode
            saveToDisk()
            syncSingleChannel(channels[idx])
            return
        }

        let newCh = ManagedChannel(
            id: cleanID,
            name: finalName,
            handleOrUrl: handleOrUrl.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category,
            avatarColorHex: avatarColorHex,
            ageRange: ageRange,
            status: .approved,
            moderationMode: mode,
            allowedChildIDs: [],
            lastSyncedAt: nil
        )
        channels.insert(newCh, at: 0)
        saveToDisk()
        syncSingleChannel(newCh)
    }

    func setChannelStatus(_ channel: ManagedChannel, status: ChannelStatus) {
        guard let idx = channels.firstIndex(where: { $0.id == channel.id }) else { return }
        channels[idx].status = status
        if status == .locked {
            if activeVideo?.channelId == channel.id {
                activeVideo = nil
            }
            if selectedChannelId == channel.id {
                selectedChannelId = nil
            }
        }
        saveToDisk()
    }

    func setChannelModerationMode(_ channel: ManagedChannel, mode: ChannelModerationMode) {
        guard let idx = channels.firstIndex(where: { $0.id == channel.id }) else { return }
        channels[idx].moderationMode = mode
        saveToDisk()
    }

    func removeChannel(_ channel: ManagedChannel) {
        channels.removeAll { $0.id == channel.id }
        videos.removeAll { $0.channelId == channel.id }
        if activeVideo?.channelId == channel.id { activeVideo = nil }
        if selectedChannelId == channel.id { selectedChannelId = nil }
        saveToDisk()
        showToast(language == .vi ? "Đã xóa kênh \(channel.name)" : "Deleted \(channel.name)", isError: false)
    }

    func setVideoStatus(_ video: ManagedVideo, status: VideoApprovalStatus) {
        guard let idx = videos.firstIndex(where: { $0.id == video.id }) else { return }
        videos[idx].status = status
        if status != .approved && activeVideo?.id == video.id {
            activeVideo = nil
        }
        saveToDisk()
    }

    func approveAllPendingVideos() {
        var count = 0
        for idx in videos.indices where videos[idx].status == .pending {
            videos[idx].status = .approved
            count += 1
        }
        saveToDisk()
        showToast(language == .vi ? "Đã duyệt \(count) video chờ" : "Approved \(count) pending videos", isError: false)
    }

    func updateVideoCategory(_ video: ManagedVideo, category: LearningCategory) {
        guard let idx = videos.firstIndex(where: { $0.id == video.id }) else { return }
        videos[idx].categories = [category]
        saveToDisk()
    }

    func addManualVideo(urlOrId: String, title: String, category: LearningCategory, channelId: String?) {
        guard let vid = YouTubeValidator.extractVideoID(from: urlOrId) else {
            showToast(language == .vi ? "Link hoặc ID video YouTube không hợp lệ." : "Invalid YouTube video URL or ID.", isError: true)
            return
        }
        guard let ch = channels.first(where: { $0.id == channelId }) ?? channels.first else {
            showToast(language == .vi ? "Hãy thêm ít nhất 1 kênh trước." : "Add at least one channel first.", isError: true)
            return
        }

        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? (language == .vi ? "Video duyệt (\(ch.name))" : "Approved Video (\(ch.name))") : cleanTitle

        let item = ManagedVideo(
            id: vid,
            channelId: ch.id,
            channelName: ch.name,
            title: finalTitle,
            categories: [category],
            durationText: "HD",
            publishedText: KidsTubeStore.todayStamp(),
            status: .approved
        )
        videos.removeAll { $0.id == vid }
        videos.insert(item, at: 0)
        saveToDisk()
        showToast(language == .vi ? "Đã duyệt & thêm video." : "Video approved & added.", isError: false)
    }

    func syncSingleChannel(_ channel: ManagedChannel) {
        guard channel.moderationMode != .modeCManual else {
            showToast(language == .vi ? "\(channel.name) đang ở Chế độ C (chỉ video thủ công)." : "\(channel.name) is in Mode C (manual only).", isError: false)
            return
        }
        Task {
            isSyncing = true
            defer { isSyncing = false }
            let defaultVidStatus: VideoApprovalStatus = (channel.moderationMode == .modeAAuto) ? .approved : .pending
            do {
                let fetched = try await YouTubeSyncService.fetchLatestVideos(for: channel, defaultStatus: defaultVidStatus, limit: 15)
                let newlyAdded = mergeVideos(fetched, forChannelId: channel.id)
                if let idx = channels.firstIndex(where: { $0.id == channel.id }) {
                    channels[idx].lastSyncedAt = Date()
                }
                saveToDisk()
                if defaultVidStatus == .pending {
                    showToast(
                        language == .vi
                            ? "Có \(newlyAdded) video mới từ \(channel.name) đang chờ phụ huynh duyệt."
                            : "\(newlyAdded) new videos from \(channel.name) waiting for approval.",
                        isError: false
                    )
                } else {
                    showToast(
                        language == .vi
                            ? "Đã cập nhật \(newlyAdded) video mới từ \(channel.name)."
                            : "Synced \(newlyAdded) new videos from \(channel.name).",
                        isError: false
                    )
                }
            } catch {
                showToast(language == .vi ? "Đã lưu \(channel.name) (chưa tải được RSS ngay)." : "Saved \(channel.name) (RSS pending).", isError: false)
            }
        }
    }

    func syncAllApprovedChannels() {
        let targets = channels.filter { $0.status == .approved && $0.moderationMode != .modeCManual }
        guard !targets.isEmpty, !isSyncing else { return }

        Task {
            isSyncing = true
            defer { isSyncing = false }

            var results: [(String, [ManagedVideo])] = []
            await withTaskGroup(of: (String, [ManagedVideo])?.self) { group in
                for ch in targets {
                    let status: VideoApprovalStatus = (ch.moderationMode == .modeAAuto) ? .approved : .pending
                    group.addTask {
                        guard let list = try? await YouTubeSyncService.fetchLatestVideos(for: ch, defaultStatus: status, limit: 12) else {
                            return nil
                        }
                        return (ch.id, list)
                    }
                }
                for await pair in group {
                    if let pair = pair { results.append(pair) }
                }
            }

            var addedTotal = 0
            for (chId, fetched) in results {
                addedTotal += mergeVideos(fetched, forChannelId: chId)
                if let idx = channels.firstIndex(where: { $0.id == chId }) {
                    channels[idx].lastSyncedAt = Date()
                }
            }
            saveToDisk()
            showToast(
                language == .vi
                    ? "Đã quét xong (\(addedTotal) video mới, \(pendingVideos.count) chờ duyệt)."
                    : "Sync done (\(addedTotal) new, \(pendingVideos.count) pending).",
                isError: false
            )
        }
    }

    @discardableResult
    private func mergeVideos(_ incoming: [ManagedVideo], forChannelId channelId: String) -> Int {
        let existingIDs = Set(videos.map { $0.id })
        let brandNew = incoming.filter { !existingIDs.contains($0.id) }
        guard !brandNew.isEmpty else { return 0 }
        videos.insert(contentsOf: brandNew, at: 0)
        return brandNew.count
    }

    // MARK: - Quick Family Sync Code (iPhone <-> iPad without external server)

    func exportFamilySyncCode() -> String? {
        let payload = FamilyBackupPayload(
            version: 1,
            children: children,
            activeChildId: activeChildId,
            channels: channels,
            videos: videos,
            history: Array(history.prefix(40)),
            themeMode: themeMode,
            language: language,
            biometricEnabled: biometricEnabled,
            defaultModerationMode: defaultModerationMode
        )
        guard let data = try? JSONEncoder().encode(payload) else { return nil }
        return data.base64EncodedString()
    }

    func importFamilySyncCode(_ code: String) -> Bool {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = Data(base64Encoded: cleaned),
              let payload = try? JSONDecoder().decode(FamilyBackupPayload.self, from: data),
              !payload.children.isEmpty else {
            showToast(language == .vi ? "Mã đồng bộ không hợp lệ." : "Invalid sync code.", isError: true)
            return false
        }
        self.children = payload.children
        self.activeChildId = payload.activeChildId
        self.channels = payload.channels
        self.videos = payload.videos
        self.history = payload.history
        self.themeMode = payload.themeMode
        self.language = payload.language
        self.biometricEnabled = payload.biometricEnabled
        self.defaultModerationMode = payload.defaultModerationMode
        evaluateScreenTimeLock()
        saveToDisk()
        showToast(language == .vi ? "Đã đồng bộ dữ liệu gia đình thành công!" : "Family data synced!", isError: false)
        return true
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

    // MARK: - Persistence (Encrypted File Protection on Device)

    private func loadFromDisk() {
        if let data = try? Data(contentsOf: storeFileURL),
           let decoded = try? JSONDecoder().decode(FamilyBackupPayload.self, from: data),
           !decoded.children.isEmpty {
            self.children = decoded.children
            self.activeChildId = decoded.activeChildId
            self.channels = decoded.channels
            self.videos = decoded.videos
            self.history = decoded.history
            self.themeMode = decoded.themeMode
            self.language = decoded.language
            self.biometricEnabled = decoded.biometricEnabled
            self.defaultModerationMode = decoded.defaultModerationMode
            return
        }

        let starterKid = ChildProfile(
            id: UUID().uuidString,
            nickname: "Bé yêu",
            avatarSymbol: "face.smiling.fill",
            avatarColorHex: "E52D27",
            ageBand: "6-8",
            dailyLimitMinutes: 45,
            allowedStartHour: 7,
            allowedEndHour: 21,
            enforceTimeWindow: false,
            isPaused: false,
            watchedSecondsToday: 0,
            watchedDateStamp: KidsTubeStore.todayStamp(),
            favoriteVideoIDs: []
        )
        self.children = [starterKid]
        self.activeChildId = starterKid.id
        self.channels = CuratedCatalog.starterChannels()
        self.videos = CuratedCatalog.starterVideos()
        self.history = []
        self.themeMode = .system
        self.language = .vi
        self.biometricEnabled = true
        self.defaultModerationMode = .modeBPending
        saveToDisk()
    }

    func saveToDisk() {
        let payload = FamilyBackupPayload(
            version: 1,
            children: children,
            activeChildId: activeChildId,
            channels: channels,
            videos: videos,
            history: history,
            themeMode: themeMode,
            language: language,
            biometricEnabled: biometricEnabled,
            defaultModerationMode: defaultModerationMode
        )
        guard let encoded = try? JSONEncoder().encode(payload) else { return }
        try? encoded.write(to: storeFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
