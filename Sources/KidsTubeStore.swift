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
    @Published var frameCharactersEnabled: Bool = true
    @Published var language: AppLanguage = .vi
    @Published var biometricEnabled: Bool = true
    @Published var defaultModerationMode: ChannelModerationMode = .modeAAuto

    // Auto-Refresh & Auto-Categorize Controls
    @Published var autoRefreshEnabled: Bool = true
    @Published var autoRefreshIntervalMinutes: Int = 30
    @Published var autoCategorizeEnabled: Bool = true
    @Published var allowShorts: Bool = false
    @Published var lastGlobalSyncAt: Date? = nil

    // Kids Mode Navigation & Filters (Auto-refresh O(1) filtered feed cache on change)
    @Published var selectedTab: KidsTab = .home
    @Published var selectedCategory: LearningCategory = .all {
        didSet { if oldValue != selectedCategory { rebuildFilteredCache() } }
    }
    @Published var selectedChannelId: String? = nil {
        didSet { if oldValue != selectedChannelId { rebuildFilteredCache() } }
    }
    @Published var selectedPlaylistId: String? = nil {
        didSet { if oldValue != selectedPlaylistId { rebuildFilteredCache() } }
    }
    @Published var searchQuery: String = "" {
        didSet { if oldValue != searchQuery { rebuildFilteredCache() } }
    }

    // Active Playback & Live Timer State
    @Published var activeVideo: ManagedVideo? = nil
    @Published var isPlayerMinimized: Bool = false
    @Published var activeResumeSeconds: Int = 0
    @Published var isTimeLimitLocked: Bool = false
    @Published var timeLockReason: String = ""

    @Published var isSyncing: Bool = false
    @Published var feedRefreshGeneration: Int = 0
    @Published var toastMessage: String? = nil
    @Published var toastIsError: Bool = false

    // Automatic Multi-Device Family Sync State (Forwarded to @Published for instant SwiftUI updates)
    let familySync = FamilySyncCoordinator()
    @Published var syncConfig: FamilySyncConfiguration = FamilySyncConfiguration.defaultConfig()
    @Published var settingsRevision: Int = 0
    @Published var settingsUpdatedAt: Date = Date.distantPast
    @Published var activityRevision: Int = 0
    @Published var activityUpdatedAt: Date = Date.distantPast
    @Published var lastModifiedByDevice: String = UIDevice.current.name
    @Published var syncHealthState: SyncHealthState = .idle
    @Published var syncConnectedWiFiPeers: [String] = []
    @Published var syncLastSyncedAt: Date? = nil
    @Published var syncLastRemoteDeviceName: String = ""
    @Published var syncRecentLogs: [SyncLogEntry] = []

    var syncRevision: Int { settingsRevision }

    private var syncCancellables = Set<AnyCancellable>()
    private var isApplyingRemoteSync: Bool = false

    private let storeFileURL: URL
    private let legacyStoreFileURL: URL
    private let persistenceQueue = DispatchQueue(label: "com.minhvuongtech.bapbotv.persistence", qos: .utility)
    private var pendingSaveTask: Task<Void, Never>?
    private var toastDismissTask: Task<Void, Never>?
    private var screenTimeTimer: AnyCancellable?
    private var autoRefreshTimer: AnyCancellable?
    private var isAppActive: Bool = true
    private var unsavedWatchTickCounter: Int = 0
    private var pendingHistoryWatchSeconds: [String: Int] = [:]
    private var activeSyncOps: Int = 0
    private var isFullChannelSyncRunning: Bool = false
    private var lastDayCheckStamp: String = ""
    private var lastDayCheckAt: Date = Date.distantPast

    // O(1) Precomputed Derived Indexes (Eliminates O(N*M) Set allocations during 60fps SwiftUI scrolling)
    private var cachedChannelsById: [String: ManagedChannel] = [:]
    private var cachedPlaylistVideoIDsByChannel: [String: Set<String>] = [:]
    private var cachedPlaylistIDsByChannel: [String: Set<String>] = [:]
    private var cachedActiveFavoriteIDSet: Set<String> = []
    private var cachedApprovedChannels: [ManagedChannel] = []
    private var discoveryFeedOrder: [String] = []
    private var cachedApprovedVideos: [ManagedVideo] = []
    private var cachedDiscoveryVideos: [ManagedVideo] = []
    private var cachedApprovedVideosById: [String: ManagedVideo] = [:]
    private var cachedVisibleCountByChannel: [String: Int] = [:]
    private var cachedCategoryCounts: [LearningCategory: Int] = [:]
    private var cachedPendingVideos: [ManagedVideo] = []
    private var cachedApprovedStatusCount: Int = 0
    private var cachedBlockedStatusCount: Int = 0
    private var cachedTotalShortsCount: Int = 0
    private var cachedContinueWatching: [(video: ManagedVideo, position: Int)] = []
    private var cachedFavoriteVideos: [ManagedVideo] = []
    private var cachedHistoryForActiveChild: [WatchHistoryEntry] = []
    private var cachedCategoryWatchStats: [(category: LearningCategory, minutes: Int)] = []
    private var cachedFilteredVideos: [ManagedVideo] = []

    private func beginSyncOp() {
        activeSyncOps += 1
        isSyncing = true
    }

    private func endSyncOp() {
        activeSyncOps = max(0, activeSyncOps - 1)
        isSyncing = activeSyncOps > 0
    }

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
        rebuildDerivedCache()
        evaluateScreenTimeLock()
        bindFamilySync()
        startTimers()
    }

    deinit {
        screenTimeTimer?.cancel()
        autoRefreshTimer?.cancel()
        pendingSaveTask?.cancel()
        toastDismissTask?.cancel()
        syncCancellables.removeAll()
    }

    static func todayStamp() -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    func setAppActive(_ active: Bool) {
        isAppActive = active
        familySync.setAppActive(active)
        if !active {
            PersistentYouTubePlayerEngine.shared.pauseForBackground()
            flushSaveNow()
        }
    }

    private func bindFamilySync() {
        syncConfig = familySync.config

        familySync.provideCurrentSnapshot = { [weak self] in
            guard let self = self else {
                let fallback = FamilyBackupPayload(
                    version: 3, children: [], activeChildId: "", channels: [], videos: [], history: [],
                    themeMode: .system, language: .vi, biometricEnabled: true, defaultModerationMode: .modeAAuto
                )
                return FamilySyncSnapshot(
                    payload: fallback,
                    settingsRevision: 0,
                    settingsUpdatedAt: Date.distantPast,
                    activityRevision: 0,
                    activityUpdatedAt: Date.distantPast
                )
            }
            return FamilySyncSnapshot(
                payload: self.makeBackupPayload(),
                settingsRevision: self.settingsRevision,
                settingsUpdatedAt: self.settingsUpdatedAt,
                activityRevision: self.activityRevision,
                activityUpdatedAt: self.activityUpdatedAt
            )
        }

        familySync.onReceiveRemotePayload = { [weak self] payload, deviceName, sourceLabel in
            self?.applyRemoteSyncedPayload(
                payload,
                remoteDeviceName: deviceName,
                sourceLabel: sourceLabel
            ) ?? false
        }

        familySync.$config
            .receive(on: DispatchQueue.main)
            .sink { [weak self] cfg in self?.syncConfig = cfg }
            .store(in: &syncCancellables)

        familySync.$healthState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in self?.syncHealthState = state }
            .store(in: &syncCancellables)

        familySync.$connectedWiFiPeers
            .receive(on: DispatchQueue.main)
            .sink { [weak self] peers in self?.syncConnectedWiFiPeers = peers }
            .store(in: &syncCancellables)

        familySync.$lastSyncedAt
            .receive(on: DispatchQueue.main)
            .sink { [weak self] dt in self?.syncLastSyncedAt = dt }
            .store(in: &syncCancellables)

        familySync.$lastRemoteDeviceName
            .receive(on: DispatchQueue.main)
            .sink { [weak self] name in self?.syncLastRemoteDeviceName = name }
            .store(in: &syncCancellables)

        familySync.$recentLogs
            .receive(on: DispatchQueue.main)
            .sink { [weak self] logs in self?.syncRecentLogs = logs }
            .store(in: &syncCancellables)
    }

    func updateSyncConfig(_ updated: FamilySyncConfiguration) {
        syncConfig = updated
        familySync.updateConfig(updated)
    }

    func notifyParentalPINChanged() {
        saveToDisk()
    }

    var syncLastSyncedLabel: String {
        guard let dt = syncLastSyncedAt else {
            return language == .vi ? "Chưa đồng bộ" : "Not synced yet"
        }
        let sec = Int(Date().timeIntervalSince(dt))
        if sec < 45 {
            return language == .vi ? "Vừa xong" : "Just now"
        } else if sec < 3600 {
            let m = sec / 60
            return language == .vi ? "\(m) phút trước" : "\(m)m ago"
        } else {
            let h = sec / 3600
            return language == .vi ? "\(h) giờ trước" : "\(h)h ago"
        }
    }

    func triggerManualFamilySync() {
        Task { [weak self] in
            await self?.familySync.syncNow(pushIfNewer: true)
        }
    }

    func exportSmartSyncCode() -> String? {
        familySync.exportPairingInviteCode(includeSnapshot: makeBackupPayload())
    }

    @discardableResult
    private func applyRemoteSyncedPayload(
        _ incoming: FamilyBackupPayload,
        remoteDeviceName: String,
        sourceLabel: String
    ) -> Bool {
        guard !incoming.children.isEmpty else { return false }
        isApplyingRemoteSync = true
        defer { isApplyingRemoteSync = false }

        let remoteSettingsRev = incoming.settingsRevision ?? incoming.syncRevision ?? 0
        let remoteSettingsAt = incoming.settingsUpdatedAt ?? incoming.lastModifiedAt ?? Date.distantPast
        let remoteActivityRev = incoming.activityRevision ?? 0
        let remoteActivityAt = incoming.activityUpdatedAt ?? incoming.lastModifiedAt ?? Date.distantPast

        let shouldApplySettings = remoteSettingsRev > settingsRevision
            || (remoteSettingsRev == settingsRevision && remoteSettingsAt > settingsUpdatedAt.addingTimeInterval(1.0))

        var didMutateAny = false
        let previousLocalChildId = activeChildId
        let previousTheme = festiveTheme

        // Flush any buffered local watch ticks before merging remote history
        flushPendingHistoryWatchSeconds()

        // 1. Always merge Watch History (latest timestamp per child+video)
        var histMap = Dictionary(history.map { ($0.id, $0) }, uniquingKeysWith: { a, b in a.lastWatchedAt >= b.lastWatchedAt ? a : b })
        var histChanged = false
        for entry in incoming.history {
            if let existing = histMap[entry.id] {
                if entry.lastWatchedAt > existing.lastWatchedAt || entry.watchedSeconds > existing.watchedSeconds {
                    var mergedEntry = entry.lastWatchedAt >= existing.lastWatchedAt ? entry : existing
                    mergedEntry.watchedSeconds = max(existing.watchedSeconds, entry.watchedSeconds)
                    histMap[entry.id] = mergedEntry
                    histChanged = true
                }
            } else {
                histMap[entry.id] = entry
                histChanged = true
            }
        }
        if histChanged {
            self.history = Array(histMap.values.sorted { $0.lastWatchedAt > $1.lastWatchedAt }.prefix(120))
            didMutateAny = true
        }

        // 2. Apply Settings / Channels / Videos / Profiles ONLY if remote settings revision is newer
        if shouldApplySettings {
            let localChildMap = Dictionary(children.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            var mergedChildren: [ChildProfile] = []
            for var remoteChild in incoming.children {
                if let localChild = localChildMap[remoteChild.id] {
                    if localChild.watchedDateStamp == remoteChild.watchedDateStamp {
                        let remoteReset = remoteChild.lastTimeResetAt ?? .distantPast
                        let localReset = localChild.lastTimeResetAt ?? .distantPast
                        if remoteReset <= localReset {
                            remoteChild.watchedSecondsToday = max(localChild.watchedSecondsToday, remoteChild.watchedSecondsToday)
                        }
                    }
                    // Union favorites if activity on local was newer than remote settings
                    if activityUpdatedAt > remoteSettingsAt {
                        var favs = remoteChild.favoriteVideoIDs
                        for fid in localChild.favoriteVideoIDs where !favs.contains(fid) {
                            favs.append(fid)
                        }
                        remoteChild.favoriteVideoIDs = favs
                    }
                }
                mergedChildren.append(remoteChild)
            }

            self.children = mergedChildren
            self.activeChildId = mergedChildren.contains(where: { $0.id == previousLocalChildId })
                ? previousLocalChildId
                : incoming.activeChildId
            self.channels = incoming.channels
            self.videos = incoming.videos
            self.themeMode = incoming.themeMode
            self.language = incoming.language
            self.biometricEnabled = incoming.biometricEnabled
            self.defaultModerationMode = incoming.defaultModerationMode
            self.autoRefreshEnabled = incoming.autoRefreshEnabled ?? true
            self.autoRefreshIntervalMinutes = incoming.autoRefreshIntervalMinutes ?? 30
            self.autoCategorizeEnabled = incoming.autoCategorizeEnabled ?? true
            self.allowShorts = incoming.allowShorts ?? false
            let nextTheme = incoming.festiveTheme ?? .classic
            self.festiveTheme = nextTheme
            self.themeEffectsEnabled = incoming.themeEffectsEnabled ?? true
            self.frameCharactersEnabled = incoming.frameCharactersEnabled ?? true
            if let remoteSyncAt = incoming.lastGlobalSyncAt {
                if let localSyncAt = self.lastGlobalSyncAt {
                    self.lastGlobalSyncAt = max(localSyncAt, remoteSyncAt)
                } else {
                    self.lastGlobalSyncAt = remoteSyncAt
                }
            }

            // Sync Parental PIN automatically (encrypted E2E in payload)
            ParentalSecurityVault.importSyncedPINCredentials(
                hashV2: incoming.syncedPinHashV2,
                salt: incoming.syncedPinSalt
            )

            self.settingsRevision = remoteSettingsRev
            self.settingsUpdatedAt = remoteSettingsAt
            self.lastModifiedByDevice = remoteDeviceName
            didMutateAny = true

            if nextTheme != previousTheme {
                applyHomeScreenAppIcon(for: nextTheme)
            }
        } else {
            // Even if local settings are newer, still merge remote watch time & favorites for matching kids!
            let remoteChildMap = Dictionary(incoming.children.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for idx in children.indices {
                if let remoteChild = remoteChildMap[children[idx].id],
                   remoteChild.watchedDateStamp == children[idx].watchedDateStamp {
                    let localReset = children[idx].lastTimeResetAt ?? .distantPast
                    let remoteReset = remoteChild.lastTimeResetAt ?? .distantPast
                    if remoteReset >= localReset && remoteChild.watchedSecondsToday > children[idx].watchedSecondsToday {
                        children[idx].watchedSecondsToday = remoteChild.watchedSecondsToday
                        didMutateAny = true
                    }
                    if remoteActivityAt > activityUpdatedAt && remoteChild.favoriteVideoIDs != children[idx].favoriteVideoIDs {
                        children[idx].favoriteVideoIDs = remoteChild.favoriteVideoIDs
                        didMutateAny = true
                    }
                }
            }
        }

        if remoteActivityRev > activityRevision {
            self.activityRevision = remoteActivityRev
            self.activityUpdatedAt = max(self.activityUpdatedAt, remoteActivityAt)
        }

        rebuildDerivedCache()
        // Stop playback immediately if currently playing channel/video was locked/blocked/hidden on another device
        if let playing = activeVideo {
            let stillAllowed = cachedApprovedVideosById[playing.id] != nil
            if !stillAllowed {
                stopActivePlayback()
            }
        }

        if didMutateAny {
            sanitizeState()
            refreshDailyCountersIfNeeded(force: true)
            evaluateScreenTimeLock()
            writeLocalOnlyToDisk()
            if shouldApplySettings {
                showToast(
                    language == .vi
                        ? "Đã tự động đồng bộ cài đặt từ \(remoteDeviceName) (\(sourceLabel))"
                        : "Auto-synced settings from \(remoteDeviceName) (\(sourceLabel))",
                    isError: false
                )
            }
        }
        return didMutateAny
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
            lastTimeResetAt: nil,
            favoriteVideoIDs: []
        )
    }

    var remainingSecondsToday: Int {
        let limit = max(5, activeChild.dailyLimitMinutes) * 60
        return max(0, limit - activeChild.watchedSecondsToday)
    }

    // MARK: - O(1) Derived Index Rebuilder (Single Pass, Zero Per-Scroll Allocations)

    private func rebuildDerivedCache() {
        // 1. Channel lookups & precomputed playlist ID/video sets (built ONCE per data mutation!)
        var chById: [String: ManagedChannel] = [:]
        chById.reserveCapacity(channels.count)
        var plVidSets: [String: Set<String>] = [:]
        var plIDSets: [String: Set<String>] = [:]

        for ch in channels {
            chById[ch.id] = ch
            if ch.isRestrictedToPlaylists {
                plVidSets[ch.id] = Set(ch.playlists.flatMap { $0.videoIDs })
                plIDSets[ch.id] = Set(ch.playlists.map { $0.id })
            }
        }
        cachedChannelsById = chById
        cachedPlaylistVideoIDsByChannel = plVidSets
        cachedPlaylistIDsByChannel = plIDSets

        // 2. Active child favorites & approved channels
        let child = activeChild
        let cid = child.id
        cachedActiveFavoriteIDSet = Set(child.favoriteVideoIDs)

        let approvedChs = channels.filter { ch in
            ch.status == .approved && (ch.allowedChildIDs.isEmpty || ch.allowedChildIDs.contains(cid))
        }
        cachedApprovedChannels = approvedChs

        var activeChById: [String: ManagedChannel] = [:]
        activeChById.reserveCapacity(approvedChs.count)
        var restrictedActiveChannels: [ManagedChannel] = []
        for ch in approvedChs {
            activeChById[ch.id] = ch
            if ch.isRestrictedToPlaylists {
                restrictedActiveChannels.append(ch)
            }
        }

        // 3. Single pass over `videos`: compute status counts, shorts count, approved feed, category counts, and per-channel visible counts!
        var approvedList: [ManagedVideo] = []
        approvedList.reserveCapacity(videos.count)
        var approvedById: [String: ManagedVideo] = [:]
        var pendingList: [ManagedVideo] = []
        var approvedCnt = 0
        var blockedCnt = 0
        var shortsCnt = 0
        var catCounts: [LearningCategory: Int] = [:]
        var chVisibleCounts: [String: Int] = [:]
        let allRestrictedChannels = channels.filter { $0.isRestrictedToPlaylists }

        for vid in videos {
            if vid.isShortVideo { shortsCnt += 1 }

            switch vid.status {
            case .approved:
                approvedCnt += 1

                // Per-channel visible count (for Parent & Kids channel badges)
                if let directCh = chById[vid.channelId],
                   videoMatchesChannelFast(vid, channel: directCh, plVidSets: plVidSets, plIDSets: plIDSets) {
                    chVisibleCounts[directCh.id, default: 0] += 1
                }
                for plCh in allRestrictedChannels where plCh.id != vid.channelId {
                    if plVidSets[plCh.id]?.contains(vid.id) == true {
                        chVisibleCounts[plCh.id, default: 0] += 1
                    }
                }

                // Active child approved feed membership
                var isVisibleForChild = false
                if let activeCh = activeChById[vid.channelId],
                   videoMatchesChannelFast(vid, channel: activeCh, plVidSets: plVidSets, plIDSets: plIDSets) {
                    isVisibleForChild = true
                } else {
                    for plCh in restrictedActiveChannels where plCh.id != vid.channelId {
                        if plVidSets[plCh.id]?.contains(vid.id) == true {
                            isVisibleForChild = true
                            break
                        }
                    }
                }

                if isVisibleForChild {
                    approvedList.append(vid)
                    approvedById[vid.id] = vid
                    for cat in vid.categories {
                        catCounts[cat, default: 0] += 1
                    }
                }

            case .pending:
                pendingList.append(vid)
            case .blocked:
                blockedCnt += 1
            }
        }

        cachedApprovedVideos = approvedList
        if discoveryFeedOrder.isEmpty {
            cachedDiscoveryVideos = approvedList
        } else {
            var ordered: [ManagedVideo] = []
            ordered.reserveCapacity(approvedList.count)
            var used = Set<String>()
            for vidId in discoveryFeedOrder {
                if let vid = approvedById[vidId], used.insert(vidId).inserted {
                    ordered.append(vid)
                }
            }
            for vid in approvedList where used.insert(vid.id).inserted {
                ordered.append(vid)
            }
            cachedDiscoveryVideos = ordered
        }
        cachedApprovedVideosById = approvedById
        cachedPendingVideos = pendingList
        cachedApprovedStatusCount = approvedCnt
        cachedBlockedStatusCount = blockedCnt
        cachedTotalShortsCount = shortsCnt
        cachedCategoryCounts = catCounts
        cachedVisibleCountByChannel = chVisibleCounts

        // 4. Favorites, History, Continue Watching & Category Watch Stats (precomputed O(1) for 60fps tabs!)
        cachedFavoriteVideos = approvedList.filter { cachedActiveFavoriteIDSet.contains($0.id) }

        let allChildHist = history.filter { $0.childId == cid }
        let approvedChildHist = allChildHist
            .filter { approvedById[$0.videoId] != nil }
            .sorted { $0.lastWatchedAt > $1.lastWatchedAt }
        cachedHistoryForActiveChild = approvedChildHist

        cachedContinueWatching = approvedChildHist
            .filter { $0.lastPositionSeconds >= 10 }
            .prefix(8)
            .compactMap { entry in
                guard let vid = approvedById[entry.videoId] else { return nil }
                return (vid, entry.lastPositionSeconds)
            }

        var catWatchTotals: [LearningCategory: Int] = [:]
        for entry in allChildHist {
            catWatchTotals[entry.category, default: 0] += entry.watchedSeconds
        }
        cachedCategoryWatchStats = catWatchTotals
            .map { ($0.key, max(1, $0.value / 60)) }
            .sorted { $0.minutes > $1.minutes }

        rebuildFilteredCache()
    }

    private func rebuildFilteredCache() {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let selectedCh = selectedChannelId.flatMap { cachedChannelsById[$0] }

        // Fast path: general Home discovery feed (zero allocations)
        if selectedCh == nil && selectedCategory == .all && q.isEmpty {
            cachedFilteredVideos = cachedDiscoveryVideos
            return
        }

        let selectedPlVideoIDSet: Set<String>? = {
            guard let selCh = selectedCh,
                  let selPlId = selectedPlaylistId,
                  let pl = selCh.playlists.first(where: { $0.id == selPlId }) else {
                return nil
            }
            return Set(pl.videoIDs)
        }()

        let sourcePool = (selectedCh == nil && q.isEmpty) ? cachedDiscoveryVideos : cachedApprovedVideos
        cachedFilteredVideos = sourcePool.filter { vid in
            if let selCh = selectedCh {
                if !videoMatchesChannelForKids(vid, channel: selCh) { return false }
                if let selPlId = selectedPlaylistId, let plSet = selectedPlVideoIDSet {
                    if !plSet.contains(vid.id) && vid.playlistId != selPlId { return false }
                }
            }
            if selectedCategory != .all, !vid.categories.contains(selectedCategory) {
                return false
            }
            if !q.isEmpty {
                let matchTitle = vid.title.lowercased().contains(q)
                let matchChannel = vid.channelName.lowercased().contains(q)
                let matchCat = vid.categories.contains {
                    $0.title(lang: .vi).lowercased().contains(q) || $0.title(lang: .en).lowercased().contains(q)
                }
                if !matchTitle && !matchChannel && !matchCat { return false }
            }
            return true
        }
    }

    private func videoMatchesChannelFast(
        _ vid: ManagedVideo,
        channel: ManagedChannel,
        plVidSets: [String: Set<String>],
        plIDSets: [String: Set<String>]
    ) -> Bool {
        guard vid.status == .approved else { return false }

        if channel.isRestrictedToPlaylists {
            if plVidSets[channel.id]?.contains(vid.id) == true { return true }
            if vid.channelId == channel.id,
               let pid = vid.playlistId,
               plIDSets[channel.id]?.contains(pid) == true {
                return true
            }
            return false
        }

        guard vid.channelId == channel.id else { return false }
        if channel.moderationMode == .modeCManual {
            return vid.isManualAdded == true
        }
        if !allowShorts && vid.isShortVideo && vid.isManualAdded != true {
            return false
        }
        return true
    }

    var approvedChannelsForActiveChild: [ManagedChannel] {
        cachedApprovedChannels
    }

    func videoMatchesChannelForKids(_ vid: ManagedVideo, channel: ManagedChannel) -> Bool {
        videoMatchesChannelFast(
            vid,
            channel: channel,
            plVidSets: cachedPlaylistVideoIDsByChannel,
            plIDSets: cachedPlaylistIDsByChannel
        )
    }

    var approvedVideosForActiveChild: [ManagedVideo] {
        cachedApprovedVideos
    }

    var approvedVideosById: [String: ManagedVideo] {
        cachedApprovedVideosById
    }

    func visibleVideoCount(for channel: ManagedChannel) -> Int {
        cachedVisibleCountByChannel[channel.id] ?? 0
    }

    func categoryVideoCount(for category: LearningCategory) -> Int {
        cachedCategoryCounts[category] ?? 0
    }

    var approvedStatusCount: Int { cachedApprovedStatusCount }
    var blockedStatusCount: Int { cachedBlockedStatusCount }

    func setFestiveTheme(_ theme: FestiveTheme) {
        festiveTheme = theme
        saveToDisk()
        applyHomeScreenAppIcon(for: theme)
    }

    private func applyHomeScreenAppIcon(for theme: FestiveTheme) {
        guard isAppActive, UIApplication.shared.supportsAlternateIcons else { return }
        let targetName = theme.alternateIconName
        guard UIApplication.shared.alternateIconName != targetName else { return }
        UIApplication.shared.setAlternateIconName(targetName) { _ in }
    }

    func setAllowShorts(_ enabled: Bool) {
        guard allowShorts != enabled else { return }
        allowShorts = enabled
        if !enabled && activeVideo?.isShortVideo == true {
            stopActivePlayback()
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
        cachedFilteredVideos
    }

    var favoriteVideosForActiveChild: [ManagedVideo] {
        cachedFavoriteVideos
    }

    var historyForActiveChild: [WatchHistoryEntry] {
        cachedHistoryForActiveChild
    }

    var continueWatchingVideos: [(video: ManagedVideo, position: Int)] {
        cachedContinueWatching
    }

    var pendingVideos: [ManagedVideo] {
        cachedPendingVideos
    }

    var categoryWatchStats: [(category: LearningCategory, minutes: Int)] {
        cachedCategoryWatchStats
    }

    func channel(for id: String) -> ManagedChannel? {
        cachedChannelsById[id] ?? channels.first(where: { $0.id == id })
    }

    func channelColor(for channelId: String) -> Color {
        if let hex = cachedChannelsById[channelId]?.avatarColorHex {
            return ColorHex.color(from: hex)
        }
        return BrandPalette.red
    }

    func channelAvatarURL(for channelId: String) -> String? {
        cachedChannelsById[channelId]?.avatarURL
    }

    func isChannelAdded(_ channelId: String) -> Bool {
        cachedChannelsById[channelId] != nil
    }

    func isFavorite(_ videoId: String) -> Bool {
        cachedActiveFavoriteIDSet.contains(videoId)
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
            let fallback = cachedChannelsById[vid.channelId]?.category ?? vid.primaryCategory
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
        selectedPlaylistId = nil
        selectedCategory = .all
        discoveryFeedOrder = []
        if activeVideo != nil { stopActivePlayback() }
        refreshDailyCountersIfNeeded(force: true)
        evaluateScreenTimeLock()
        saveActivityToDisk()
    }

    func toggleFavorite(_ video: ManagedVideo) {
        guard let idx = children.firstIndex(where: { $0.id == activeChild.id }) else { return }
        if let existing = children[idx].favoriteVideoIDs.firstIndex(of: video.id) {
            children[idx].favoriteVideoIDs.remove(at: existing)
        } else {
            children[idx].favoriteVideoIDs.insert(video.id, at: 0)
        }
        saveActivityToDisk()
    }

    func playVideo(_ video: ManagedVideo) {
        refreshDailyCountersIfNeeded()
        evaluateScreenTimeLock()
        guard !isTimeLimitLocked else { return }

        guard cachedApprovedVideosById[video.id] != nil,
              YouTubeValidator.isValidVideoID(video.id) else {
            showToast(language == .vi ? "Video chưa được phụ huynh phê duyệt." : "Video is not approved.", isError: true)
            return
        }

        // Immediate tactile confirmation on every video tap
        HapticFeedback.impactLight()

        // Activate playback audio session synchronously on user tap before WKWebView starts
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)

        // If tapping the exact video currently playing in the floating mini-player, expand smoothly without restarting!
        if activeVideo?.id == video.id {
            if isPlayerMinimized {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    isPlayerMinimized = false
                }
            }
            PersistentYouTubePlayerEngine.shared.ensurePlaying(videoId: video.id, startSeconds: activeResumeSeconds)
            return
        }

        let histKey = "\(activeChild.id)_\(video.id)"
        let resumeSec = history.first(where: { $0.id == histKey })?.lastPositionSeconds ?? 0
        activeResumeSeconds = resumeSec
        isPlayerMinimized = false
        // Kick off pre-warmed engine SYNCHRONOUSLY inside tap gesture (zero SwiftUI layout wait!)
        PersistentYouTubePlayerEngine.shared.play(videoId: video.id, startSeconds: resumeSec)
        activeVideo = video
        recordWatchStart(video: video)
    }

    func stopActivePlayback() {
        flushPendingHistoryWatchSeconds()
        PersistentYouTubePlayerEngine.shared.stopAndPark()
        AppOrientationDelegate.applyOrientation(AppOrientationDelegate.defaultUnlockedMask)
        isPlayerMinimized = false
        activeVideo = nil
    }

    func closePlayer() {
        stopActivePlayback()
        flushPendingHistoryWatchSeconds()
        unsavedWatchTickCounter = 0
        rebuildDerivedCache()
        flushSaveNow()
    }

    func pullToRefreshFeed() {
        Task { [weak self] in
            await self?.pullToRefreshFeedAsync()
        }
    }

    func pullToRefreshFeedAsync() async {
        let targets = channels.filter { $0.status == .approved && ($0.isRestrictedToPlaylists || $0.moderationMode != .modeCManual) }
        if syncConfig.autoSyncEnabled {
            triggerManualFamilySync()
        }
        if targets.isEmpty {
            rotateDiscoveryFeedOrder(pinnedFirstIDs: [])
            showToast(language == .vi ? "Đã làm mới danh sách đề xuất video!" : "Video feed refreshed!", isError: false)
        } else {
            await syncAllApprovedChannelsAsync(silent: false, rotateFeedOnManualRefresh: true)
        }
    }

    /// Builds a fresh, diverse round-robin discovery order across approved channels (putting brand-new & unwatched videos first).
    private func rotateDiscoveryFeedOrder(pinnedFirstIDs: [String]) {
        let pool = cachedApprovedVideos
        guard pool.count > 1 else {
            discoveryFeedOrder = pool.map { $0.id }
            feedRefreshGeneration += 1
            rebuildDerivedCache()
            return
        }

        let pinnedSet = Set(pinnedFirstIDs)
        let cid = activeChild.id
        let recentlyWatchedIDs = Set(
            history
                .filter { $0.childId == cid }
                .sorted { $0.lastWatchedAt > $1.lastWatchedAt }
                .prefix(8)
                .map { $0.videoId }
        )
        let previousTopID = cachedDiscoveryVideos.first?.id

        var bucketsByChannel: [String: [ManagedVideo]] = [:]
        for vid in pool where !pinnedSet.contains(vid.id) {
            bucketsByChannel[vid.channelId, default: []].append(vid)
        }

        var shuffledChannels = Array(bucketsByChannel.keys).shuffled()
        for chId in shuffledChannels {
            let items = bucketsByChannel[chId] ?? []
            let fresh = items.filter { !recentlyWatchedIDs.contains($0.id) }.shuffled()
            let recent = items.filter { recentlyWatchedIDs.contains($0.id) }.shuffled()
            bucketsByChannel[chId] = fresh + recent
        }

        var interleaved: [String] = []
        interleaved.reserveCapacity(pool.count)
        for pid in pinnedFirstIDs where cachedApprovedVideosById[pid] != nil {
            interleaved.append(pid)
        }

        var cursorByChannel: [String: Int] = [:]
        var madeProgress = true
        while madeProgress {
            madeProgress = false
            for chId in shuffledChannels {
                let idx = cursorByChannel[chId, default: 0]
                if let list = bucketsByChannel[chId], idx < list.count {
                    interleaved.append(list[idx].id)
                    cursorByChannel[chId] = idx + 1
                    madeProgress = true
                }
            }
            if shuffledChannels.count > 2 {
                shuffledChannels.shuffle()
            }
        }

        // Guarantee #1 card visibly updates on manual refresh when >= 2 videos exist
        if pinnedFirstIDs.isEmpty,
           let prevTop = previousTopID,
           interleaved.first == prevTop,
           interleaved.count > 1 {
            let swapIdx = interleaved.firstIndex(where: { $0 != prevTop }) ?? 1
            interleaved.swapAt(0, swapIdx)
        }

        withAnimation(.easeInOut(duration: 0.24)) {
            discoveryFeedOrder = interleaved
            feedRefreshGeneration += 1
            rebuildDerivedCache()
        }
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
            if completed {
                rebuildDerivedCache()
            }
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
        saveActivityToDisk()
    }

    // MARK: - Live Screen Time & Periodic Auto-Refresh Timers

    private func startTimers() {
        screenTimeTimer = Timer.publish(every: 5, tolerance: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tickScreenTime()
            }

        autoRefreshTimer = Timer.publish(every: 60, tolerance: 5.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.performAutoRefreshIfNeeded(force: false)
            }
    }

    private func flushPendingHistoryWatchSeconds() {
        guard !pendingHistoryWatchSeconds.isEmpty else { return }
        let pending = pendingHistoryWatchSeconds
        pendingHistoryWatchSeconds.removeAll()
        let now = Date()
        for (histKey, deltaSec) in pending where deltaSec > 0 {
            if let hIdx = history.firstIndex(where: { $0.id == histKey }) {
                history[hIdx].watchedSeconds += deltaSec
                history[hIdx].lastWatchedAt = now
            }
        }
    }

    private func tickScreenTime() {
        guard isAppActive else { return }
        refreshDailyCountersIfNeeded()
        if let playing = activeVideo,
           PersistentYouTubePlayerEngine.shared.isPlaying,
           let idx = children.firstIndex(where: { $0.id == activeChild.id }) {
            children[idx].watchedSecondsToday += 5
            let histKey = "\(activeChild.id)_\(playing.id)"
            pendingHistoryWatchSeconds[histKey, default: 0] += 5
            unsavedWatchTickCounter += 1
            if unsavedWatchTickCounter >= 6 { // Flush batched history ticks & persist every 30s (cuts @Published churn in half!)
                unsavedWatchTickCounter = 0
                flushPendingHistoryWatchSeconds()
                saveActivityToDisk()
            }
        }
        evaluateScreenTimeLock()
    }

    func evaluateScreenTimeLock() {
        let child = activeChild
        var nextLocked = false
        var nextReason = ""

        if child.isPaused {
            nextLocked = true
            nextReason = language == .vi
                ? "Phụ huynh đang tạm dừng ứng dụng cho \(child.nickname)."
                : "App is currently paused by parent for \(child.nickname)."
        } else if child.enforceTimeWindow {
            let hour = Calendar.current.component(.hour, from: Date())
            if hour < child.allowedStartHour || hour >= child.allowedEndHour {
                nextLocked = true
                nextReason = language == .vi
                    ? "Khung giờ xem của \(child.nickname) là \(child.allowedStartHour):00 – \(child.allowedEndHour):00."
                    : "Allowed viewing hours: \(child.allowedStartHour):00 – \(child.allowedEndHour):00."
            }
        } else {
            let limitSec = max(5, child.dailyLimitMinutes) * 60
            if child.watchedSecondsToday >= limitSec {
                nextLocked = true
                nextReason = language == .vi
                    ? "Đã đến giờ nghỉ ngơi rồi! Bé hãy đứng dậy vận động và thư giãn nhé!"
                    : "Time for a break! Let's stretch, move around, and rest your eyes."
            }
        }

        // Only mutate @Published properties when values actually change (prevents 5-second idle SwiftUI redraws!)
        if isTimeLimitLocked != nextLocked {
            isTimeLimitLocked = nextLocked
        }
        if timeLockReason != nextReason {
            timeLockReason = nextReason
        }
        if nextLocked && activeVideo != nil {
            stopActivePlayback()
        }
    }

    func refreshDailyCountersIfNeeded(force: Bool = false) {
        let now = Date()
        if !force && !lastDayCheckStamp.isEmpty && now.timeIntervalSince(lastDayCheckAt) < 60 {
            return
        }
        let today = KidsTubeStore.todayStamp()
        lastDayCheckStamp = today
        lastDayCheckAt = now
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
            lastTimeResetAt: nil,
            favoriteVideoIDs: []
        )
        children.append(profile)
        activeChildId = profile.id
        saveToDisk()
        showToast(language == .vi ? "Đã tạo hồ sơ cho \(clean)" : "Created profile for \(clean)", isError: false)
    }

    func updateChild(_ updated: ChildProfile) {
        guard let idx = children.firstIndex(where: { $0.id == updated.id }) else { return }
        let oldSymbol = children[idx].avatarSymbol
        if oldSymbol.hasPrefix("photo:") && !updated.avatarSymbol.hasPrefix("photo:") {
            ChildPhotoStorage.removePhotos(for: updated.id)
        }
        children[idx] = updated
        evaluateScreenTimeLock()
        saveToDisk()
    }

    func deleteChild(_ child: ChildProfile) {
        guard children.count > 1 else {
            showToast(language == .vi ? "Cần giữ ít nhất 1 hồ sơ bé." : "At least one child profile is required.", isError: true)
            return
        }
        ChildPhotoStorage.removePhotos(for: child.id)
        let deletingActive = (activeChildId == child.id)
        let deletedPrefix = "\(child.id)_"
        for key in Array(pendingHistoryWatchSeconds.keys) where key.hasPrefix(deletedPrefix) {
            pendingHistoryWatchSeconds.removeValue(forKey: key)
        }
        children.removeAll { $0.id == child.id }
        history.removeAll { $0.childId == child.id }
        if deletingActive {
            if activeVideo != nil { stopActivePlayback() }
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
        children[idx].lastTimeResetAt = Date()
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
            if activeVideo?.channelId == channel.id { stopActivePlayback() }
            if selectedChannelId == channel.id { selectedChannelId = nil; selectedPlaylistId = nil }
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
        if mode == .modeAAuto {
            // Switching back to Default ("Show all channel videos") lifts playlist restriction & syncs full channel
            channels[idx].restrictToPlaylists = false
            saveToDisk()
            syncSingleChannel(channels[idx])
        } else {
            saveToDisk()
        }
    }

    func setChannelRestrictToPlaylists(_ channel: ManagedChannel, restricted: Bool) {
        guard let idx = channels.firstIndex(where: { $0.id == channel.id }) else { return }
        if restricted && channels[idx].playlists.isEmpty {
            showToast(language == .vi ? "Kênh chưa có playlist nào." : "Channel has no playlists yet.", isError: true)
            return
        }
        channels[idx].restrictToPlaylists = restricted
        if !restricted {
            channels[idx].moderationMode = .modeAAuto
        }
        // Immediately stop playback if active video is no longer permitted under playlist restriction
        rebuildDerivedCache()
        if let playing = activeVideo, playing.channelId == channel.id {
            let stillAllowed = cachedApprovedVideosById[playing.id] != nil
            if !stillAllowed { stopActivePlayback() }
        }
        saveToDisk()
        if !restricted {
            syncSingleChannel(channels[idx])
        }
        showToast(
            language == .vi
                ? (restricted ? "\(channel.name): Chỉ hiển thị video trong Playlist." : "\(channel.name): Đã bật hiển thị tất cả video của kênh.")
                : (restricted ? "\(channel.name): Playlist videos only." : "\(channel.name): Showing all channel videos."),
            isError: false
        )
    }

    // MARK: - Channel Ordering (Synced Automatically Across Devices)

    func moveChannels(fromOffsets source: IndexSet, toOffset destination: Int) {
        channels.move(fromOffsets: source, toOffset: destination)
        saveToDisk()
    }

    func moveChannel(_ channel: ManagedChannel, by delta: Int) {
        guard let idx = channels.firstIndex(where: { $0.id == channel.id }) else { return }
        let target = idx + delta
        guard target >= 0 && target < channels.count else { return }
        let item = channels.remove(at: idx)
        channels.insert(item, at: target)
        saveToDisk()
    }

    func sortChannelsAlphabetically() {
        channels.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        saveToDisk()
        showToast(language == .vi ? "Đã sắp xếp kênh theo thứ tự A → Z." : "Sorted channels A → Z.", isError: false)
    }

    func sortChannelsByCategory() {
        channels.sort { lhs, rhs in
            if lhs.category != rhs.category {
                return lhs.category.title(lang: language).localizedCaseInsensitiveCompare(rhs.category.title(lang: language)) == .orderedAscending
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        saveToDisk()
        showToast(language == .vi ? "Đã nhóm kênh theo chủ đề." : "Grouped channels by topic.", isError: false)
    }

    func sortChannelsByVideoCount() {
        channels.sort { lhs, rhs in
            let lCount = visibleVideoCount(for: lhs)
            let rCount = visibleVideoCount(for: rhs)
            if lCount != rCount { return lCount > rCount }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        saveToDisk()
        showToast(language == .vi ? "Đã sắp xếp kênh nhiều video lên đầu." : "Sorted by most videos.", isError: false)
    }

    func setAllChannelsToDefaultAutoMode() {
        var changed = false
        for idx in channels.indices {
            if channels[idx].moderationMode != .modeAAuto {
                channels[idx].moderationMode = .modeAAuto
                changed = true
            }
        }
        defaultModerationMode = .modeAAuto
        if changed {
            saveToDisk()
            syncAllApprovedChannels(silent: false)
        } else {
            showToast(language == .vi ? "Tất cả các kênh đã ở chế độ mặc định (hiện tất cả video)." : "All channels already show all videos.", isError: false)
        }
    }

    func removeChannel(byId channelId: String) {
        guard let ch = cachedChannelsById[channelId] ?? channels.first(where: { $0.id == channelId }) else { return }
        removeChannel(ch)
    }

    func removeChannel(_ channel: ManagedChannel) {
        let removedVideoIDs = Set(videos.filter { $0.channelId == channel.id }.map { $0.id })
        channels.removeAll { $0.id == channel.id }
        videos.removeAll { $0.channelId == channel.id }
        if !removedVideoIDs.isEmpty {
            history.removeAll { removedVideoIDs.contains($0.videoId) }
            for idx in children.indices {
                children[idx].favoriteVideoIDs.removeAll { removedVideoIDs.contains($0) }
            }
            for key in Array(pendingHistoryWatchSeconds.keys) {
                if let sep = key.lastIndex(of: "_"), removedVideoIDs.contains(String(key[key.index(after: sep)...])) {
                    pendingHistoryWatchSeconds.removeValue(forKey: key)
                }
            }
        }
        if activeVideo?.channelId == channel.id { stopActivePlayback() }
        if selectedChannelId == channel.id { selectedChannelId = nil; selectedPlaylistId = nil }
        saveToDisk()
        showToast(language == .vi ? "Đã gỡ kênh \(channel.name)" : "Removed \(channel.name)", isError: false)
    }

    func setVideoStatus(_ video: ManagedVideo, status: VideoApprovalStatus) {
        guard let idx = videos.firstIndex(where: { $0.id == video.id }) else { return }
        videos[idx].status = status
        if status != .approved && activeVideo?.id == video.id {
            stopActivePlayback()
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
        guard let ch = (channelId.flatMap { cachedChannelsById[$0] }) ?? channels.first(where: { $0.id == channelId }) ?? channels.first else {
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
            isShort: isShortFlag,
            playlistId: nil,
            isManualAdded: true
        )
        videos.removeAll { $0.id == vid }
        videos.insert(item, at: 0)
        saveToDisk()
        if ch.isRestrictedToPlaylists {
            showToast(
                language == .vi
                    ? "Đã lưu video. Lưu ý: \(ch.name) đang bật chế độ Chỉ xem Playlist."
                    : "Saved video. Note: \(ch.name) is in Playlist-only mode.",
                isError: false
            )
        } else {
            showToast(language == .vi ? "Đã duyệt & phân loại video." : "Video approved & categorized.", isError: false)
        }
    }

    @discardableResult
    func addManualPlaylist(urlOrId: String, customTitle: String = "", channelId: String?) async -> Bool {
        guard let playlistId = YouTubeValidator.extractPlaylistID(from: urlOrId) else {
            showToast(
                language == .vi
                    ? "Link hoặc mã Playlist YouTube không hợp lệ (cần có list=PL...)."
                    : "Invalid YouTube Playlist URL or ID.",
                isError: true
            )
            return false
        }
        guard let chIdx = channels.firstIndex(where: { $0.id == channelId }) ?? (channels.isEmpty ? nil : 0) else {
            showToast(language == .vi ? "Hãy thêm ít nhất 1 kênh trước." : "Add at least one channel first.", isError: true)
            return false
        }

        let targetChannel = channels[chIdx]
        beginSyncOp()
        defer { endSyncOp() }

        do {
            let fetched = try await YouTubeSyncService.fetchPlaylistVideos(
                playlistId: playlistId,
                for: targetChannel,
                autoCategorize: autoCategorizeEnabled,
                limit: 150
            )
            // Re-resolve channel index safely after await (prevents Index-out-of-range if channels changed during fetch!)
            guard let freshIdx = channels.firstIndex(where: { $0.id == targetChannel.id }) else {
                showToast(language == .vi ? "Kênh đã bị gỡ trước khi tải xong Playlist." : "Channel was removed.", isError: true)
                return false
            }

            let cleanCustom = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalTitle = cleanCustom.isEmpty ? fetched.title : cleanCustom
            // Deduplicate videoIDs inside playlist preserving order
            var seenPlIDs = Set<String>()
            let videoIDs = fetched.videos.map { $0.id }.filter { seenPlIDs.insert($0).inserted }

            let managedPlaylist = ManagedPlaylist(
                id: playlistId,
                title: finalTitle,
                urlString: "https://www.youtube.com/playlist?list=\(playlistId)",
                videoIDs: videoIDs,
                lastSyncedAt: Date()
            )

            var list = channels[freshIdx].approvedPlaylists ?? []
            if let existingIdx = list.firstIndex(where: { $0.id == playlistId }) {
                list[existingIdx] = managedPlaylist
            } else {
                list.insert(managedPlaylist, at: 0)
            }
            channels[freshIdx].approvedPlaylists = list
            // Automatically restrict this channel strictly to the added playlist(s)!
            channels[freshIdx].restrictToPlaylists = true
            channels[freshIdx].lastSyncedAt = Date()

            _ = mergeVideos(fetched.videos, forcePlaylistApproval: true)
            lastGlobalSyncAt = Date()

            // Immediately stop active playback if playing video on this channel is NOT in the playlist(s)
            rebuildDerivedCache()
            if let playing = activeVideo, playing.channelId == targetChannel.id {
                let stillAllowed = cachedApprovedVideosById[playing.id] != nil
                if !stillAllowed { stopActivePlayback() }
            }

            saveToDisk()
            showToast(
                language == .vi
                    ? "Đã thêm Playlist '\(finalTitle)' (\(videoIDs.count) video) — \(targetChannel.name) chỉ xem video trong playlist."
                    : "Added Playlist '\(finalTitle)' (\(videoIDs.count) videos) — \(targetChannel.name) restricted to playlist.",
                isError: false
            )
            return true
        } catch {
            showToast(error.localizedDescription, isError: true)
            return false
        }
    }

    @discardableResult
    func addMultiplePlaylists(_ summaries: [YouTubeChannelPlaylistSummary], to channelId: String) async -> Int {
        guard !summaries.isEmpty else { return 0 }
        guard let targetChannel = cachedChannelsById[channelId] ?? channels.first(where: { $0.id == channelId }) else {
            showToast(language == .vi ? "Không tìm thấy kênh." : "Channel not found.", isError: true)
            return 0
        }

        beginSyncOp()
        defer { endSyncOp() }

        let shouldAutoCategorize = autoCategorizeEnabled
        var fetchedEntries: [(YouTubeChannelPlaylistSummary, FetchedYouTubePlaylist)] = []

        await withTaskGroup(of: (YouTubeChannelPlaylistSummary, FetchedYouTubePlaylist)?.self) { group in
            for summary in summaries {
                group.addTask {
                    guard let fetched = try? await YouTubeSyncService.fetchPlaylistVideos(
                        playlistId: summary.id,
                        for: targetChannel,
                        autoCategorize: shouldAutoCategorize,
                        limit: 150
                    ), !fetched.videos.isEmpty else {
                        return nil
                    }
                    return (summary, fetched)
                }
            }
            for await item in group {
                if let item = item {
                    fetchedEntries.append(item)
                }
            }
        }

        guard !fetchedEntries.isEmpty else {
            showToast(
                language == .vi
                    ? "Không tải được video từ các Playlist đã chọn."
                    : "Could not fetch videos from selected playlists.",
                isError: true
            )
            return 0
        }

        guard let freshIdx = channels.firstIndex(where: { $0.id == channelId }) else {
            return 0
        }

        var list = channels[freshIdx].approvedPlaylists ?? []
        var allFetchedVideos: [ManagedVideo] = []

        for (summary, fetched) in fetchedEntries {
            var seenIDs = Set<String>()
            let uniqueVideoIDs = fetched.videos.map { $0.id }.filter { seenIDs.insert($0).inserted }
            let finalTitle = summary.title.isEmpty ? fetched.title : summary.title

            let managed = ManagedPlaylist(
                id: summary.id,
                title: finalTitle,
                urlString: "https://www.youtube.com/playlist?list=\(summary.id)",
                videoIDs: uniqueVideoIDs,
                lastSyncedAt: Date()
            )
            if let existingIdx = list.firstIndex(where: { $0.id == summary.id }) {
                list[existingIdx] = managed
            } else {
                list.insert(managed, at: 0)
            }
            allFetchedVideos.append(contentsOf: fetched.videos)
        }

        channels[freshIdx].approvedPlaylists = list
        channels[freshIdx].restrictToPlaylists = true
        channels[freshIdx].lastSyncedAt = Date()

        _ = mergeVideos(allFetchedVideos, forcePlaylistApproval: true)
        lastGlobalSyncAt = Date()
        sanitizeState()

        rebuildDerivedCache()
        if let playing = activeVideo, playing.channelId == targetChannel.id {
            let stillAllowed = cachedApprovedVideosById[playing.id] != nil
            if !stillAllowed { stopActivePlayback() }
        }

        saveToDisk()
        let addedCount = fetchedEntries.count
        let visibleTotal = visibleVideoCount(for: channels[freshIdx])
        showToast(
            language == .vi
                ? "Đã thêm \(addedCount) Playlist (\(visibleTotal) video) — \(targetChannel.name) chỉ xem video trong Playlist."
                : "Added \(addedCount) playlist(s) (\(visibleTotal) videos) to \(targetChannel.name).",
            isError: false
        )
        return addedCount
    }

    /// Applies a full check/uncheck selection from the In-Channel Playlist Browser in one atomic update.
    @discardableResult
    func applyPlaylistSelection(
        addSummaries: [YouTubeChannelPlaylistSummary],
        removeIDs: Set<String>,
        for channelId: String
    ) async -> Bool {
        guard channels.contains(where: { $0.id == channelId }) else { return false }

        if let selPl = selectedPlaylistId, removeIDs.contains(selPl) { selectedPlaylistId = nil }
        // 1. Remove any unchecked playlists first
        if !removeIDs.isEmpty, let idx = channels.firstIndex(where: { $0.id == channelId }) {
            var current = channels[idx].approvedPlaylists ?? []
            current.removeAll { removeIDs.contains($0.id) }
            channels[idx].approvedPlaylists = current.isEmpty ? nil : current
            for vIdx in videos.indices where videos[vIdx].channelId == channelId {
                if let pid = videos[vIdx].playlistId, removeIDs.contains(pid) {
                    videos[vIdx].playlistId = nil
                }
            }
            if current.isEmpty && addSummaries.isEmpty {
                channels[idx].restrictToPlaylists = false
                channels[idx].moderationMode = .modeAAuto
            }
        }

        // 2. Fetch & add newly checked playlists
        if !addSummaries.isEmpty {
            let added = await addMultiplePlaylists(addSummaries, to: channelId)
            return added > 0 || !removeIDs.isEmpty
        }

        // 3. Only removals occurred
        if let idx = channels.firstIndex(where: { $0.id == channelId }) {
            let ch = channels[idx]
            rebuildDerivedCache()
            if let playing = activeVideo, playing.channelId == ch.id {
                let stillAllowed = cachedApprovedVideosById[playing.id] != nil
                if !stillAllowed { stopActivePlayback() }
            }
            saveToDisk()
            if ch.playlists.isEmpty {
                syncSingleChannel(ch)
                showToast(
                    language == .vi
                        ? "Đã cập nhật — \(ch.name) hiển thị tất cả video."
                        : "Updated — \(ch.name) now shows all videos.",
                    isError: false
                )
            } else {
                showToast(
                    language == .vi
                        ? "Đã lưu thay đổi Playlist cho \(ch.name)."
                        : "Saved playlist changes for \(ch.name).",
                    isError: false
                )
            }
        }
        return true
    }

    func removePlaylist(_ playlistId: String, from channel: ManagedChannel) {
        guard let idx = channels.firstIndex(where: { $0.id == channel.id }) else { return }
        var list = channels[idx].approvedPlaylists ?? []
        list.removeAll { $0.id == playlistId }
        channels[idx].approvedPlaylists = list.isEmpty ? nil : list

        if selectedPlaylistId == playlistId { selectedPlaylistId = nil }
        // Clear playlistId tag on videos belonging to removed playlist
        for vIdx in videos.indices where videos[vIdx].channelId == channel.id && videos[vIdx].playlistId == playlistId {
            videos[vIdx].playlistId = nil
        }

        if list.isEmpty {
            channels[idx].restrictToPlaylists = false
            channels[idx].moderationMode = .modeAAuto
        }

        rebuildDerivedCache()
        if let playing = activeVideo, playing.channelId == channel.id {
            let stillAllowed = cachedApprovedVideosById[playing.id] != nil
            if !stillAllowed { stopActivePlayback() }
        }

        saveToDisk()
        if list.isEmpty {
            syncSingleChannel(channels[idx])
            showToast(
                language == .vi
                    ? "Đã gỡ Playlist — \(channel.name) quay về hiển thị tất cả video."
                    : "Playlist removed — \(channel.name) now shows all videos.",
                isError: false
            )
        } else {
            showToast(language == .vi ? "Đã gỡ Playlist khỏi \(channel.name)." : "Removed playlist from \(channel.name).", isError: false)
        }
    }

    func syncSingleChannel(_ channel: ManagedChannel) {
        guard channel.isRestrictedToPlaylists || channel.moderationMode != .modeCManual else {
            showToast(language == .vi ? "\(channel.name) đang ở chế độ Thủ công." : "\(channel.name) is in Manual mode.", isError: false)
            return
        }
        beginSyncOp()
        Task { [weak self] in
            guard let self = self else { return }
            defer { self.endSyncOp() }

            // If channel is restricted to playlist(s), sync all attached playlists
            if channel.isRestrictedToPlaylists {
                var updatedPlaylists = channel.playlists
                var addedTotal = 0
                for pIdx in updatedPlaylists.indices {
                    let pl = updatedPlaylists[pIdx]
                    if let fetched = try? await YouTubeSyncService.fetchPlaylistVideos(
                        playlistId: pl.id,
                        for: channel,
                        autoCategorize: autoCategorizeEnabled,
                        limit: 150
                    ) {
                        updatedPlaylists[pIdx].videoIDs = fetched.videos.map { $0.id }
                        if updatedPlaylists[pIdx].title.isEmpty {
                            updatedPlaylists[pIdx].title = fetched.title
                        }
                        updatedPlaylists[pIdx].lastSyncedAt = Date()
                        addedTotal += mergeVideos(fetched.videos, forcePlaylistApproval: true)
                    }
                }
                if let idx = channels.firstIndex(where: { $0.id == channel.id }) {
                    channels[idx].approvedPlaylists = updatedPlaylists
                    channels[idx].lastSyncedAt = Date()
                }
                lastGlobalSyncAt = Date()
                saveToDisk()
                showToast(
                    language == .vi
                        ? "Đã cập nhật Playlist của \(channel.name) (\(addedTotal) video mới)."
                        : "Updated \(channel.name) playlists (\(addedTotal) new).",
                    isError: false
                )
                return
            }

            let defaultVidStatus: VideoApprovalStatus = (channel.moderationMode == .modeAAuto) ? .approved : .pending
            do {
                let fetched = try await YouTubeSyncService.fetchLatestVideos(
                    for: channel,
                    defaultStatus: defaultVidStatus,
                    autoCategorize: autoCategorizeEnabled,
                    limit: 80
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
                            ? "Đã cập nhật \(newlyAdded) video mới từ \(channel.name)."
                            : "Updated \(newlyAdded) new videos from \(channel.name).",
                        isError: false
                    )
                }
            } catch {
                showToast(language == .vi ? "Đã lưu \(channel.name) (chưa tải được video ngay)." : "Saved \(channel.name) (sync pending).", isError: false)
            }
        }
    }

    func syncAllApprovedChannels(silent: Bool = false) {
        Task { [weak self] in
            await self?.syncAllApprovedChannelsAsync(silent: silent, rotateFeedOnManualRefresh: !silent)
        }
    }

    func syncAllApprovedChannelsAsync(silent: Bool = false, rotateFeedOnManualRefresh: Bool = false) async {
        let targets = channels.filter { $0.status == .approved && ($0.isRestrictedToPlaylists || $0.moderationMode != .modeCManual) }
        guard !targets.isEmpty else {
            if rotateFeedOnManualRefresh {
                rotateDiscoveryFeedOrder(pinnedFirstIDs: [])
            }
            return
        }
        if isFullChannelSyncRunning {
            if rotateFeedOnManualRefresh {
                rotateDiscoveryFeedOrder(pinnedFirstIDs: [])
            }
            return
        }

        isFullChannelSyncRunning = true
        beginSyncOp()
        let shouldAutoCategorize = autoCategorizeEnabled
        let existingIDsBeforeSync = Set(videos.map { $0.id })

        defer {
            isFullChannelSyncRunning = false
            endSyncOp()
        }

        var channelResults: [(String, [ManagedVideo], [ManagedPlaylist]?)] = []
        await withTaskGroup(of: (String, [ManagedVideo], [ManagedPlaylist]?)?.self) { group in
            for ch in targets {
                group.addTask {
                    if ch.isRestrictedToPlaylists {
                        var updatedPls = ch.playlists
                        var allFetched: [ManagedVideo] = []
                        for pIdx in updatedPls.indices {
                            let pl = updatedPls[pIdx]
                            if let res = try? await YouTubeSyncService.fetchPlaylistVideos(
                                playlistId: pl.id,
                                for: ch,
                                autoCategorize: shouldAutoCategorize,
                                limit: 150
                            ) {
                                updatedPls[pIdx].videoIDs = res.videos.map { $0.id }
                                updatedPls[pIdx].lastSyncedAt = Date()
                                allFetched.append(contentsOf: res.videos)
                            }
                        }
                        return (ch.id, allFetched, updatedPls)
                    } else {
                        let status: VideoApprovalStatus = (ch.moderationMode == .modeAAuto) ? .approved : .pending
                        guard let list = try? await YouTubeSyncService.fetchLatestVideos(
                            for: ch,
                            defaultStatus: status,
                            autoCategorize: shouldAutoCategorize,
                            limit: 65
                        ) else {
                            return nil
                        }
                        return (ch.id, list, nil)
                    }
                }
            }
            for await tuple in group {
                if let tuple = tuple { channelResults.append(tuple) }
            }
        }

        var addedTotal = 0
        var newlyAddedApprovedIDs: [String] = []
        for (chId, fetched, updatedPlaylists) in channelResults {
            let isPlaylistBatch = updatedPlaylists != nil
            for item in fetched where !existingIDsBeforeSync.contains(item.id) {
                if item.status == .approved || isPlaylistBatch {
                    newlyAddedApprovedIDs.append(item.id)
                }
            }
            addedTotal += mergeVideos(fetched, forcePlaylistApproval: isPlaylistBatch)
            if let idx = channels.firstIndex(where: { $0.id == chId }) {
                if let pls = updatedPlaylists {
                    channels[idx].approvedPlaylists = pls
                }
                channels[idx].lastSyncedAt = Date()
            }
        }
        lastGlobalSyncAt = Date()
        saveToDisk()

        if rotateFeedOnManualRefresh {
            rotateDiscoveryFeedOrder(pinnedFirstIDs: newlyAddedApprovedIDs)
        }

        if !silent || addedTotal > 0 {
            let msg: String
            if addedTotal > 0 {
                msg = language == .vi
                    ? "Đã cập nhật & phân loại \(addedTotal) video mới!"
                    : "Updated & categorized \(addedTotal) new videos!"
            } else if rotateFeedOnManualRefresh {
                msg = language == .vi
                    ? "Đã làm mới danh sách đề xuất video!"
                    : "Video feed refreshed with fresh picks!"
            } else {
                msg = language == .vi
                    ? "Danh sách video đã mới nhất."
                    : "Video feed is up to date."
            }
            showToast(msg, isError: false)
        }
    }

    @discardableResult
    private func mergeVideos(_ incoming: [ManagedVideo], forcePlaylistApproval: Bool = false) -> Int {
        // First ensure existing `videos` has unique IDs
        deduplicateVideosInPlace()

        var existingIndexById: [String: Int] = [:]
        for (idx, vid) in videos.enumerated() {
            existingIndexById[vid.id] = idx
        }

        var brandNew: [ManagedVideo] = []
        var brandNewIndexById: [String: Int] = [:]

        for item in incoming {
            if let existingIdx = existingIndexById[item.id] {
                if !item.durationText.isEmpty && item.durationText != "HD" {
                    videos[existingIdx].durationText = item.durationText
                }
                if item.isShort == false && videos[existingIdx].isShort == true {
                    videos[existingIdx].isShort = false
                } else if item.isShort == true && videos[existingIdx].isShort != true {
                    videos[existingIdx].isShort = true
                }
                if let pid = item.playlistId {
                    videos[existingIdx].playlistId = pid
                    videos[existingIdx].isManualAdded = true
                    if forcePlaylistApproval {
                        videos[existingIdx].channelId = item.channelId
                        videos[existingIdx].channelName = item.channelName
                        videos[existingIdx].status = .approved
                        videos[existingIdx].isShort = false
                    }
                }
            } else if let newIdx = brandNewIndexById[item.id] {
                // Video appeared in multiple playlists of the same batch — merge cleanly instead of duplicating!
                if !item.durationText.isEmpty && item.durationText != "HD" {
                    brandNew[newIdx].durationText = item.durationText
                }
                if let pid = item.playlistId {
                    brandNew[newIdx].playlistId = pid
                    brandNew[newIdx].isManualAdded = true
                    if forcePlaylistApproval {
                        brandNew[newIdx].status = .approved
                        brandNew[newIdx].isShort = false
                    }
                }
            } else {
                brandNewIndexById[item.id] = brandNew.count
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

    private func deduplicateVideosInPlace() {
        var seen = Set<String>()
        if videos.contains(where: { !seen.insert($0.id).inserted }) {
            var unique: [ManagedVideo] = []
            var kept = Set<String>()
            for v in videos where kept.insert(v.id).inserted {
                unique.append(v)
            }
            videos = unique
        }
    }

    /// Self-heals any duplicate IDs in loaded local storage or remote synced payloads so UI / Dictionary lookups can NEVER crash.
    private func sanitizeState() {
        // 1. Deduplicate children
        var seenKids = Set<String>()
        children = children.filter { seenKids.insert($0.id).inserted }

        // 2. Deduplicate channels & their playlists
        var seenCh = Set<String>()
        var cleanChannels: [ManagedChannel] = []
        for var ch in channels where seenCh.insert(ch.id).inserted {
            if let pls = ch.approvedPlaylists {
                var seenPl = Set<String>()
                var cleanPls: [ManagedPlaylist] = []
                for var pl in pls where seenPl.insert(pl.id).inserted {
                    var seenV = Set<String>()
                    pl.videoIDs = pl.videoIDs.filter { seenV.insert($0).inserted }
                    cleanPls.append(pl)
                }
                ch.approvedPlaylists = cleanPls.isEmpty ? nil : cleanPls
            }
            cleanChannels.append(ch)
        }
        channels = cleanChannels

        // 3. Deduplicate videos
        deduplicateVideosInPlace()

        // 4. Deduplicate history keeping most recent entry
        var histById: [String: WatchHistoryEntry] = [:]
        for entry in history {
            if let existing = histById[entry.id] {
                if entry.lastWatchedAt > existing.lastWatchedAt {
                    histById[entry.id] = entry
                }
            } else {
                histById[entry.id] = entry
            }
        }
        history = Array(histById.values.sorted { $0.lastWatchedAt > $1.lastWatchedAt }.prefix(120))

        // 5. Ensure activeChildId points to a valid child
        if !children.contains(where: { $0.id == activeChildId }), let first = children.first {
            activeChildId = first.id
        }
    }

    // MARK: - Quick Family Sync Code (iPhone <-> iPad)

    func importFamilySyncCode(_ code: String) -> Bool {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Check 1-Tap Pairing Invite Code (transfers Family Sync Key + Cloud Config + Snapshot)
        if let invite = familySync.parsePairingInviteCode(cleaned) {
            var newCfg = familySync.config
            newCfg.autoSyncEnabled = true
            newCfg.familySyncKey = invite.familySyncKey
            newCfg.cloudSyncEnabled = invite.cloudSyncEnabled
            newCfg.supabaseURL = invite.supabaseURL
            newCfg.supabaseAnonKey = invite.supabaseAnonKey

            if let snapshot = invite.initialPayload, !snapshot.children.isEmpty {
                isApplyingRemoteSync = true
                applyPayload(snapshot)
                isApplyingRemoteSync = false
                evaluateScreenTimeLock()
                writeLocalOnlyToDisk()
            }

            familySync.updateConfig(newCfg)
            showToast(
                language == .vi
                    ? "Đã ghép nối tự động đồng bộ gia đình (\(invite.familySyncKey))!"
                    : "Paired auto-sync (\(invite.familySyncKey))!",
                isError: false
            )
            return true
        }

        // 2. Fallback: legacy offline base64 backup code
        guard let data = Data(base64Encoded: cleaned),
              let payload = try? JSONDecoder().decode(FamilyBackupPayload.self, from: data),
              !payload.children.isEmpty else {
            showToast(language == .vi ? "Mã đồng bộ không hợp lệ." : "Invalid sync code.", isError: true)
            return false
        }
        applyPayload(payload)
        evaluateScreenTimeLock()
        saveToDisk()
        showToast(language == .vi ? "Đã nhập dữ liệu gia đình thành công!" : "Family data imported!", isError: false)
        return true
    }

    func showToast(_ message: String, isError: Bool) {
        toastDismissTask?.cancel()
        toastMessage = message
        toastIsError = isError
        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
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
        self.frameCharactersEnabled = payload.frameCharactersEnabled ?? true
        self.lastGlobalSyncAt = payload.lastGlobalSyncAt
        let sRev = payload.settingsRevision ?? payload.syncRevision ?? 0
        self.settingsRevision = sRev
        self.settingsUpdatedAt = payload.settingsUpdatedAt ?? payload.lastModifiedAt ?? Date.distantPast
        self.activityRevision = payload.activityRevision ?? 0
        self.activityUpdatedAt = payload.activityUpdatedAt ?? payload.lastModifiedAt ?? Date.distantPast
        self.lastModifiedByDevice = payload.lastModifiedByDevice ?? UIDevice.current.name
        ParentalSecurityVault.importSyncedPINCredentials(
            hashV2: payload.syncedPinHashV2,
            salt: payload.syncedPinSalt
        )
        sanitizeState()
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
            avatarSymbol: "chibi:ProfileChibiBap",
            avatarColorHex: "FF6B35",
            ageBand: "6-8",
            dailyLimitMinutes: 45,
            allowedStartHour: 7,
            allowedEndHour: 21,
            enforceTimeWindow: false,
            isPaused: false,
            watchedSecondsToday: 0,
            watchedDateStamp: KidsTubeStore.todayStamp(),
            lastTimeResetAt: nil,
            favoriteVideoIDs: []
        )
        let boProfile = ChildProfile(
            id: UUID().uuidString,
            nickname: "Bơ",
            avatarSymbol: "chibi:ProfileChibiBo",
            avatarColorHex: "2563EB",
            ageBand: "3-5",
            dailyLimitMinutes: 45,
            allowedStartHour: 7,
            allowedEndHour: 21,
            enforceTimeWindow: false,
            isPaused: false,
            watchedSecondsToday: 0,
            watchedDateStamp: KidsTubeStore.todayStamp(),
            lastTimeResetAt: nil,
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
        self.frameCharactersEnabled = true
        self.lastGlobalSyncAt = nil
        self.settingsRevision = 0
        self.settingsUpdatedAt = Date.distantPast
        self.activityRevision = 0
        self.activityUpdatedAt = Date.distantPast
        self.lastModifiedByDevice = familySync.localDeviceName
        writeLocalOnlyToDisk()
    }

    private func makeBackupPayload(historyLimit: Int? = nil) -> FamilyBackupPayload {
        let histSlice = historyLimit.map { Array(history.prefix($0)) } ?? history
        let pinCreds = ParentalSecurityVault.exportSyncedPINCredentials()
        return FamilyBackupPayload(
            version: 3,
            children: children,
            activeChildId: activeChildId,
            channels: channels,
            videos: videos,
            history: histSlice,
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
            frameCharactersEnabled: frameCharactersEnabled,
            lastGlobalSyncAt: lastGlobalSyncAt,
            syncRevision: settingsRevision,
            settingsRevision: settingsRevision,
            settingsUpdatedAt: settingsUpdatedAt,
            activityRevision: activityRevision,
            activityUpdatedAt: activityUpdatedAt,
            lastModifiedAt: max(settingsUpdatedAt, activityUpdatedAt),
            lastModifiedByDevice: lastModifiedByDevice,
            syncedPinHashV2: pinCreds?.hashV2,
            syncedPinSalt: pinCreds?.salt
        )
    }

    /// Call for Parent Settings, Channels, Video Approvals, Profiles, Themes, Shorts, or PIN changes.
    func saveToDisk() {
        if !isApplyingRemoteSync {
            settingsRevision += 1
            settingsUpdatedAt = Date()
            lastModifiedByDevice = familySync.localDeviceName
            familySync.notifyLocalChange(isSettingsChange: true)
        }
        writeLocalOnlyToDisk()
    }

    /// Call for Kid Activity (watch ticks, history, favorites, child switch) — never overwrites Parent Settings!
    func saveActivityToDisk() {
        if !isApplyingRemoteSync {
            activityRevision += 1
            activityUpdatedAt = Date()
            familySync.notifyLocalChange(isSettingsChange: false)
        }
        writeLocalOnlyToDisk()
    }

    private func writeLocalOnlyToDisk() {
        rebuildDerivedCache()
        pendingSaveTask?.cancel()
        let snapshot = makeBackupPayload()
        let url = storeFileURL
        pendingSaveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 550_000_000)
            guard !Task.isCancelled else { return }
            self?.writePayloadInBackground(snapshot, to: url)
        }
    }

    func flushSaveNow() {
        flushPendingHistoryWatchSeconds()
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
