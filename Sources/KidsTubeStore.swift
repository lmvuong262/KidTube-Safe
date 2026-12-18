import SwiftUI
import UIKit
import AVFoundation
import Combine

// MARK: - Core App Store (Auto-Refresh, Auto-Categorize, Multi-Child, Live Screen Time)

@MainActor
final class KidsTubeStore: ObservableObject {
    @Published var children: [ChildProfile] = []
    @Published var activeChildId: String = ""
    @Published var channels: [ManagedChannel] = []
    @Published var videos: [ManagedVideo] = []
    @Published var history: [WatchHistoryEntry] = []

    @Published var themeMode: AppThemeMode = .system
    @Published var festiveTheme: FestiveTheme = .classic
    @Published var themeEffectsEnabled: Bool = true
    @Published var language: AppLanguage = .vi
    @Published var biometricEnabled: Bool = true
    @Published var defaultModerationMode: ChannelModerationMode = .modeAAuto

    // Auto-Refresh & Auto-Categorize Controls
    @Published var autoRefreshEnabled: Bool = true
    @Published var autoRefreshIntervalMinutes: Int = 30
    @Published var autoCategorizeEnabled: Bool = true
    @Published var allowShorts: Bool = false
    @Published var lastGlobalSyncAt: Date? = nil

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
    private let legacyStoreFileURL: URL
    private let persistenceQueue = DispatchQueue(label: "com.minhvuongtech.bapbotv.persistence", qos: .utility)
    private var pendingSaveTask: Task<Void, Never>?
    private var toastDismissTask: Task<Void, Never>?
    private var screenTimeTimer: AnyCancellable?
    private var autoRefreshTimer: AnyCancellable?
    private var isAppActive: Bool = true
    private var unsavedWatchTickCounter: Int = 0

    private static let dayStampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    init() {
        let fm = FileManager.default
        let baseDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        let appDir = baseDir.appendingPathComponent("BapBoTV", isDirectory: true)
        try? fm.createDirectory(at: appDir, withIntermediateDirectories: true)
        self.storeFileURL = appDir.appendingPathComponent("bapbotv_data_v2.json")
        self.legacyStoreFileURL = baseDir
            .appendingPathComponent("KidsTube", isDirectory: true)
            .appendingPathComponent("kidstube_data_v1.json")

        loadFromDisk()
        refreshDailyCountersIfNeeded()
        evaluateScreenTimeLock()
        startTimers()
    }

    static func todayStamp() -> String {
        dayStampFormatter.string(from: Date())
    }

    func setAppActive(_ active: Bool) {
        isAppActive = active
        if !active {
            flushSaveNow()
        }
    }

    // MARK: - Active Child & Feed Computed Properties

    var activeChild: ChildProfile {
        if let found = children.first(where: { $0.id == activeChildId }) { return found }
        if let first = children.first { return first }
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
            guard vid.status == .approved && allowedChannelIDs.contains(vid.channelId) else { return false }
            if !allowShorts && vid.isShortVideo { return false }
            return true
        }
    }

    var totalShortsCount: Int {
        videos.filter { $0.isShortVideo }.count
    }

    func setFestiveTheme(_ theme: FestiveTheme) {
        festiveTheme = theme
        saveToDisk()
        applyHomeScreenAppIcon(for: theme)
    }

    private func applyHomeScreenAppIcon(for theme: FestiveTheme) {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        let targetName = theme.alternateIconName
        guard UIApplication.shared.alternateIconName != targetName else { return }
        UIApplication.shared.setAlternateIconName(targetName) { _ in }
    }

    func setAllowShorts(_ enabled: Bool) {
        allowShorts = enabled
        if !enabled && activeVideo?.isShortVideo == true {
            activeVideo = nil
        }
        saveToDisk()
        showToast(
            language == .vi
                ? (enabled ? "Đã bật hiển thị video Shorts." : "Đã tắt toàn bộ video Shorts.")
                : (enabled ? "YouTube Shorts enabled." : "YouTube Shorts hidden."),
            isError: false
        )
    }

    var filteredKidsVideos: [ManagedVideo] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return approvedVideosForActiveChild.filter { vid in
            if let chId = selectedChannelId, vid.channelId != chId { return false }
            if selectedCategory != .all, !vid.categories.contains(selectedCategory) { return false }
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

    var lastSyncLabel: String {
        guard let date = lastGlobalSyncAt else {
            return language == .vi ? "Chưa đồng bộ" : "Not synced yet"
        }
        let elapsed = Int(Date().timeIntervalSince(date))
        if elapsed < 60 {
            return language == .vi ? "Vừa cập nhật" : "Just updated"
        } else if elapsed < 3600 {
            let mins = elapsed / 60
            return language == .vi ? "\(mins) phút trước" : "\(mins)m ago"
        } else {
            let hrs = elapsed / 3600
            return language == .vi ? "\(hrs) giờ trước" : "\(hrs)h ago"
        }
    }

    func channel(for id: String) -> ManagedChannel? {
        channels.first(where: { $0.id == id })
    }

    func channelColor(for channelId: String) -> Color {
        if let hex = channels.first(where: { $0.id == channelId })?.avatarColorHex {
            return ColorHex.color(from: hex)
        }
        return BrandPalette.red
    }

    func channelAvatarURL(for channelId: String) -> String? {
        channels.first(where: { $0.id == channelId })?.avatarURL
    }

    func isChannelAdded(_ channelId: String) -> Bool {
        channels.contains(where: { $0.id == channelId })
    }

    func isFavorite(_ videoId: String) -> Bool {
        activeChild.favoriteVideoIDs.contains(videoId)
    }

    // MARK: - Auto-Refresh Lifecycle

    func performAutoRefreshIfNeeded(force: Bool = false) {
        guard !isSyncing else { return }
        if !force {
            guard autoRefreshEnabled else { return }
            if let last = lastGlobalSyncAt {
                let minInterval = Double(max(5, autoRefreshIntervalMinutes) * 60)
                if Date().timeIntervalSince(last) < minInterval {
                    return
                }
            }
        }
        syncAllApprovedChannels(silent: !force)
    }

    func recategorizeAllVideos() {
        var updatedCount = 0
        for idx in videos.indices {
            let vid = videos[idx]
            let fallback = channels.first(where: { $0.id == vid.channelId })?.category ?? vid.primaryCategory
            let newCats = VideoAutoCategorizer.classifyVideo(
                title: vid.title,
                description: vid.descriptionSnippet,
                channelName: vid.channelName,
                fallback: fallback
            )
            if videos[idx].categories != newCats {
                videos[idx].categories = newCats
                updatedCount += 1
            }
        }
        saveToDisk()
        showToast(
            language == .vi
                ? "Đã tự động phân loại lại \(videos.count) video (\(updatedCount) thay đổi)."
                : "Auto-categorized \(videos.count) videos (\(updatedCount) updated).",
            isError: false
        )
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

        // Activate playback audio session synchronously on user tap before WKWebView starts
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)

        let histKey = "\(activeChild.id)_\(video.id)"
        activeResumeSeconds = history.first(where: { $0.id == histKey })?.lastPositionSeconds ?? 0
        activeVideo = video
        recordWatchStart(video: video)
    }

    func closePlayer() {
        activeVideo = nil
        unsavedWatchTickCounter = 0
        flushSaveNow()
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

    // MARK: - Live Screen Time & Periodic Auto-Refresh Timers

    private func startTimers() {
        screenTimeTimer = Timer.publish(every: 5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tickScreenTime()
            }

        autoRefreshTimer = Timer.publish(every: 60, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.performAutoRefreshIfNeeded(force: false)
            }
    }

    private func tickScreenTime() {
        guard isAppActive else { return }
        refreshDailyCountersIfNeeded()
        if let playing = activeVideo,
           let idx = children.firstIndex(where: { $0.id == activeChild.id }) {
            children[idx].watchedSecondsToday += 5
            let histKey = "\(activeChild.id)_\(playing.id)"
            if let hIdx = history.firstIndex(where: { $0.id == histKey }) {
                history[hIdx].watchedSeconds += 5
                history[hIdx].lastWatchedAt = Date()
            }
            unsavedWatchTickCounter += 1
            if unsavedWatchTickCounter >= 6 { // Persist watch ticks every 30s instead of every 5s
                unsavedWatchTickCounter = 0
                saveToDisk()
            }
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

    // MARK: - Parent Channel, Video & Profile Management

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

    func addChannelFromLiveSearch(_ result: YouTubeChannelSearchResult, moderationMode: ChannelModerationMode? = nil) {
        addChannel(
            channelId: result.id,
            name: result.title,
            handleOrUrl: result.handleOrUrl,
            category: result.suggestedCategory,
            ageRange: "4–10",
            avatarColorHex: result.suggestedCategory.defaultColorHex,
            avatarURL: result.avatarURL,
            moderationMode: moderationMode ?? defaultModerationMode
        )
    }

    func addChannelFromPreset(_ preset: ChannelPreset) {
        addChannel(
            channelId: preset.channelId,
            name: preset.name,
            handleOrUrl: preset.handleOrUrl,
            category: preset.category,
            ageRange: preset.ageRange,
            avatarColorHex: preset.avatarHex,
            avatarURL: nil,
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
        avatarURL: String? = nil,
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
            if let avatarURL = avatarURL { channels[idx].avatarURL = avatarURL }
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
            avatarURL: avatarURL,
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
            if activeVideo?.channelId == channel.id { activeVideo = nil }
            if selectedChannelId == channel.id { selectedChannelId = nil }
        }
        saveToDisk()
    }

    func setChannelCategory(_ channel: ManagedChannel, category: LearningCategory) {
        guard let idx = channels.firstIndex(where: { $0.id == channel.id }) else { return }
        channels[idx].category = category
        channels[idx].avatarColorHex = category.defaultColorHex
        saveToDisk()
    }

    func setChannelModerationMode(_ channel: ManagedChannel, mode: ChannelModerationMode) {
        guard let idx = channels.firstIndex(where: { $0.id == channel.id }) else { return }
        channels[idx].moderationMode = mode
        saveToDisk()
    }

    func removeChannel(byId channelId: String) {
        guard let ch = channels.first(where: { $0.id == channelId }) else { return }
        removeChannel(ch)
    }

    func removeChannel(_ channel: ManagedChannel) {
        channels.removeAll { $0.id == channel.id }
        videos.removeAll { $0.channelId == channel.id }
        if activeVideo?.channelId == channel.id { activeVideo = nil }
        if selectedChannelId == channel.id { selectedChannelId = nil }
        saveToDisk()
        showToast(language == .vi ? "Đã gỡ kênh \(channel.name)" : "Removed \(channel.name)", isError: false)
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

    func addManualVideo(urlOrId: String, title: String, category: LearningCategory?, channelId: String?) {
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

        let finalCats: [LearningCategory]
        if let chosen = category, chosen != .all {
            finalCats = [chosen]
        } else if autoCategorizeEnabled {
            finalCats = VideoAutoCategorizer.classifyVideo(title: finalTitle, channelName: ch.name, fallback: ch.category)
        } else {
            finalCats = [ch.category]
        }

        let isShortFlag = YouTubeValidator.isShortURL(urlOrId)
            || YouTubeValidator.looksLikeShortMetadata(title: finalTitle, description: nil)

        let item = ManagedVideo(
            id: vid,
            channelId: ch.id,
            channelName: ch.name,
            title: finalTitle,
            descriptionSnippet: nil,
            categories: finalCats,
            durationText: isShortFlag ? "SHORTS" : "HD",
            publishedText: KidsTubeStore.todayStamp(),
            status: .approved,
            isShort: isShortFlag
        )
        videos.removeAll { $0.id == vid }
        videos.insert(item, at: 0)
        saveToDisk()
        showToast(language == .vi ? "Đã duyệt & phân loại video." : "Video approved & categorized.", isError: false)
    }

    func syncSingleChannel(_ channel: ManagedChannel) {
        guard channel.moderationMode != .modeCManual else {
            showToast(language == .vi ? "\(channel.name) đang ở Chế độ C (thủ công)." : "\(channel.name) is in Mode C (manual only).", isError: false)
            return
        }
        Task {
            isSyncing = true
            defer { isSyncing = false }
            let defaultVidStatus: VideoApprovalStatus = (channel.moderationMode == .modeAAuto) ? .approved : .pending
            do {
                let fetched = try await YouTubeSyncService.fetchLatestVideos(
                    for: channel,
                    defaultStatus: defaultVidStatus,
                    autoCategorize: autoCategorizeEnabled,
                    limit: 15
                )
                let newlyAdded = mergeVideos(fetched)
                if let idx = channels.firstIndex(where: { $0.id == channel.id }) {
                    channels[idx].lastSyncedAt = Date()
                }
                lastGlobalSyncAt = Date()
                saveToDisk()

                if defaultVidStatus == .pending {
                    showToast(
                        language == .vi
                            ? "Đã tải \(newlyAdded) video mới từ \(channel.name) (chờ duyệt)."
                            : "Fetched \(newlyAdded) new videos from \(channel.name) (pending).",
                        isError: false
                    )
                } else {
                    showToast(
                        language == .vi
                            ? "Đã cập nhật & phân loại \(newlyAdded) video mới từ \(channel.name)."
                            : "Updated & categorized \(newlyAdded) new videos from \(channel.name).",
                        isError: false
                    )
                }
            } catch {
                showToast(language == .vi ? "Đã lưu \(channel.name) (chưa tải được RSS ngay)." : "Saved \(channel.name) (RSS pending).", isError: false)
            }
        }
    }

    func syncAllApprovedChannels(silent: Bool = false) {
        let targets = channels.filter { $0.status == .approved && $0.moderationMode != .modeCManual }
        guard !targets.isEmpty, !isSyncing else { return }

        let shouldAutoCategorize = autoCategorizeEnabled
        Task {
            isSyncing = true
            defer { isSyncing = false }

            var results: [(String, [ManagedVideo])] = []
            await withTaskGroup(of: (String, [ManagedVideo])?.self) { group in
                for ch in targets {
                    let status: VideoApprovalStatus = (ch.moderationMode == .modeAAuto) ? .approved : .pending
                    group.addTask {
                        guard let list = try? await YouTubeSyncService.fetchLatestVideos(
                            for: ch,
                            defaultStatus: status,
                            autoCategorize: shouldAutoCategorize,
                            limit: 12
                        ) else {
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
                addedTotal += mergeVideos(fetched)
                if let idx = channels.firstIndex(where: { $0.id == chId }) {
                    channels[idx].lastSyncedAt = Date()
                }
            }
            lastGlobalSyncAt = Date()
            saveToDisk()

            if !silent || addedTotal > 0 {
                showToast(
                    language == .vi
                        ? (addedTotal > 0 ? "Đã tự cập nhật & phân loại \(addedTotal) video mới." : "Danh sách video đã mới nhất.")
                        : (addedTotal > 0 ? "Auto-refreshed & categorized \(addedTotal) new videos." : "Video feed is up to date."),
                    isError: false
                )
            }
        }
    }

    @discardableResult
    private func mergeVideos(_ incoming: [ManagedVideo]) -> Int {
        var existingIndexById: [String: Int] = [:]
        for (idx, vid) in videos.enumerated() {
            existingIndexById[vid.id] = idx
        }

        var brandNew: [ManagedVideo] = []
        for item in incoming {
            if let existingIdx = existingIndexById[item.id] {
                // Backfill Shorts flag on previously synced videos
                if item.isShort == true && videos[existingIdx].isShort != true {
                    videos[existingIdx].isShort = true
                    videos[existingIdx].durationText = "SHORTS"
                }
            } else {
                brandNew.append(item)
            }
        }

        guard !brandNew.isEmpty else { return 0 }
        videos.insert(contentsOf: brandNew, at: 0)
        videos.sort { lhs, rhs in
            if lhs.publishedText != rhs.publishedText {
                return lhs.publishedText > rhs.publishedText
            }
            return lhs.title < rhs.title
        }
        return brandNew.count
    }

    // MARK: - Quick Family Sync Code (iPhone <-> iPad)

    func exportFamilySyncCode() -> String? {
        let payload = FamilyBackupPayload(
            version: 2,
            children: children,
            activeChildId: activeChildId,
            channels: channels,
            videos: videos,
            history: Array(history.prefix(40)),
            themeMode: themeMode,
            language: language,
            biometricEnabled: biometricEnabled,
            defaultModerationMode: defaultModerationMode,
            autoRefreshEnabled: autoRefreshEnabled,
            autoRefreshIntervalMinutes: autoRefreshIntervalMinutes,
            autoCategorizeEnabled: autoCategorizeEnabled,
            allowShorts: allowShorts,
            festiveTheme: festiveTheme,
            themeEffectsEnabled: themeEffectsEnabled,
            lastGlobalSyncAt: lastGlobalSyncAt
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
        applyPayload(payload)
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

    // MARK: - Persistence

    private func applyPayload(_ payload: FamilyBackupPayload) {
        self.children = payload.children
        self.activeChildId = payload.activeChildId
        self.channels = payload.channels
        self.videos = payload.videos
        self.history = payload.history
        self.themeMode = payload.themeMode
        self.language = payload.language
        self.biometricEnabled = payload.biometricEnabled
        self.defaultModerationMode = payload.defaultModerationMode
        self.autoRefreshEnabled = payload.autoRefreshEnabled ?? true
        self.autoRefreshIntervalMinutes = payload.autoRefreshIntervalMinutes ?? 30
        self.autoCategorizeEnabled = payload.autoCategorizeEnabled ?? true
        self.allowShorts = payload.allowShorts ?? false
        self.festiveTheme = payload.festiveTheme ?? .classic
        self.themeEffectsEnabled = payload.themeEffectsEnabled ?? true
        self.lastGlobalSyncAt = payload.lastGlobalSyncAt
    }

    private func loadFromDisk() {
        if let data = try? Data(contentsOf: storeFileURL),
           let decoded = try? JSONDecoder().decode(FamilyBackupPayload.self, from: data),
           !decoded.children.isEmpty {
            applyPayload(decoded)
            return
        }

        if let legacyData = try? Data(contentsOf: legacyStoreFileURL),
           let decoded = try? JSONDecoder().decode(FamilyBackupPayload.self, from: legacyData),
           !decoded.children.isEmpty {
            applyPayload(decoded)
            flushSaveNow()
            return
        }

        let bapProfile = ChildProfile(
            id: UUID().uuidString,
            nickname: "Bắp",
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
        let boProfile = ChildProfile(
            id: UUID().uuidString,
            nickname: "Bơ",
            avatarSymbol: "hare.fill",
            avatarColorHex: "2563EB",
            ageBand: "3-5",
            dailyLimitMinutes: 45,
            allowedStartHour: 7,
            allowedEndHour: 21,
            enforceTimeWindow: false,
            isPaused: false,
            watchedSecondsToday: 0,
            watchedDateStamp: KidsTubeStore.todayStamp(),
            favoriteVideoIDs: []
        )
        self.children = [bapProfile, boProfile]
        self.activeChildId = bapProfile.id
        self.channels = CuratedCatalog.starterChannels()
        self.videos = CuratedCatalog.starterVideos()
        self.history = []
        self.themeMode = .system
        self.language = .vi
        self.biometricEnabled = true
        self.defaultModerationMode = .modeAAuto
        self.autoRefreshEnabled = true
        self.autoRefreshIntervalMinutes = 30
        self.autoCategorizeEnabled = true
        self.allowShorts = false
        self.festiveTheme = .classic
        self.themeEffectsEnabled = true
        self.lastGlobalSyncAt = nil
        saveToDisk()
    }

    private func makeBackupPayload() -> FamilyBackupPayload {
        FamilyBackupPayload(
            version: 2,
            children: children,
            activeChildId: activeChildId,
            channels: channels,
            videos: videos,
            history: history,
            themeMode: themeMode,
            language: language,
            biometricEnabled: biometricEnabled,
            defaultModerationMode: defaultModerationMode,
            autoRefreshEnabled: autoRefreshEnabled,
            autoRefreshIntervalMinutes: autoRefreshIntervalMinutes,
            autoCategorizeEnabled: autoCategorizeEnabled,
            allowShorts: allowShorts,
            festiveTheme: festiveTheme,
            themeEffectsEnabled: themeEffectsEnabled,
            lastGlobalSyncAt: lastGlobalSyncAt
        )
    }

    func saveToDisk() {
        pendingSaveTask?.cancel()
        let snapshot = makeBackupPayload()
        let url = storeFileURL
        pendingSaveTask = Task {
            try? await Task.sleep(nanoseconds: 550_000_000)
            guard !Task.isCancelled else { return }
            self.writePayloadInBackground(snapshot, to: url)
        }
    }

    func flushSaveNow() {
        pendingSaveTask?.cancel()
        pendingSaveTask = nil
        let snapshot = makeBackupPayload()
        writePayloadInBackground(snapshot, to: storeFileURL)
    }

    private func writePayloadInBackground(_ payload: FamilyBackupPayload, to url: URL) {
        persistenceQueue.async {
            guard let encoded = try? JSONEncoder().encode(payload) else { return }
            try? encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }
}
