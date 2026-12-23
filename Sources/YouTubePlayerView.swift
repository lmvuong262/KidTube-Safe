import SwiftUI
import UIKit
import WebKit
import AVFoundation

// MARK: - Weak Script Message Proxy (Prevents WKUserContentController Strong Retain Cycle)

private final class WeakScriptMessageProxy: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

// MARK: - Auto-Sizing Container UIView (Zero-Reload Reparenting, Smooth Rotation & Mini-Player Resize)

private final class PlayerViewportContainerView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        for sub in subviews {
            if sub.frame != bounds {
                sub.frame = bounds
            }
        }
    }
}

// MARK: - Isolated High-Frequency Timeline State (Prevents 500ms Full-Overlay SwiftUI Redraws!)

@MainActor
final class PlayerTimelineState: ObservableObject {
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
}

// MARK: - Video Quality & Caption Preferences Models

enum VideoQualityOption: String, CaseIterable, Identifiable, Equatable {
    case auto = "default"
    case hd1080 = "hd1080"
    case hd720 = "hd720"
    case large480 = "large"
    case medium360 = "medium"
    case small240 = "small"

    var id: String { rawValue }

    var shortBadge: String {
        switch self {
        case .auto: return "Auto"
        case .hd1080: return "1080p"
        case .hd720: return "720p"
        case .large480: return "480p"
        case .medium360: return "360p"
        case .small240: return "240p"
        }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .auto: return lang == .vi ? "Tự động (Khuyên dùng)" : "Auto (Recommended)"
        case .hd1080: return "1080p Full HD"
        case .hd720: return "720p HD"
        case .large480: return lang == .vi ? "480p Tiêu chuẩn" : "480p Standard"
        case .medium360: return lang == .vi ? "360p Tiết kiệm" : "360p Data Saver"
        case .small240: return lang == .vi ? "240p Mạng yếu" : "240p Low Bandwidth"
        }
    }

    static func fromYouTubeCode(_ raw: String) -> VideoQualityOption? {
        switch raw.lowercased() {
        case "highres", "hd2160", "hd1440", "hd1080": return .hd1080
        case "hd720": return .hd720
        case "large": return .large480
        case "medium": return .medium360
        case "small", "tiny": return .small240
        case "default", "auto": return .auto
        default: return nil
        }
    }
}

struct CaptionTrackOption: Identifiable, Equatable {
    let languageCode: String
    let displayName: String
    var id: String { languageCode }
}

enum CaptionSizeOption: Int, CaseIterable, Identifiable, Equatable {
    case small = -1
    case medium = 0
    case large = 1

    var id: Int { rawValue }

    /// Real CSS font-size (px) — avoids transform:scale overflow clipping!
    var cssFontPx: Int {
        switch self {
        case .small: return 12
        case .medium: return 15
        case .large: return 19
        }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .small: return lang == .vi ? "Nhỏ" : "Small"
        case .medium: return lang == .vi ? "Vừa" : "Medium"
        case .large: return lang == .vi ? "Lớn" : "Large"
        }
    }
}

enum CaptionStyleOption: String, CaseIterable, Identifiable, Equatable {
    case translucent
    case solidDark
    case outlineOnly

    var id: String { rawValue }

    var cssBackground: String {
        switch self {
        case .translucent: return "rgba(0, 0, 0, 0.70)"
        case .solidDark: return "rgba(0, 0, 0, 0.94)"
        case .outlineOnly: return "transparent"
        }
    }

    var cssTextShadow: String {
        switch self {
        case .translucent: return "0 1px 3px rgba(0, 0, 0, 0.92)"
        case .solidDark: return "none"
        case .outlineOnly: return "0 0 4px #000, 1px 1px 2px #000, -1px -1px 2px #000, 1px -1px 2px #000, -1px 1px 2px #000"
        }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .translucent: return lang == .vi ? "Nền mờ" : "Soft Box"
        case .solidDark: return lang == .vi ? "Nền đậm" : "Solid Dark"
        case .outlineOnly: return lang == .vi ? "Chỉ viền chữ" : "Outline"
        }
    }
}

enum CaptionPositionOption: String, CaseIterable, Identifiable, Equatable {
    case bottom
    case raised

    var id: String { rawValue }

    var cssBottom: String {
        switch self {
        case .bottom: return "5%"
        case .raised: return "15%"
        }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .bottom: return lang == .vi ? "Dưới cùng" : "Bottom"
        case .raised: return lang == .vi ? "Nâng cao" : "Raised"
        }
    }
}

enum PlaybackSpeedOption: Double, CaseIterable, Identifiable, Equatable {
    case slow = 0.75
    case normal = 1.0
    case fast = 1.25
    case faster = 1.5

    var id: Double { rawValue }

    var label: String {
        switch self {
        case .slow: return "0.75x"
        case .normal: return "1x"
        case .fast: return "1.25x"
        case .faster: return "1.5x"
        }
    }
}

private enum PlayerSettingsTab: String, CaseIterable, Identifiable {
    case quality
    case captions
    var id: String { rawValue }
}

// MARK: - Persistent Pre-Warmed Clean YouTube Engine (Zero Logo, Zero "More Videos", Instant 60fps Playback)

@MainActor
final class PersistentYouTubePlayerEngine: NSObject, ObservableObject {
    static let shared = PersistentYouTubePlayerEngine()

    private static let handlerName = "bapBoPlayer"
    private static let containerHost = "www.youtube-nocookie.com"
    private static let containerURL = URL(string: "https://www.youtube-nocookie.com")

    /// Observed ONLY by the compact scrubber bar so 500ms ticks NEVER re-render the video player or related list!
    let timeline = PlayerTimelineState()

    @Published var isPlaying: Bool = false
    @Published var isBuffering: Bool = false
    @Published var isStartingPlayback: Bool = false
    @Published var isMuted: Bool = false
    @Published var captionsEnabled: Bool = UserDefaults.standard.bool(forKey: "bapbotv_captions_enabled")
    @Published var selectedQuality: VideoQualityOption = VideoQualityOption(rawValue: UserDefaults.standard.string(forKey: "bapbotv_preferred_quality") ?? "default") ?? .auto
    @Published var activePlaybackQuality: VideoQualityOption = .auto
    @Published var availableQualities: [VideoQualityOption] = []
    @Published var availableCaptionTracks: [CaptionTrackOption] = []
    @Published var activeCaptionLanguage: String = UserDefaults.standard.string(forKey: "bapbotv_caption_lang") ?? ""
    @Published var captionSize: CaptionSizeOption = CaptionSizeOption(rawValue: UserDefaults.standard.integer(forKey: "bapbotv_caption_size")) ?? .medium
    @Published var captionStyle: CaptionStyleOption = CaptionStyleOption(rawValue: UserDefaults.standard.string(forKey: "bapbotv_caption_style") ?? "translucent") ?? .translucent
    @Published var captionPosition: CaptionPositionOption = CaptionPositionOption(rawValue: UserDefaults.standard.string(forKey: "bapbotv_caption_pos") ?? "bottom") ?? .bottom
    @Published var playbackSpeed: PlaybackSpeedOption = PlaybackSpeedOption(rawValue: UserDefaults.standard.double(forKey: "bapbotv_playback_speed")) ?? .normal
    @Published var isLoadingCaptionTracks: Bool = false
    @Published var playbackError: Bool = false

    private var webView: WKWebView?
    private weak var warmupHost: UIView?
    private weak var activeViewport: UIView?

    private var isEngineBooted: Bool = false
    private var isPlayerReady: Bool = false
    private var currentVideoID: String = ""
    private var activePlaySeq: Int = 0
    private var didFallbackBootForCurrentSeq: Bool = false
    private var warmedSeedVideoID: String = ""
    private var pendingPlayRequest: (videoId: String, startSeconds: Int)? = nil
    private var isPlaybackActive: Bool = false
    private var lastSavedProgressSecond: Int = -10
    private var loadingSafetyTask: Task<Void, Never>? = nil
    private var bufferingRevealTask: Task<Void, Never>? = nil
    private var captionFetchTask: Task<Void, Never>? = nil
    private var lastAdvancedTime: Double = -1
    private var ignoreTicksUntil: TimeInterval = 0

    var onSaveProgress: ((_ videoId: String, _ seconds: Int) -> Void)?
    var onVideoEnded: ((_ videoId: String) -> Void)?

    private var notificationTokens: [NSObjectProtocol] = []

    private override init() {
        super.init()
        let nc = NotificationCenter.default
        // Route all system & audio notifications strictly onto MainActor (AVAudioSession posts on background threads!)
        notificationTokens.append(
            nc.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleMemoryWarning()
                }
            }
        )
        notificationTokens.append(
            nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                let typeRaw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                let optsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
                Task { @MainActor [weak self] in
                    self?.handleAudioInterruption(typeRaw: typeRaw, optionsRaw: optsRaw)
                }
            }
        )
        notificationTokens.append(
            nc.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
                let reasonRaw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                Task { @MainActor [weak self] in
                    self?.handleAudioRouteChange(reasonRaw: reasonRaw)
                }
            }
        )
    }

    deinit {
        let nc = NotificationCenter.default
        for token in notificationTokens {
            nc.removeObserver(token)
        }
        loadingSafetyTask?.cancel()
        bufferingRevealTask?.cancel()
        captionFetchTask?.cancel()
    }

    // MARK: - Pre-Warming & Lifecycle

    func attachWarmupAnchor(_ container: UIView, seedVideoId: String?) {
        warmupHost = container
        if activeViewport == nil {
            ensureWebViewAttached(to: container)
        }
        if !isEngineBooted, let seed = seedVideoId, YouTubeValidator.isValidVideoID(seed) {
            bootEngine(videoId: seed, startSeconds: 0, autoplay: false)
        }
    }

    func warmUpIfNeeded(seedVideoId: String?) {
        guard !isEngineBooted,
              let seed = seedVideoId,
              YouTubeValidator.isValidVideoID(seed) else { return }
        if let host = warmupHost, activeViewport == nil {
            ensureWebViewAttached(to: host)
        }
        bootEngine(videoId: seed, startSeconds: 0, autoplay: false)
    }

    func attachViewport(_ container: UIView) {
        // Fast no-op when already attached to this exact container (prevents redundant layout/JS thrashing!)
        if activeViewport === container, let wv = webView, wv.superview === container {
            return
        }
        activeViewport = container
        ensureWebViewAttached(to: container)
    }

    func detachViewportIfCurrent(_ container: UIView) {
        guard activeViewport === container else { return }
        activeViewport = nil
        stopAndPark()
    }

    func play(videoId: String, startSeconds: Int) {
        guard YouTubeValidator.isValidVideoID(videoId) else { return }
        let safeStart = max(0, startSeconds)
        // Guard against rapid duplicate taps while the exact same video is already booting cleanly
        if isPlaybackActive && isStartingPlayback && currentVideoID == videoId && !playbackError && Int(timeline.currentTime) == safeStart {
            if let vp = activeViewport, let wv = webView, wv.superview !== vp {
                ensureWebViewAttached(to: vp)
            }
            return
        }

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)

        isPlaybackActive = true
        playbackError = false
        bufferingRevealTask?.cancel()
        isPlaying = false
        isBuffering = false
        isStartingPlayback = true
        isMuted = false
        timeline.currentTime = Double(safeStart)
        timeline.duration = 0
        lastAdvancedTime = -1
        ignoreTicksUntil = 0
        availableQualities = []
        availableCaptionTracks = []
        lastSavedProgressSecond = -10

        // Increment sequence BEFORE scheduling safety timer so expectedSeq matches activePlaySeq!
        activePlaySeq += 1
        didFallbackBootForCurrentSeq = false
        let reqSeq = activePlaySeq
        scheduleLoadingSafetyDismiss()
        fetchCaptionTracksFromYouTube(for: videoId)

        let wv = ensureWebView()
        if let vp = activeViewport, wv.superview !== vp {
            ensureWebViewAttached(to: vp)
        }

        // Fast-path 1: Tapping the exact pre-warmed seed video at t=0 starts instantaneously
        let matchesWarmedSeed = (!warmedSeedVideoID.isEmpty && videoId == warmedSeedVideoID && currentVideoID == videoId && safeStart == 0)
        if matchesWarmedSeed && isPlayerReady {
            warmedSeedVideoID = ""
            pendingPlayRequest = nil
            let js = "if (typeof window.bapBoStartCued === 'function') { window.bapBoStartCued('\(videoId)', \(reqSeq)); true; } else { false; }"
            wv.evaluateJavaScript(js) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self = self, self.activePlaySeq == reqSeq else { return }
                    let ok = (result as? Bool) == true && error == nil
                    if !ok {
                        self.bootEngine(videoId: videoId, startSeconds: safeStart, autoplay: true)
                    }
                }
            }
        } else if matchesWarmedSeed && isEngineBooted {
            pendingPlayRequest = (videoId, safeStart)
            wv.evaluateJavaScript("if (typeof window.bapBoKickAutoplay === 'function') { window.bapBoKickAutoplay('\(videoId)', \(reqSeq)); }", completionHandler: nil)
        } else if isPlayerReady {
            // Fast-path 2: Warm In-Iframe Switch (reuses loaded YT base.js in RAM -> ~0.5-0.9s switch, with strict Target-ID lock & 1.4s clean-iframe auto-fallback!)
            pendingPlayRequest = nil
            warmedSeedVideoID = ""
            currentVideoID = videoId
            let ccFlag = captionsEnabled ? 1 : 0
            let js = "if (typeof window.bapBoSwitchVideo === 'function') { window.bapBoSwitchVideo('\(videoId)', \(safeStart), \(reqSeq), \(ccFlag)); true; } else { false; }"
            wv.evaluateJavaScript(js) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self = self, self.activePlaySeq == reqSeq else { return }
                    let ok = (result as? Bool) == true && error == nil
                    if !ok {
                        self.bootEngine(videoId: videoId, startSeconds: safeStart, autoplay: true)
                    }
                }
            }
        } else if isEngineBooted {
            // Fast-path 3: Persistent Shell + Direct Clean Iframe Swap
            pendingPlayRequest = nil
            warmedSeedVideoID = ""
            isPlayerReady = false
            currentVideoID = videoId
            let ccFlag = captionsEnabled ? 1 : 0
            let js = "if (typeof window.bapBoMountIframe === 'function') { window.bapBoMountIframe('\(videoId)', \(safeStart), \(reqSeq), \(ccFlag)); true; } else { false; }"
            wv.evaluateJavaScript(js) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self = self, self.activePlaySeq == reqSeq else { return }
                    let ok = (result as? Bool) == true && error == nil
                    if !ok {
                        self.bootEngine(videoId: videoId, startSeconds: safeStart, autoplay: true)
                    }
                }
            }
        } else {
            // Cold first boot: load outer shell + clean iframe
            pendingPlayRequest = nil
            bootEngine(videoId: videoId, startSeconds: safeStart, autoplay: true)
        }
    }

    func ensurePlaying(videoId: String, startSeconds: Int) {
        if isPlaybackActive && currentVideoID == videoId {
            if let vp = activeViewport, let wv = webView, wv.superview !== vp {
                ensureWebViewAttached(to: vp)
            }
            return
        }
        play(videoId: videoId, startSeconds: startSeconds)
    }

    func stopAndPark() {
        loadingSafetyTask?.cancel()
        bufferingRevealTask?.cancel()
        captionFetchTask?.cancel()
        isPlaybackActive = false
        pendingPlayRequest = nil
        isPlaying = false
        isBuffering = false
        isStartingPlayback = false
        isLoadingCaptionTracks = false
        playbackError = false

        currentVideoID = ""
        warmedSeedVideoID = ""

        if let wv = webView {
            if isPlayerReady && isEngineBooted {
                // Warm Park: stop & mute <video> immediately (zero audio bleed!) while keeping YT iframe warm for 0.5s next-video startup!
                wv.evaluateJavaScript(
                    "if (typeof window.bapBoParkWarm === 'function') { window.bapBoParkWarm(); } else if (typeof window.bapBoStop === 'function') { window.bapBoStop(); }",
                    completionHandler: nil
                )
            } else if isEngineBooted {
                isPlayerReady = false
                wv.evaluateJavaScript(
                    "if (typeof window.bapBoClearIframe === 'function') { window.bapBoClearIframe(); } else if (typeof window.bapBoStop === 'function') { window.bapBoStop(); }",
                    completionHandler: nil
                )
            } else {
                isPlayerReady = false
                wv.stopLoading()
                wv.loadHTMLString("<!DOCTYPE html><html><body style='margin:0;background:#000'></body></html>", baseURL: Self.containerURL)
            }
            if let host = warmupHost, activeViewport == nil {
                ensureWebViewAttached(to: host)
            }
        } else {
            isPlayerReady = false
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func pauseForBackground() {
        guard isPlaybackActive else { return }
        loadingSafetyTask?.cancel()
        clearBufferingImmediately()
        if isStartingPlayback {
            isStartingPlayback = false
        }
        pause()
    }

    // MARK: - Native Control Commands

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            resumePlay()
        }
    }

    func resumePlay() {
        playbackError = false
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        isPlaying = true
        webView?.evaluateJavaScript(
            "if (typeof window.bapBoForcePlay === 'function') { window.bapBoForcePlay(); }",
            completionHandler: nil
        )
    }

    func pause() {
        isPlaying = false
        webView?.evaluateJavaScript(
            "if (typeof window.bapBoPause === 'function') { window.bapBoPause(); }",
            completionHandler: nil
        )
    }

    func seek(to seconds: Double) {
        let dur = timeline.duration
        let clamped = max(0, dur > 0 ? min(seconds, dur) : seconds)
        timeline.currentTime = clamped
        lastAdvancedTime = clamped
        ignoreTicksUntil = Date().timeIntervalSinceReferenceDate + 0.55
        webView?.evaluateJavaScript(
            "if (typeof window.bapBoSeekTo === 'function') { window.bapBoSeekTo(\(clamped)); }",
            completionHandler: nil
        )
    }

    func skip(by delta: Double) {
        seek(to: timeline.currentTime + delta)
    }

    func restartVideo() {
        seek(to: 0)
        if !isPlaying {
            resumePlay()
        }
    }

    func toggleMute() {
        if isMuted {
            unmute()
        } else {
            isMuted = true
            webView?.evaluateJavaScript(
                "if (typeof window.bapBoMute === 'function') { window.bapBoMute(); }",
                completionHandler: nil
            )
        }
    }

    func unmute() {
        isMuted = false
        webView?.evaluateJavaScript(
            "if (typeof window.bapBoUnmute === 'function') { window.bapBoUnmute(); }",
            completionHandler: nil
        )
    }

    func toggleCaptions() {
        setCaptionsEnabled(!captionsEnabled)
    }

    private static func sanitizeLangCode(_ raw: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-")
        let filtered = String(raw.unicodeScalars.filter { allowed.contains($0) })
        return String(filtered.prefix(12))
    }

    private func pushCaptionPreferencesToJS() {
        let flag = captionsEnabled ? "true" : "false"
        let safeLang = Self.sanitizeLangCode(activeCaptionLanguage)
        let sizeCode = captionSize.rawValue
        let fontPx = captionSize.cssFontPx
        let bg = captionStyle.cssBackground.replacingOccurrences(of: "'", with: "")
        let shadow = captionStyle.cssTextShadow.replacingOccurrences(of: "'", with: "")
        let bottom = captionPosition.cssBottom.replacingOccurrences(of: "'", with: "")
        let js = "if (typeof window.bapBoSetCaptions === 'function') { window.bapBoSetCaptions(\(flag), '\(safeLang)', \(sizeCode), \(fontPx), '\(bg)', '\(shadow)', '\(bottom)'); }"
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }

    func setCaptionsEnabled(_ enabled: Bool) {
        captionsEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "bapbotv_captions_enabled")
        pushCaptionPreferencesToJS()
    }

    func selectCaptionTrack(_ languageCode: String) {
        let safeCode = Self.sanitizeLangCode(languageCode)
        activeCaptionLanguage = safeCode
        UserDefaults.standard.set(safeCode, forKey: "bapbotv_caption_lang")
        setCaptionsEnabled(true)
    }

    func setCaptionSize(_ size: CaptionSizeOption) {
        captionSize = size
        UserDefaults.standard.set(size.rawValue, forKey: "bapbotv_caption_size")
        pushCaptionPreferencesToJS()
    }

    func setCaptionStyle(_ style: CaptionStyleOption) {
        captionStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: "bapbotv_caption_style")
        pushCaptionPreferencesToJS()
    }

    func setCaptionPosition(_ position: CaptionPositionOption) {
        captionPosition = position
        UserDefaults.standard.set(position.rawValue, forKey: "bapbotv_caption_pos")
        pushCaptionPreferencesToJS()
    }

    func setPlaybackSpeed(_ speed: PlaybackSpeedOption) {
        playbackSpeed = speed
        UserDefaults.standard.set(speed.rawValue, forKey: "bapbotv_playback_speed")
        webView?.evaluateJavaScript(
            "if (typeof window.bapBoSetSpeed === 'function') { window.bapBoSetSpeed(\(speed.rawValue)); }",
            completionHandler: nil
        )
    }

    func setQuality(_ option: VideoQualityOption) {
        selectedQuality = option
        UserDefaults.standard.set(option.rawValue, forKey: "bapbotv_preferred_quality")
        activePlaybackQuality = option
        webView?.evaluateJavaScript(
            "if (typeof window.bapBoSetQuality === 'function') { window.bapBoSetQuality('\(option.rawValue)'); }",
            completionHandler: nil
        )
    }

    func refreshPlayerMetadata() {
        webView?.evaluateJavaScript(
            "if (typeof window.bapBoQueryMeta === 'function') { window.bapBoQueryMeta(); }",
            completionHandler: nil
        )
        if availableCaptionTracks.isEmpty && !currentVideoID.isEmpty {
            fetchCaptionTracksFromYouTube(for: currentVideoID)
        }
    }

    private func fetchCaptionTracksFromYouTube(for videoId: String) {
        captionFetchTask?.cancel()
        isLoadingCaptionTracks = true
        captionFetchTask = Task { [weak self] in
            let fetched = await YouTubeSyncService.fetchCaptionTracks(for: videoId)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self = self, self.currentVideoID == videoId else { return }
                self.isLoadingCaptionTracks = false
                if !fetched.isEmpty {
                    var seen = Set<String>()
                    var merged: [CaptionTrackOption] = []
                    for tr in fetched where seen.insert(tr.languageCode).inserted {
                        merged.append(CaptionTrackOption(languageCode: tr.languageCode, displayName: tr.displayName))
                    }
                    // Merge any tracks already reported by IFrame API
                    for existing in self.availableCaptionTracks where seen.insert(existing.languageCode).inserted {
                        merged.append(existing)
                    }
                    self.availableCaptionTracks = merged
                }
            }
        }
    }

    private func scheduleDebouncedBufferingReveal() {
        guard isPlaybackActive, !isStartingPlayback, !isBuffering else { return }
        bufferingRevealTask?.cancel()
        bufferingRevealTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled, let self = self else { return }
            if self.isPlaybackActive && !self.isStartingPlayback && !self.isPlaying {
                self.isBuffering = true
            }
        }
    }

    private func clearBufferingImmediately() {
        bufferingRevealTask?.cancel()
        if isBuffering { isBuffering = false }
    }

    func retryCurrentVideo() {
        guard !currentVideoID.isEmpty else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        activePlaySeq += 1
        didFallbackBootForCurrentSeq = false
        bufferingRevealTask?.cancel()
        isBuffering = false
        lastAdvancedTime = -1
        ignoreTicksUntil = 0
        playbackError = false
        isStartingPlayback = true
        scheduleLoadingSafetyDismiss()
        let resumeAt = Int(timeline.currentTime)
        bootEngine(videoId: currentVideoID, startSeconds: resumeAt, autoplay: true)
    }

    // MARK: - Internal WKWebView Creation & 5-Layer Clean Embed Injection

    private func ensureWebView() -> WKWebView {
        if let existing = webView { return existing }

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        prefs.preferredContentMode = .mobile
        config.defaultWebpagePreferences = prefs

        let controller = WKUserContentController()
        controller.add(WeakScriptMessageProxy(target: self), name: Self.handlerName)

        let earlyStripScript = WKUserScript(
            source: Self.iframeCleanOverlayScript,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false,
            in: .defaultClient
        )
        let readyStripScript = WKUserScript(
            source: Self.iframeCleanOverlayScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: false,
            in: .defaultClient
        )
        controller.addUserScript(earlyStripScript)
        controller.addUserScript(readyStripScript)
        config.userContentController = controller

        let wv = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 180), configuration: config)
        wv.backgroundColor = .black
        wv.isOpaque = true
        wv.isUserInteractionEnabled = false
        wv.allowsBackForwardNavigationGestures = false
        wv.scrollView.isScrollEnabled = false
        wv.scrollView.bounces = false
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        wv.navigationDelegate = self
        wv.uiDelegate = self
        self.webView = wv
        return wv
    }

    private func ensureWebViewAttached(to container: UIView) {
        let wv = ensureWebView()
        if wv.superview !== container {
            container.addSubview(wv)
        }
        let targetFrame = container.bounds.isEmpty ? CGRect(x: 0, y: 0, width: 320, height: 180) : container.bounds
        if wv.frame != targetFrame {
            wv.frame = targetFrame
        }
    }

    private func bootEngine(videoId: String, startSeconds: Int, autoplay: Bool) {
        let wv = ensureWebView()
        wv.stopLoading()
        isEngineBooted = true
        isPlayerReady = false
        pendingPlayRequest = nil
        currentVideoID = videoId
        warmedSeedVideoID = autoplay ? "" : videoId

        let safeStart = max(0, startSeconds)
        let autoplayFlag = autoplay ? 1 : 0
        let ccFlag = captionsEnabled ? 1 : 0
        let initialQualityCode = selectedQuality.rawValue
        let initialCaptionLang = Self.sanitizeLangCode(activeCaptionLanguage)
        let initialCaptionSize = captionSize.rawValue
        let initialCaptionFontPx = captionSize.cssFontPx
        let initialCaptionBg = captionStyle.cssBackground.replacingOccurrences(of: "'", with: "")
        let initialCaptionShadow = captionStyle.cssTextShadow.replacingOccurrences(of: "'", with: "")
        let initialCaptionBottom = captionPosition.cssBottom.replacingOccurrences(of: "'", with: "")
        let initialSpeed = playbackSpeed.rawValue
        let encodedOrigin = "https%3A%2F%2Fwww.youtube-nocookie.com"

        let html = """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">
        <link rel="preconnect" href="https://www.youtube-nocookie.com">
        <link rel="preconnect" href="https://www.youtube.com">
        <link rel="preconnect" href="https://i.ytimg.com">
        <link rel="preconnect" href="https://googlevideo.com">
        <style>
          * { box-sizing: border-box; margin: 0; padding: 0; }
          html, body {
            position: fixed;
            inset: 0;
            width: 100%;
            height: 100%;
            background: #000;
            overflow: hidden;
          }
          #player {
            position: fixed;
            inset: 0;
            top: 0;
            left: 0;
            width: 100% !important;
            height: 100% !important;
            border: 0;
            pointer-events: none !important;
          }
        </style>
        </head>
        <body>
          <div id="player-host" style="position:fixed;inset:0;width:100%;height:100%;background:#000;overflow:hidden;">
            <iframe
              id="player"
              src="https://www.youtube-nocookie.com/embed/\(videoId)?autoplay=\(autoplayFlag)&controls=0&disablekb=1&fs=0&playsinline=1&enablejsapi=1&rel=0&modestbranding=1&iv_load_policy=3&cc_load_policy=\(ccFlag)&start=\(safeStart)&origin=\(encodedOrigin)&widget_referrer=\(encodedOrigin)"
              allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
              referrerpolicy="strict-origin-when-cross-origin">
            </iframe>
          </div>
          <script src="https://www.youtube.com/iframe_api"></script>
          <script>
            var player = null;
            var progressTimer = null;
            var retryTimers = [];
            var autoplayWatchdogTimer = null;
            var autoplayStartedAtMs = 0;
            var hasStartedPlaying = false;
            var usedMutedFallback = false;
            var userInitiatedPause = false;
            var shouldAutoplayOnReady = \(autoplay ? "true" : "false");
            var targetVideoId = '\(videoId)';
            var pendingStartSeconds = \(safeStart);
            var playRequestSeq = \(activePlaySeq);
            var switchGuardUntil = 0;
            var switchStartedAtMs = 0;
            var isWarmSwitchPending = false;
            var warmSwitchFallbackUsed = false;
            var lastSwitchCcFlag = \(ccFlag);
            var switchAttempts = 0;
            var appliedPrefsVideoId = '';
            var lastReportedSec = -1;
            var lastReportedState = -99;
            var bufferingStreak = 0;
            var lastTickTimeVal = -1;
            var stallRecoveryUsed = false;
            var ytApiReady = false;
            var encodedOrigin = '\(encodedOrigin)';

            function postMsg(obj) {
              try {
                if (obj && typeof obj === 'object') {
                  obj.seq = playRequestSeq;
                }
                window.webkit.messageHandlers.bapBoPlayer.postMessage(obj);
              } catch (e) {}
            }

            function sendDirectVideoCmd(cmd, value) {
              try {
                var f = document.getElementById('player');
                if (f && f.contentWindow) {
                  f.contentWindow.postMessage(JSON.stringify({
                    __bapBoDirectCmd: cmd,
                    value: value
                  }), '*');
                }
              } catch (e) {}
            }

            function kickIframeVideoElement() {
              sendDirectVideoCmd('play', null);
              try {
                var f = document.getElementById('player');
                if (f && f.contentWindow) {
                  f.contentWindow.postMessage(JSON.stringify({ __bapBoKickVideo: true }), '*');
                }
              } catch (e) {}
            }

            function clearRetryTimers() {
              for (var i = 0; i < retryTimers.length; i++) {
                clearTimeout(retryTimers[i]);
              }
              retryTimers = [];
              if (autoplayWatchdogTimer) {
                clearInterval(autoplayWatchdogTimer);
                autoplayWatchdogTimer = null;
              }
            }

            function stopProgressPolling() {
              if (progressTimer) {
                clearInterval(progressTimer);
                progressTimer = null;
              }
            }

            function getLoadedVideoId() {
              try {
                if (player && typeof player.getVideoData === 'function') {
                  var vd = player.getVideoData();
                  if (vd && vd.video_id) return String(vd.video_id);
                }
              } catch (e) {}
              return '';
            }

            function isTargetVideoActive() {
              if (!targetVideoId) return true;
              var curId = getLoadedVideoId();
              if (curId && curId !== targetVideoId) return false;
              if (isWarmSwitchPending && curId !== targetVideoId) return false;
              if (!curId && Date.now() < switchGuardUntil) return false;
              return true;
            }

            function markVideoPlayingNow(durationHint, mutedHint) {
              if (hasStartedPlaying || !shouldAutoplayOnReady || userInitiatedPause) return;
              hasStartedPlaying = true;
              isWarmSwitchPending = false;
              switchAttempts = 0;
              clearRetryTimers();
              startProgressPolling();

              var dNow = Number(durationHint || 0);
              if (dNow <= 0 && player && typeof player.getDuration === 'function') {
                try { dNow = Number(player.getDuration() || 0); } catch (err) {}
              }
              var mutedFlag = !!mutedHint;
              if (!mutedFlag && player && typeof player.isMuted === 'function') {
                try { mutedFlag = !!player.isMuted(); } catch (err) {}
              }

              // Dismiss loading cover IMMEDIATELY on frame 0 (zero 190ms mute-fallback holdback!)
              postMsg({ type: 'playing', muted: mutedFlag, duration: dNow, videoId: targetVideoId });

              if (usedMutedFallback || mutedFlag) {
                usedMutedFallback = false;
                setTimeout(function() {
                  if (!shouldAutoplayOnReady || userInitiatedPause) return;
                  try {
                    sendDirectVideoCmd('unmute', null);
                    if (player && typeof player.unMute === 'function') player.unMute();
                    if (player && typeof player.setVolume === 'function') player.setVolume(100);
                  } catch (err) {}
                  setTimeout(function() {
                    var stillMuted = false;
                    try { stillMuted = !!(player && player.isMuted()); } catch (err) {}
                    if (!stillMuted) {
                      postMsg({ type: 'unmuted', videoId: targetVideoId });
                    }
                  }, 80);
                }, 60);
              }

              if (appliedPrefsVideoId !== targetVideoId) {
                appliedPrefsVideoId = targetVideoId;
                applySavedPreferencesToPlayer(false);
                setTimeout(reportQualityAndCaptionsMeta, 320);
                setTimeout(reportQualityAndCaptionsMeta, 1300);
              }
            }

            // Direct HTML5 <video> telemetry bridge from inside /embed/ iframe (instant first-frame & 250ms smooth scrubber!)
            window.addEventListener('message', function(ev) {
              try {
                var data = (typeof ev.data === 'string') ? JSON.parse(ev.data) : ev.data;
                if (!data || !data.__bapBoVideoEvt) return;
                if (!targetVideoId || !isTargetVideoActive()) return;

                if (data.__bapBoVideoEvt === 'firstFrame') {
                  if (shouldAutoplayOnReady && !hasStartedPlaying && !userInitiatedPause) {
                    markVideoPlayingNow(data.duration, data.muted);
                  }
                } else if (data.__bapBoVideoEvt === 'timeupdate') {
                  if (isWarmSwitchPending) return;
                  if (!hasStartedPlaying) {
                    if (shouldAutoplayOnReady && !userInitiatedPause && !data.paused) {
                      markVideoPlayingNow(data.duration, data.muted);
                    } else {
                      return;
                    }
                  }
                  var t = Number(data.current || 0);
                  var d = Number(data.duration || 0);
                  if (t >= 0) {
                    var st = data.paused ? 2 : 1;
                    if (st === 2 && shouldAutoplayOnReady && !hasStartedPlaying && !userInitiatedPause) return;
                    lastTickTimeVal = t;
                    lastReportedSec = Math.floor(t);
                    lastReportedState = st;
                    postMsg({ type: 'tick', current: t, duration: d, state: st, videoId: targetVideoId });
                  }
                }
              } catch (e) {}
            });

            function startProgressPolling() {
              stopProgressPolling();
              progressTimer = setInterval(function() {
                if (!player || !isTargetVideoActive()) return;
                if (typeof player.getCurrentTime === 'function') {
                  try {
                    var t = Number(player.getCurrentTime() || 0);
                    var d = Number(player.getDuration() || 0);
                    var st = (typeof player.getPlayerState === 'function') ? player.getPlayerState() : -1;

                    var prevTickTime = lastTickTimeVal;
                    // Automatic Buffering Stall Recovery: break ~3.5s+ WebKit HLS/DASH stall cleanly
                    if (st === 3 && prevTickTime >= 0 && Math.abs(t - prevTickTime) < 0.05) {
                      bufferingStreak++;
                      if (bufferingStreak >= 7 && !stallRecoveryUsed) {
                        stallRecoveryUsed = true;
                        bufferingStreak = 0;
                        try {
                          if (typeof player.seekTo === 'function') player.seekTo(Math.max(0, t + 0.05), true);
                          if (typeof player.playVideo === 'function') player.playVideo();
                          sendDirectVideoCmd('play', null);
                        } catch (err) {}
                      }
                    } else if (st === 1) {
                      bufferingStreak = 0;
                    }
                    lastTickTimeVal = t;

                    var secFloor = Math.floor(t);
                    var movedForward = (prevTickTime >= 0 && t > prevTickTime + 0.08);
                    if (secFloor !== lastReportedSec || st !== lastReportedState || (movedForward && lastReportedState === 3)) {
                      // Do not push initial spurious paused state during autoplay startup
                      if (st === 2 && shouldAutoplayOnReady && !hasStartedPlaying && !userInitiatedPause) {
                        return;
                      }
                      lastReportedSec = secFloor;
                      lastReportedState = st;
                      postMsg({ type: 'tick', current: t, duration: d, state: st, videoId: targetVideoId });
                    }
                  } catch (e) {}
                }
              }, 500);
            }

            function attemptPlay(allowMutedFallback) {
              if (!player || hasStartedPlaying || userInitiatedPause) return;

              // CRITICAL GUARD: Never call playVideo() on a mismatched video!
              var loadedId = getLoadedVideoId();
              if (targetVideoId && loadedId && loadedId !== targetVideoId) {
                if (isWarmSwitchPending) {
                  var elapsedSw = Date.now() - switchStartedAtMs;
                  if (elapsedSw >= 1400 && !warmSwitchFallbackUsed) {
                    // Warm switch stuck >1.4s -> escalate cleanly to brand-new iframe!
                    warmSwitchFallbackUsed = true;
                    isWarmSwitchPending = false;
                    window.bapBoMountIframe(targetVideoId, pendingStartSeconds, playRequestSeq, lastSwitchCcFlag);
                  }
                  return;
                }
                clearRetryTimers();
                postMsg({ type: 'switchMismatch', videoId: targetVideoId });
                return;
              }

              if (isWarmSwitchPending) {
                if (loadedId === targetVideoId) {
                  isWarmSwitchPending = false;
                } else {
                  var elapsedWait = Date.now() - switchStartedAtMs;
                  if (elapsedWait >= 1400 && !warmSwitchFallbackUsed) {
                    warmSwitchFallbackUsed = true;
                    isWarmSwitchPending = false;
                    window.bapBoMountIframe(targetVideoId, pendingStartSeconds, playRequestSeq, lastSwitchCcFlag);
                  }
                  return;
                }
              }

              if (!isTargetVideoActive()) {
                return;
              }

              var state = -1;
              try {
                if (typeof player.getPlayerState === 'function') {
                  state = player.getPlayerState();
                }
              } catch (e) {}

              if (state === 1) {
                markVideoPlayingNow(0, false);
                return;
              }
              if (state === 3) {
                postMsg({ type: 'buffering', videoId: targetVideoId });
                return;
              }

              try {
                if (allowMutedFallback) {
                  usedMutedFallback = true;
                  sendDirectVideoCmd('mute', null);
                  if (typeof player.mute === 'function') player.mute();
                  if (typeof player.playVideo === 'function') player.playVideo();
                } else {
                  sendDirectVideoCmd('unmute', null);
                  if (typeof player.unMute === 'function') player.unMute();
                  if (typeof player.setVolume === 'function') player.setVolume(100);
                  if (typeof player.playVideo === 'function') player.playVideo();
                }
                kickIframeVideoElement();
              } catch (e) {}
            }

            function scheduleFastAutoplayWatchdog(initialDelayMs) {
              clearRetryTimers();
              hasStartedPlaying = false;
              usedMutedFallback = false;
              userInitiatedPause = false;
              autoplayStartedAtMs = Date.now();
              var d0 = initialDelayMs || 0;

              var startLoop = function() {
                attemptPlay(false);
                autoplayWatchdogTimer = setInterval(function() {
                  if (hasStartedPlaying || userInitiatedPause || !shouldAutoplayOnReady) {
                    clearRetryTimers();
                    return;
                  }
                  var elapsed = Date.now() - autoplayStartedAtMs;
                  if (elapsed > 6500) {
                    clearRetryTimers();
                    return;
                  }
                  attemptPlay(elapsed >= 1700);
                }, 220);
              };

              if (d0 === 0) {
                startLoop();
              } else {
                retryTimers.push(setTimeout(startLoop, d0));
              }
            }

            window.bapBoKickAutoplay = function(vid, seq) {
              if (vid) targetVideoId = vid;
              if (typeof seq === 'number') playRequestSeq = seq;
              shouldAutoplayOnReady = true;
              userInitiatedPause = false;
              if (player && !hasStartedPlaying) {
                scheduleFastAutoplayWatchdog(0);
              }
            };

            window.bapBoStartCued = function(vid, seq) {
              if (vid) targetVideoId = vid;
              pendingStartSeconds = 0;
              if (typeof seq === 'number') playRequestSeq = seq;
              shouldAutoplayOnReady = true;
              userInitiatedPause = false;
              isWarmSwitchPending = false;
              warmSwitchFallbackUsed = false;
              switchGuardUntil = 0;
              switchAttempts = 0;
              appliedPrefsVideoId = '';
              bufferingStreak = 0;
              stallRecoveryUsed = false;
              lastReportedSec = -1;
              lastReportedState = -99;
              lastTickTimeVal = -1;
              if (!player) return;
              startProgressPolling();
              scheduleFastAutoplayWatchdog(0);
            };

            // Warm In-Iframe Episode Switch: reuses loaded YouTube base.js in RAM (~0.5-0.9s) with strict Target-ID lock & 1.4s clean-iframe fallback!
            window.bapBoSwitchVideo = function(vid, startSec, seq, ccFlagVal) {
              clearRetryTimers();
              stopProgressPolling();
              if (!player || typeof player.loadVideoById !== 'function') {
                return window.bapBoMountIframe(vid, startSec, seq, ccFlagVal);
              }

              // Silence previous video & reset iframe autoplay/firstFrame flags in <5ms
              sendDirectVideoCmd('prepareSwitch', null);
              sendDirectVideoCmd('pause', null);
              try { if (typeof player.pauseVideo === 'function') player.pauseVideo(); } catch (e) {}

              targetVideoId = vid;
              pendingStartSeconds = Math.max(0, Number(startSec || 0));
              if (typeof seq === 'number') playRequestSeq = seq;
              lastSwitchCcFlag = (ccFlagVal ? 1 : 0);
              shouldAutoplayOnReady = true;
              userInitiatedPause = false;
              hasStartedPlaying = false;
              usedMutedFallback = false;
              isWarmSwitchPending = true;
              warmSwitchFallbackUsed = false;
              switchStartedAtMs = Date.now();
              switchGuardUntil = switchStartedAtMs + 400;
              switchAttempts = 0;
              appliedPrefsVideoId = '';
              bufferingStreak = 0;
              stallRecoveryUsed = false;
              lastReportedSec = -1;
              lastReportedState = -99;
              lastTickTimeVal = -1;

              try {
                if (typeof player.unMute === 'function') player.unMute();
                if (typeof player.setVolume === 'function') player.setVolume(100);
                player.loadVideoById({ videoId: vid, startSeconds: pendingStartSeconds });
              } catch (e) {
                return window.bapBoMountIframe(vid, startSec, seq, ccFlagVal);
              }

              startProgressPolling();
              scheduleFastAutoplayWatchdog(180);
              return true;
            };

            // Warm Park on Close: silences & stops <video> immediately while keeping YouTube iframe warm in RAM for instant next open!
            window.bapBoParkWarm = function() {
              shouldAutoplayOnReady = false;
              hasStartedPlaying = false;
              userInitiatedPause = false;
              isWarmSwitchPending = false;
              targetVideoId = '';
              appliedPrefsVideoId = '';
              clearRetryTimers();
              stopProgressPolling();
              sendDirectVideoCmd('pause', null);
              sendDirectVideoCmd('mute', null);
              if (!player) return;
              try {
                if (typeof player.mute === 'function') player.mute();
                if (typeof player.stopVideo === 'function') player.stopVideo();
              } catch (e) {}
            };

            window.bapBoClearIframe = function() {
              shouldAutoplayOnReady = false;
              hasStartedPlaying = false;
              userInitiatedPause = false;
              isWarmSwitchPending = false;
              targetVideoId = '';
              appliedPrefsVideoId = '';
              clearRetryTimers();
              stopProgressPolling();
              if (player) {
                try { if (typeof player.stopVideo === 'function') player.stopVideo(); } catch (e) {}
                try { if (typeof player.destroy === 'function') player.destroy(); } catch (e) {}
                player = null;
              }
              var host = document.getElementById('player-host');
              if (host) {
                host.innerHTML = '';
              }
            };

            window.bapBoMountIframe = function(vid, startSec, seq, ccFlagVal) {
              clearRetryTimers();
              stopProgressPolling();
              if (player) {
                try { if (typeof player.stopVideo === 'function') player.stopVideo(); } catch (e) {}
                try { if (typeof player.destroy === 'function') player.destroy(); } catch (e) {}
                player = null;
              }

              targetVideoId = vid;
              pendingStartSeconds = Math.max(0, Number(startSec || 0));
              if (typeof seq === 'number') playRequestSeq = seq;
              lastSwitchCcFlag = (ccFlagVal ? 1 : 0);
              shouldAutoplayOnReady = true;
              userInitiatedPause = false;
              hasStartedPlaying = false;
              usedMutedFallback = false;
              isWarmSwitchPending = false;
              warmSwitchFallbackUsed = true;
              switchGuardUntil = 0;
              switchAttempts = 0;
              appliedPrefsVideoId = '';
              bufferingStreak = 0;
              stallRecoveryUsed = false;
              lastReportedSec = -1;
              lastReportedState = -99;
              lastTickTimeVal = -1;

              var host = document.getElementById('player-host');
              if (!host) return false;
              host.innerHTML = '';

              var iframe = document.createElement('iframe');
              iframe.id = 'player';
              iframe.setAttribute('allow', 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture');
              iframe.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
              var ccParam = (ccFlagVal ? 1 : 0);
              iframe.src = 'https://www.youtube-nocookie.com/embed/' + encodeURIComponent(vid)
                + '?autoplay=1&controls=0&disablekb=1&fs=0&playsinline=1&enablejsapi=1&rel=0&modestbranding=1&iv_load_policy=3'
                + '&cc_load_policy=' + ccParam
                + '&start=' + pendingStartSeconds
                + '&origin=' + encodedOrigin
                + '&widget_referrer=' + encodedOrigin;
              host.appendChild(iframe);

              if (ytApiReady && typeof YT !== 'undefined' && YT.Player) {
                bindPlayerToCurrentIframe();
              }
              return true;
            };

            window.bapBoForcePlay = function() {
              userInitiatedPause = false;
              shouldAutoplayOnReady = true;
              sendDirectVideoCmd('unmute', null);
              sendDirectVideoCmd('play', null);
              if (!player) return;
              try {
                if (typeof player.unMute === 'function') player.unMute();
                if (typeof player.setVolume === 'function') player.setVolume(100);
                if (typeof player.playVideo === 'function') player.playVideo();
                startProgressPolling();
              } catch (e) {}
            };

            window.bapBoPause = function() {
              userInitiatedPause = true;
              shouldAutoplayOnReady = false;
              clearRetryTimers();
              sendDirectVideoCmd('pause', null);
              if (!player) return;
              try {
                if (typeof player.pauseVideo === 'function') player.pauseVideo();
              } catch (e) {}
            };

            window.bapBoStop = function() {
              shouldAutoplayOnReady = false;
              hasStartedPlaying = false;
              userInitiatedPause = false;
              isWarmSwitchPending = false;
              targetVideoId = '';
              appliedPrefsVideoId = '';
              clearRetryTimers();
              stopProgressPolling();
              sendDirectVideoCmd('pause', null);
              if (!player) return;
              try {
                if (typeof player.stopVideo === 'function') player.stopVideo();
              } catch (e) {}
            };

            window.bapBoSeekTo = function(sec) {
              var safeTarget = Math.max(0, Number(sec || 0));
              sendDirectVideoCmd('seek', safeTarget);
              if (!player) return;
              try {
                if (typeof player.seekTo === 'function') player.seekTo(safeTarget, true);
              } catch (e) {}
            };

            window.bapBoMute = function() {
              sendDirectVideoCmd('mute', null);
              if (!player) return;
              try {
                if (typeof player.mute === 'function') player.mute();
              } catch (e) {}
            };

            window.bapBoUnmute = function() {
              sendDirectVideoCmd('unmute', null);
              if (!player) return;
              try {
                usedMutedFallback = false;
                if (typeof player.unMute === 'function') player.unMute();
                if (typeof player.setVolume === 'function') player.setVolume(100);
                if (typeof player.playVideo === 'function') player.playVideo();
                postMsg({ type: 'unmuted' });
              } catch (e) {}
            };

            var preferredQuality = '\(initialQualityCode)';
            var preferredSpeed = \(initialSpeed);
            var captionsPrefEnabled = \(captionsEnabled ? "true" : "false");
            var captionsPrefLang = '\(initialCaptionLang)';
            var captionsPrefSize = \(initialCaptionSize);
            var captionsPrefFontPx = \(initialCaptionFontPx);
            var captionsPrefBg = '\(initialCaptionBg)';
            var captionsPrefShadow = '\(initialCaptionShadow)';
            var captionsPrefBottom = '\(initialCaptionBottom)';

            function getCaptionModuleName() {
              if (!player || typeof player.getOptions !== 'function') return 'captions';
              try {
                var opts = player.getOptions() || [];
                if (opts.indexOf('captions') !== -1) return 'captions';
                if (opts.indexOf('cc') !== -1) return 'cc';
              } catch (e) {}
              return 'captions';
            }

            function broadcastCaptionStyleToIframe() {
              try {
                var f = document.getElementById('player');
                if (f && f.contentWindow) {
                  f.contentWindow.postMessage(JSON.stringify({
                    __bapBoCaptionCmd: true,
                    enabled: !!captionsPrefEnabled,
                    fontPx: Number(captionsPrefFontPx || 15),
                    bg: String(captionsPrefBg || 'rgba(0, 0, 0, 0.70)'),
                    shadow: String(captionsPrefShadow || '0 1px 3px rgba(0,0,0,0.92)'),
                    bottom: String(captionsPrefBottom || '5%')
                  }), '*');
                }
              } catch (e) {}
            }

            function reportQualityAndCaptionsMeta() {
              if (!player) return;
              try {
                var activeQ = (typeof player.getPlaybackQuality === 'function') ? String(player.getPlaybackQuality() || 'default') : 'default';
                var availQ = (typeof player.getAvailableQualityLevels === 'function') ? (player.getAvailableQualityLevels() || []) : [];
                postMsg({ type: 'qualityInfo', active: activeQ, available: availQ, videoId: targetVideoId });
              } catch (e) {}
              try {
                var mod = getCaptionModuleName();
                var rawTracks = (typeof player.getOption === 'function') ? (player.getOption(mod, 'tracklist') || []) : [];
                if ((!rawTracks || !rawTracks.length) && typeof player.getOption === 'function') {
                  var altMod = (mod === 'captions') ? 'cc' : 'captions';
                  rawTracks = player.getOption(altMod, 'tracklist') || [];
                  if (rawTracks && rawTracks.length) mod = altMod;
                }
                var tracks = [];
                if (Array.isArray(rawTracks)) {
                  for (var i = 0; i < rawTracks.length; i++) {
                    var tr = rawTracks[i];
                    if (tr && tr.languageCode) {
                      tracks.push({
                        code: String(tr.languageCode),
                        name: String(tr.displayName || tr.languageName || tr.languageCode)
                      });
                    }
                  }
                }
                var curTrack = (typeof player.getOption === 'function') ? player.getOption(mod, 'track') : null;
                var curLang = (curTrack && curTrack.languageCode) ? String(curTrack.languageCode) : '';
                postMsg({ type: 'captionInfo', tracks: tracks, activeLang: curLang, videoId: targetVideoId });
              } catch (e) {}
            }

            function applySavedPreferencesToPlayer(nudgeBuffer) {
              if (!player) return;
              try {
                if (preferredSpeed > 0) {
                  sendDirectVideoCmd('rate', preferredSpeed);
                  if (typeof player.setPlaybackRate === 'function') {
                    player.setPlaybackRate(preferredSpeed);
                  }
                }
              } catch (e) {}

              try {
                if (preferredQuality && preferredQuality !== 'default') {
                  if (typeof player.setPlaybackQualityRange === 'function') {
                    player.setPlaybackQualityRange(preferredQuality, preferredQuality);
                  }
                  if (typeof player.setPlaybackQuality === 'function') {
                    player.setPlaybackQuality(preferredQuality);
                  }
                } else {
                  if (typeof player.setPlaybackQualityRange === 'function') {
                    player.setPlaybackQualityRange('small', 'hd1080');
                  }
                  if (typeof player.setPlaybackQuality === 'function') {
                    player.setPlaybackQuality('default');
                  }
                }
                if (nudgeBuffer && typeof player.getCurrentTime === 'function' && typeof player.seekTo === 'function') {
                  var nowT = Number(player.getCurrentTime() || 0);
                  if (nowT > 0.2) {
                    player.seekTo(nowT, true);
                  }
                }
              } catch (e) {}

              try {
                var mod = getCaptionModuleName();
                if (captionsPrefEnabled) {
                  if (typeof player.loadModule === 'function') {
                    player.loadModule('captions');
                    player.loadModule('cc');
                  }
                  if (typeof player.setOption === 'function') {
                    player.setOption(mod, 'fontSize', captionsPrefSize);
                    var list = player.getOption(mod, 'tracklist') || [];
                    var baseTrack = (Array.isArray(list) && list.length > 0) ? list[0] : null;
                    if (captionsPrefLang) {
                      var exact = null;
                      if (Array.isArray(list)) {
                        for (var i = 0; i < list.length; i++) {
                          if (list[i] && list[i].languageCode === captionsPrefLang) {
                            exact = list[i];
                            break;
                          }
                        }
                      }
                      if (exact) {
                        player.setOption(mod, 'track', exact);
                      } else if (baseTrack && baseTrack.languageCode) {
                        player.setOption(mod, 'track', {
                          languageCode: baseTrack.languageCode,
                          translationLanguage: { languageCode: captionsPrefLang }
                        });
                      } else {
                        player.setOption(mod, 'track', { languageCode: captionsPrefLang });
                      }
                    } else if (baseTrack) {
                      player.setOption(mod, 'track', baseTrack);
                    }
                    player.setOption(mod, 'reload', true);
                  }
                } else {
                  if (typeof player.unloadModule === 'function') {
                    player.unloadModule('captions');
                    player.unloadModule('cc');
                  }
                }
              } catch (e) {}

              broadcastCaptionStyleToIframe();
              setTimeout(broadcastCaptionStyleToIframe, 200);
            }

            window.bapBoSetCaptions = function(enabled, langCode, fontSizeCode, fontPx, bgCss, shadowCss, bottomCss) {
              captionsPrefEnabled = !!enabled;
              if (typeof langCode === 'string') captionsPrefLang = langCode;
              if (typeof fontSizeCode === 'number') captionsPrefSize = fontSizeCode;
              if (typeof fontPx === 'number') captionsPrefFontPx = fontPx;
              if (typeof bgCss === 'string' && bgCss) captionsPrefBg = bgCss;
              if (typeof shadowCss === 'string' && shadowCss) captionsPrefShadow = shadowCss;
              if (typeof bottomCss === 'string' && bottomCss) captionsPrefBottom = bottomCss;
              applySavedPreferencesToPlayer(false);
              setTimeout(reportQualityAndCaptionsMeta, 320);
            };

            window.bapBoSetQuality = function(q) {
              preferredQuality = q || 'default';
              applySavedPreferencesToPlayer(true);
              setTimeout(reportQualityAndCaptionsMeta, 350);
              setTimeout(reportQualityAndCaptionsMeta, 1200);
            };

            window.bapBoSetSpeed = function(rate) {
              preferredSpeed = Number(rate || 1.0);
              sendDirectVideoCmd('rate', preferredSpeed);
              if (player && typeof player.setPlaybackRate === 'function') {
                try { player.setPlaybackRate(preferredSpeed); } catch (e) {}
              }
            };

            window.bapBoQueryMeta = function() {
              if (player && typeof player.loadModule === 'function') {
                try {
                  player.loadModule('captions');
                  player.loadModule('cc');
                } catch (e) {}
              }
              broadcastCaptionStyleToIframe();
              reportQualityAndCaptionsMeta();
            };

            function bindPlayerToCurrentIframe() {
              var iframeEl = document.getElementById('player');
              if (!iframeEl || typeof YT === 'undefined' || !YT.Player) return;
              player = new YT.Player('player', {
                events: {
                  onReady: function(e) {
                    broadcastCaptionStyleToIframe();
                    postMsg({ type: 'ready' });
                    if (shouldAutoplayOnReady && !userInitiatedPause) {
                      startProgressPolling();
                      scheduleFastAutoplayWatchdog(0);
                    }
                  },
                  onPlaybackQualityChange: function(e) {
                    reportQualityAndCaptionsMeta();
                  },
                  onStateChange: function(e) {
                    if (!isTargetVideoActive()) {
                      var wrongId = getLoadedVideoId();
                      if (e.data === 1 && targetVideoId && wrongId && wrongId !== targetVideoId) {
                        if (isWarmSwitchPending) {
                          sendDirectVideoCmd('pause', null);
                          try { if (typeof player.pauseVideo === 'function') player.pauseVideo(); } catch (err) {}
                          return;
                        }
                        clearRetryTimers();
                        postMsg({ type: 'switchMismatch', videoId: targetVideoId });
                      }
                      return;
                    }
                    if (e.data === 1) {
                      markVideoPlayingNow(0, false);
                    } else if (e.data === 2) {
                      // CRITICAL: If YouTube pauses right after seeking to a resume timestamp during initial autoplay, kick playVideo instead of showing Paused HUD!
                      if (shouldAutoplayOnReady && !hasStartedPlaying && !userInitiatedPause) {
                        attemptPlay(false);
                      } else {
                        postMsg({ type: 'paused', videoId: targetVideoId });
                      }
                    } else if (e.data === 3) {
                      postMsg({ type: 'buffering', videoId: targetVideoId });
                    } else if (e.data === 5 && shouldAutoplayOnReady && !hasStartedPlaying && !userInitiatedPause) {
                      attemptPlay(false);
                    } else if (e.data === 0) {
                      stopProgressPolling();
                      postMsg({ type: 'ended', videoId: targetVideoId });
                    }
                  },
                  onError: function(e) {
                    clearRetryTimers();
                    postMsg({ type: 'error', code: e.data || 0, videoId: targetVideoId });
                  }
                }
              });
            }

            function onYouTubeIframeAPIReady() {
              ytApiReady = true;
              bindPlayerToCurrentIframe();
            }
          </script>
        </body>
        </html>
        """
        wv.loadHTMLString(html, baseURL: Self.containerURL)
    }

    private func scheduleLoadingSafetyDismiss() {
        loadingSafetyTask?.cancel()
        let expectedSeq = activePlaySeq
        loadingSafetyTask = Task { [weak self] in
            // Stage 1 (2.2s): Non-destructive gentle autoplay nudge — NEVER kills an actively loading iframe!
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled, let self = self, self.activePlaySeq == expectedSeq else { return }
            if self.isStartingPlayback && !self.isPlaying && self.isPlaybackActive {
                self.webView?.evaluateJavaScript(
                    "if (typeof window.bapBoForcePlay === 'function') { window.bapBoForcePlay(); }",
                    completionHandler: nil
                )
            }

            // Stage 2 (6.0s total): Only reboot via bootEngine if truly hung (not ready AND not buffering)
            try? await Task.sleep(nanoseconds: 3_800_000_000)
            guard !Task.isCancelled, self.activePlaySeq == expectedSeq else { return }
            if self.isStartingPlayback && !self.isPlaying && self.isPlaybackActive {
                if !self.isPlayerReady && !self.isBuffering && !self.didFallbackBootForCurrentSeq && !self.currentVideoID.isEmpty {
                    self.didFallbackBootForCurrentSeq = true
                    self.bootEngine(videoId: self.currentVideoID, startSeconds: Int(self.timeline.currentTime), autoplay: true)
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    guard !Task.isCancelled, self.activePlaySeq == expectedSeq else { return }
                }
                if self.isStartingPlayback {
                    withAnimation(.easeOut(duration: 0.16)) {
                        self.isStartingPlayback = false
                    }
                }
            }
        }
    }

    private func handleMemoryWarning() {
        guard !isPlaybackActive, activeViewport == nil else { return }
        webView?.stopLoading()
        webView?.removeFromSuperview()
        webView = nil
        isEngineBooted = false
        isPlayerReady = false
        warmedSeedVideoID = ""
    }

    private func handleAudioInterruption(typeRaw: UInt?, optionsRaw: UInt?) {
        guard isPlaybackActive,
              let typeRaw = typeRaw,
              let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }

        switch type {
        case .began:
            if isPlaying {
                pause()
            }
        case .ended:
            if let optsRaw = optionsRaw {
                let opts = AVAudioSession.InterruptionOptions(rawValue: optsRaw)
                if opts.contains(.shouldResume), UIApplication.shared.applicationState == .active {
                    resumePlay()
                }
            }
        @unknown default:
            break
        }
    }

    private func handleAudioRouteChange(reasonRaw: UInt?) {
        guard isPlaybackActive, isPlaying,
              let reasonRaw = reasonRaw,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return }
        if reason == .oldDeviceUnavailable {
            pause()
        }
    }

    /// 5-Layer CSP-Proof Embed Stripper (isolated .defaultClient world, all frames, only activates inside /embed/).
    /// Mathematically center-locks <video> (zero misalignment across Portrait, Landscape & Mini-Player!) while removing YouTube logo & "Video khác".
    private static let iframeCleanOverlayScript: String = """
    (function() {
      var path = '';
      try { path = String(window.location.pathname || ''); } catch (e) {}
      if (path.indexOf('/embed/') !== 0) return;

      var css = `
        html, body {
          position: fixed !important;
          inset: 0 !important;
          top: 0 !important;
          left: 0 !important;
          width: 100% !important;
          height: 100% !important;
          margin: 0 !important;
          padding: 0 !important;
          background: #000 !important;
          overflow: hidden !important;
          user-select: none !important;
          -webkit-user-select: none !important;
        }
        /* NUCLEAR WHITELIST: Inside player root, keep ONLY the video container and captions */
        #movie_player > *:not(.html5-video-container):not(.ytp-caption-window-container),
        .html5-video-player > *:not(.html5-video-container):not(.ytp-caption-window-container),
        .html5-video-container > *:not(video) {
          display: none !important;
          opacity: 0 !important;
          visibility: hidden !important;
          pointer-events: none !important;
          width: 0 !important;
          height: 0 !important;
          max-width: 0 !important;
          max-height: 0 !important;
          overflow: hidden !important;
        }
        /* Explicit YouTube chrome/logo/More Videos selectors (STRICTLY scoped — NEVER matches #movie_player!) */
        [class*="pause-overlay"],
        [class*="more-videos"],
        [class*="related-video"],
        [class*="suggestions-container"],
        [class*="watermark"],
        [class*="youtube-button"],
        [class*="watch-on-youtube"],
        [class*="branding-img"],
        [class*="iv-branding"],
        [class*="impression-link"],
        [class*="chrome-top"],
        [class*="chrome-bottom"],
        [class*="gradient-top"],
        [class*="gradient-bottom"],
        [class*="endscreen"],
        [class*="videowall"],
        [class*="ce-element"],
        [class*="cards-teaser"],
        [class*="cards-button"],
        [class*="suggested-action"],
        [class*="large-play-button"],
        [class*="cued-thumbnail"],
        [class*="copylink"],
        [class*="share-button"],
        [class*="watch-later"],
        [class*="title-link"],
        [class*="title-channel"],
        [class*="spinner"],
        [class*="bezel"],
        [class*="paid-content"],
        .ytp-scroll-min,
        .ytp-show-cards-title,
        .ytp-overflow-button,
        .ytp-title,
        a[href*="youtube.com"],
        a[href*="youtu.be"],
        a[aria-label*="YouTube"],
        button[aria-label*="YouTube"],
        a[title*="YouTube"],
        button[title*="YouTube"] {
          display: none !important;
          opacity: 0 !important;
          visibility: hidden !important;
          pointer-events: none !important;
        }
        /* POSITIVE PROTECTION & DEAD-CENTER LOCK: Video always fills 100% centered with zero offset! */
        #player,
        #movie_player,
        .html5-video-player,
        .html5-video-container {
          display: block !important;
          visibility: visible !important;
          opacity: 1 !important;
          position: fixed !important;
          inset: 0 !important;
          top: 0 !important;
          left: 0 !important;
          width: 100% !important;
          height: 100% !important;
          max-width: none !important;
          max-height: none !important;
          margin: 0 !important;
          padding: 0 !important;
          transform: none !important;
          background: #000 !important;
        }
        video,
        .html5-main-video {
          display: block !important;
          visibility: visible !important;
          opacity: 1 !important;
          position: fixed !important;
          inset: 0 !important;
          top: 0 !important;
          left: 0 !important;
          width: 100% !important;
          height: 100% !important;
          max-width: none !important;
          max-height: none !important;
          margin: 0 !important;
          padding: 0 !important;
          transform: none !important;
          object-fit: contain !important;
        }
        .ytp-caption-window-container {
          position: fixed !important;
          left: 0 !important;
          right: 0 !important;
          top: 0 !important;
          bottom: 0 !important;
          width: 100% !important;
          height: 100% !important;
          pointer-events: none !important;
          z-index: 10 !important;
          transform: none !important;
        }
        /* Hide noisy top-left auto-translate toast banner ("Tiếng Việt (được tạo tự động) -> ...") */
        .ytp-caption-window-top {
          display: none !important;
          opacity: 0 !important;
          visibility: hidden !important;
        }
        .caption-window,
        .ytp-caption-window-bottom,
        .ytp-caption-window-rollup {
          position: fixed !important;
          left: 50% !important;
          right: auto !important;
          top: auto !important;
          bottom: var(--bapbo-cc-bottom, 5%) !important;
          margin: 0 !important;
          margin-left: 0 !important;
          transform: translateX(-50%) !important;
          width: auto !important;
          max-width: 90vw !important;
          text-align: center !important;
          background: transparent !important;
          pointer-events: none !important;
        }
        .captions-text {
          display: inline-block !important;
          max-width: 90vw !important;
          text-align: center !important;
          white-space: normal !important;
          word-break: break-word !important;
          overflow-wrap: anywhere !important;
          line-height: 1.32 !important;
        }
        .caption-visual-line {
          display: block !important;
          text-align: center !important;
          white-space: normal !important;
        }
        .ytp-caption-segment {
          display: inline !important;
          white-space: normal !important;
          font-family: -apple-system, BlinkMacSystemFont, "SF Pro Rounded", sans-serif !important;
          font-size: var(--bapbo-cc-font-size, 15px) !important;
          font-weight: 700 !important;
          color: #ffffff !important;
          background: var(--bapbo-cc-bg, rgba(0, 0, 0, 0.70)) !important;
          padding: 2px 7px !important;
          border-radius: 6px !important;
          box-decoration-break: clone !important;
          -webkit-box-decoration-break: clone !important;
          text-shadow: var(--bapbo-cc-shadow, 0 1px 3px rgba(0, 0, 0, 0.92)) !important;
        }
        html[data-bapbo-cc="off"] .ytp-caption-window-container {
          display: none !important;
          opacity: 0 !important;
          visibility: hidden !important;
        }
      `;

      function applyStylesheet() {
        try {
          if (!window.__bapBoAdoptedSheet && typeof CSSStyleSheet === 'function' && 'adoptedStyleSheets' in document) {
            var sheet = new CSSStyleSheet();
            if (typeof sheet.replaceSync === 'function') {
              sheet.replaceSync(css);
              document.adoptedStyleSheets = Array.prototype.slice.call(document.adoptedStyleSheets || []).concat([sheet]);
              window.__bapBoAdoptedSheet = true;
            }
          }
        } catch (e) {}

        try {
          var nonceEl = document.querySelector('style[nonce], script[nonce]');
          var pageNonce = nonceEl ? (nonceEl.nonce || nonceEl.getAttribute('nonce') || '') : '';
          var existing = document.getElementById('bapbo-clean-yt');
          if (existing) {
            if (pageNonce && existing.getAttribute('nonce') !== pageNonce) {
              existing.parentNode && existing.parentNode.removeChild(existing);
              existing = null;
            }
          }
          if (!existing) {
            var s = document.createElement('style');
            s.id = 'bapbo-clean-yt';
            s.type = 'text/css';
            if (pageNonce) s.setAttribute('nonce', pageNonce);
            s.appendChild(document.createTextNode(css));
            var target = document.head || document.documentElement;
            if (target) target.appendChild(s);
          }
        } catch (e) {}
      }

      var SKIP_TAGS = { SCRIPT: 1, STYLE: 1, LINK: 1, META: 1, TITLE: 1, HEAD: 1, TEMPLATE: 1, VIDEO: 1 };
      var EXPLICIT_SELECTOR = [
        'a[href*="youtube.com"]',
        'a[href*="youtu.be"]',
        'a[aria-label*="YouTube"]',
        'button[aria-label*="YouTube"]',
        'a[title*="YouTube"]',
        'button[title*="YouTube"]',
        '[class*="pause-overlay"]',
        '[class*="more-videos"]',
        '[class*="related-video"]',
        '[class*="suggestions-container"]',
        '[class*="watermark"]',
        '[class*="youtube-button"]',
        '[class*="watch-on-youtube"]',
        '[class*="branding-img"]',
        '[class*="iv-branding"]',
        '[class*="impression-link"]',
        '[class*="chrome-top"]',
        '[class*="chrome-bottom"]',
        '[class*="gradient-top"]',
        '[class*="gradient-bottom"]',
        '[class*="endscreen"]',
        '[class*="videowall"]',
        '[class*="ce-element"]',
        '[class*="cards-teaser"]',
        '[class*="large-play-button"]',
        '[class*="cued-thumbnail"]',
        '[class*="copylink"]',
        '[class*="share-button"]',
        '[class*="watch-later"]',
        '[class*="title-link"]',
        '[class*="spinner"]',
        '[class*="bezel"]',
        '.ytp-scroll-min',
        '.ytp-title'
      ].join(',');

      function isProtectedVideoPath(el, video) {
        if (!el || el.nodeType !== 1) return false;
        if (el.tagName === 'VIDEO' || el.tagName === 'BODY' || el.tagName === 'HTML') return true;
        if (el.id === 'movie_player' || el.id === 'player') return true;
        var cls = (typeof el.className === 'string') ? el.className : '';
        if (cls.indexOf('html5-video-player') !== -1 || cls.indexOf('html5-video-container') !== -1 || cls.indexOf('html5-main-video') !== -1) {
          return true;
        }
        if (video && (el === video || el.contains(video))) return true;
        return false;
      }

      function isCaptionNode(el) {
        if (!el || el.nodeType !== 1) return false;
        var cls = (typeof el.className === 'string') ? el.className.toLowerCase() : '';
        if (cls.indexOf('caption') !== -1) return true;
        try {
          if (el.querySelector && el.querySelector('.ytp-caption-window-container, .caption-window')) return true;
        } catch (e) {}
        return false;
      }

      function ensureVisible(el) {
        if (!el || el.nodeType !== 1) return;
        if (el.hidden) {
          el.hidden = false;
          try { el.removeAttribute('hidden'); } catch (e) {}
        }
        try {
          if (el.style.display === 'none') el.style.setProperty('display', 'block', 'important');
          if (el.style.visibility === 'hidden') el.style.setProperty('visibility', 'visible', 'important');
          if (el.style.opacity === '0') el.style.setProperty('opacity', '1', 'important');
        } catch (e) {}
      }

      function hideNode(el, video) {
        if (!el || el.nodeType !== 1 || SKIP_TAGS[el.tagName]) return;
        if (isProtectedVideoPath(el, video) || isCaptionNode(el)) return;
        if (!el.hidden) {
          el.hidden = true;
          try { el.setAttribute('hidden', ''); } catch (e) {}
        }
        try {
          if (el.style.display !== 'none') el.style.setProperty('display', 'none', 'important');
          if (el.style.opacity !== '0') el.style.setProperty('opacity', '0', 'important');
          if (el.style.visibility !== 'hidden') el.style.setProperty('visibility', 'hidden', 'important');
          if (el.style.pointerEvents !== 'none') el.style.setProperty('pointer-events', 'none', 'important');
        } catch (e) {}
      }

      function sweepExplicit(root, video) {
        if (!root || !root.querySelectorAll) return;
        try {
          var nodes = root.querySelectorAll(EXPLICIT_SELECTOR);
          for (var i = 0; i < nodes.length; i++) {
            hideNode(nodes[i], video);
          }
        } catch (e) {}
      }

      var isCleaning = false;
      var cleanTimer = null;
      var videoHooked = null;

      function cleanEmbedDOM() {
        if (isCleaning) return;
        isCleaning = true;
        try {
          applyStylesheet();

          var video = document.querySelector('video');
          var playerRoot = document.getElementById('movie_player') || document.querySelector('.html5-video-player');

          if (playerRoot) ensureVisible(playerRoot);
          if (video) {
            ensureVisible(video);
            var up = video.parentElement;
            while (up && up !== document.documentElement) {
              ensureVisible(up);
              up = up.parentElement;
            }
          }

          if (playerRoot) {
            var children = playerRoot.children;
            for (var i = 0; i < children.length; i++) {
              var ch = children[i];
              if (isProtectedVideoPath(ch, video)) {
                if (video) {
                  var subs = ch.children;
                  for (var j = 0; j < subs.length; j++) {
                    hideNode(subs[j], video);
                  }
                }
              } else if (!isCaptionNode(ch)) {
                hideNode(ch, video);
              }
            }
          }

          if (video) {
            var cur = video;
            while (cur && cur !== document.body && cur.parentElement) {
              var parent = cur.parentElement;
              var sibs = parent.children;
              for (var k = 0; k < sibs.length; k++) {
                var s = sibs[k];
                if (s === cur || isCaptionNode(s)) continue;
                hideNode(s, video);
              }
              cur = parent;
            }

            if (videoHooked !== video) {
              videoHooked = video;
              var wantsAutoplay = (String(window.location.search || '').indexOf('autoplay=1') !== -1);
              window.__bapBoInitialAutoplayDone = false;
              window.__bapBoFirstFrameSrc = '';
              var lastEmitTimeMs = 0;
              var lastObservedSrc = String(video.currentSrc || '');
              var emitParentEvt = function(evtType) {
                try {
                  window.parent.postMessage(JSON.stringify({
                    __bapBoVideoEvt: evtType,
                    current: Number(video.currentTime || 0),
                    duration: Number(isFinite(video.duration) ? video.duration : 0),
                    muted: !!video.muted,
                    paused: !!video.paused
                  }), '*');
                } catch (e) {}
              };
              var resetForNewSourceIfNeeded = function() {
                var curSrc = String(video.currentSrc || '');
                if (curSrc && curSrc !== lastObservedSrc) {
                  lastObservedSrc = curSrc;
                  window.__bapBoInitialAutoplayDone = false;
                  window.__bapBoFirstFrameSrc = '';
                }
              };
              var pulseClean = function() {
                cleanEmbedDOM();
                setTimeout(cleanEmbedDOM, 120);
              };
              var kickInitialAutoplay = function() {
                resetForNewSourceIfNeeded();
                if (!wantsAutoplay || window.__bapBoInitialAutoplayDone) return;
                try {
                  if (video.paused && !video.ended) {
                    var p = video.play();
                    if (p && typeof p.catch === 'function') p.catch(function() {});
                  }
                } catch (e) {}
              };
              video.addEventListener('emptied', function() {
                window.__bapBoInitialAutoplayDone = false;
                window.__bapBoFirstFrameSrc = '';
              }, true);
              video.addEventListener('playing', function() {
                resetForNewSourceIfNeeded();
                window.__bapBoInitialAutoplayDone = true;
                var curSrc = String(video.currentSrc || 'playing');
                if (window.__bapBoFirstFrameSrc !== curSrc) {
                  window.__bapBoFirstFrameSrc = curSrc;
                  emitParentEvt('firstFrame');
                }
              }, true);
              video.addEventListener('timeupdate', function() {
                var nowMs = Date.now();
                if (!video.paused && !video.ended && video.readyState >= 2) {
                  if (nowMs - lastEmitTimeMs >= 220) {
                    lastEmitTimeMs = nowMs;
                    var curSrc = String(video.currentSrc || 'playing');
                    if (window.__bapBoFirstFrameSrc !== curSrc) {
                      window.__bapBoFirstFrameSrc = curSrc;
                      emitParentEvt('firstFrame');
                    } else {
                      emitParentEvt('timeupdate');
                    }
                  }
                }
              }, true);
              video.addEventListener('loadeddata', function() { pulseClean(); kickInitialAutoplay(); }, true);
              video.addEventListener('canplay', kickInitialAutoplay, true);
              video.addEventListener('pause', pulseClean, true);
              video.addEventListener('ended', pulseClean, true);
              setTimeout(function() { window.__bapBoInitialAutoplayDone = true; }, 4500);
            }
          }

          sweepExplicit(document, video);
        } finally {
          isCleaning = false;
        }
      }

      function scheduleClean() {
        if (cleanTimer) return;
        cleanTimer = setTimeout(function() {
          cleanTimer = null;
          cleanEmbedDOM();
        }, 140);
      }

      cleanEmbedDOM();
      if (!window.__bapBoStripInstalled) {
        window.__bapBoStripInstalled = true;
        window.addEventListener('message', function(ev) {
          try {
            var data = (typeof ev.data === 'string') ? JSON.parse(ev.data) : ev.data;
            if (data && data.__bapBoDirectCmd) {
              var dv = document.querySelector('video');
              if (dv) {
                var cmd = data.__bapBoDirectCmd;
                if (cmd === 'prepareSwitch') {
                  window.__bapBoInitialAutoplayDone = false;
                  window.__bapBoFirstFrameSrc = '';
                } else if (cmd === 'play') {
                  if (dv.paused && !dv.ended) {
                    var dp = dv.play();
                    if (dp && typeof dp.catch === 'function') dp.catch(function() {});
                  }
                } else if (cmd === 'pause') {
                  if (!dv.paused) dv.pause();
                } else if (cmd === 'seek') {
                  var sec = Number(data.value || 0);
                  if (isFinite(sec) && sec >= 0 && dv.readyState >= 1) {
                    try { dv.currentTime = sec; } catch (err) {}
                  }
                } else if (cmd === 'mute') {
                  dv.muted = true;
                } else if (cmd === 'unmute') {
                  dv.muted = false;
                  dv.volume = 1.0;
                } else if (cmd === 'rate') {
                  var rt = Number(data.value || 1.0);
                  if (isFinite(rt) && rt > 0) dv.playbackRate = rt;
                }
              }
            }
            if (data && data.__bapBoKickVideo) {
              var v = document.querySelector('video');
              if (v && v.paused && !v.ended) {
                var kp = v.play();
                if (kp && typeof kp.catch === 'function') kp.catch(function() {});
              }
            }
            if (data && data.__bapBoCaptionCmd) {
              var root = document.documentElement;
              if (root) {
                root.setAttribute('data-bapbo-cc', data.enabled ? 'on' : 'off');
                if (typeof data.fontPx === 'number' && data.fontPx >= 10 && data.fontPx <= 32) {
                  root.style.setProperty('--bapbo-cc-font-size', String(data.fontPx) + 'px');
                }
                if (typeof data.bg === 'string' && data.bg) {
                  root.style.setProperty('--bapbo-cc-bg', data.bg);
                }
                if (typeof data.shadow === 'string' && data.shadow) {
                  root.style.setProperty('--bapbo-cc-shadow', data.shadow);
                }
                if (typeof data.bottom === 'string' && data.bottom) {
                  root.style.setProperty('--bapbo-cc-bottom', data.bottom);
                }
              }
            }
          } catch (e) {}
        });
        document.addEventListener('DOMContentLoaded', cleanEmbedDOM);
        window.addEventListener('load', cleanEmbedDOM);

        // Hydrate-only observer: automatically disconnects after 3.5s so caption updates NEVER burn CPU during 60fps playback!
        var startObserver = function() {
          var target = document.documentElement || document.body;
          if (!target || typeof MutationObserver !== 'function') return;
          var obs = new MutationObserver(function() {
            if (!isCleaning) scheduleClean();
          });
          obs.observe(target, { childList: true, subtree: true });
          setTimeout(function() {
            try { obs.disconnect(); } catch (e) {}
          }, 3500);
        };
        if (document.documentElement) {
          startObserver();
        } else {
          document.addEventListener('DOMContentLoaded', startObserver, { once: true });
        }

        setTimeout(cleanEmbedDOM, 150);
        setTimeout(cleanEmbedDOM, 650);
        setTimeout(cleanEmbedDOM, 1800);
      }
    })();
    """
}

// MARK: - WKWebView Delegates on PersistentYouTubePlayerEngine

extension PersistentYouTubePlayerEngine: WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let type = body["type"] as? String else { return }
        let mutedVal = (body["muted"] as? Bool) ?? false
        let durationVal = (body["duration"] as? Double) ?? 0
        let currentVal = (body["current"] as? Double) ?? 0
        let stateVal = (body["state"] as? Int) ?? -1
        let msgVideoId = (body["videoId"] as? String) ?? ""
        let msgSeq = (body["seq"] as? Int) ?? 0

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            // Ignore stale callbacks from an earlier play request or previous video!
            if type != "ready" && msgSeq > 0 && self.activePlaySeq > 0 && msgSeq != self.activePlaySeq {
                return
            }
            if !msgVideoId.isEmpty && !self.currentVideoID.isEmpty && msgVideoId != self.currentVideoID {
                return
            }

            switch type {
            case "ready":
                self.isPlayerReady = true
                if let pending = self.pendingPlayRequest, self.isPlaybackActive {
                    self.pendingPlayRequest = nil
                    self.play(videoId: pending.videoId, startSeconds: pending.startSeconds)
                }

            case "buffering":
                if self.isPlaybackActive {
                    self.scheduleDebouncedBufferingReveal()
                }

            case "playing":
                guard self.isPlaybackActive else {
                    self.pause()
                    return
                }
                self.isPlayerReady = true
                if !self.isPlaying { self.isPlaying = true }
                self.clearBufferingImmediately()
                if self.playbackError { self.playbackError = false }
                if self.isMuted != mutedVal { self.isMuted = mutedVal }
                if durationVal > 0 { self.timeline.duration = durationVal }
                self.loadingSafetyTask?.cancel()
                if self.isStartingPlayback {
                    withAnimation(.easeOut(duration: 0.08)) {
                        self.isStartingPlayback = false
                    }
                }

            case "paused":
                if self.isPlaying { self.isPlaying = false }
                self.clearBufferingImmediately()

            case "unmuted":
                if self.isMuted { self.isMuted = false }

            case "tick":
                guard self.isPlaybackActive else { return }
                // Only updates isolated `timeline` — zero re-renders of KidsPlayerOverlay!
                if durationVal > 0 && abs(self.timeline.duration - durationVal) >= 0.5 {
                    self.timeline.duration = durationVal
                }
                let inSeekGrace = Date().timeIntervalSinceReferenceDate < self.ignoreTicksUntil
                let timeAdvanced = (!inSeekGrace && self.lastAdvancedTime >= 0 && currentVal > self.lastAdvancedTime + 0.08)
                if currentVal >= 0 && !inSeekGrace {
                    self.lastAdvancedTime = currentVal
                    if abs(self.timeline.currentTime - currentVal) >= 0.15 {
                        self.timeline.currentTime = currentVal
                    }
                }
                if stateVal == 1 || timeAdvanced {
                    if !self.isPlaying { self.isPlaying = true }
                    self.clearBufferingImmediately()
                    if self.isStartingPlayback {
                        self.loadingSafetyTask?.cancel()
                        withAnimation(.easeOut(duration: 0.08)) {
                            self.isStartingPlayback = false
                        }
                    }
                } else if stateVal == 2 {
                    if self.isPlaying { self.isPlaying = false }
                    self.clearBufferingImmediately()
                } else if stateVal == 3 {
                    self.scheduleDebouncedBufferingReveal()
                }
                let intSec = Int(currentVal)
                if intSec > 0 && abs(intSec - self.lastSavedProgressSecond) >= 10 {
                    self.lastSavedProgressSecond = intSec
                    self.onSaveProgress?(self.currentVideoID, intSec)
                }

            case "qualityInfo":
                guard self.isPlaybackActive else { return }
                if let activeRaw = body["active"] as? String,
                   let parsedActive = VideoQualityOption.fromYouTubeCode(activeRaw) {
                    self.activePlaybackQuality = parsedActive
                }
                if let availArr = body["available"] as? [String] {
                    var seenQ = Set<VideoQualityOption>()
                    var mapped: [VideoQualityOption] = []
                    for code in availArr {
                        if let q = VideoQualityOption.fromYouTubeCode(code), q != .auto, seenQ.insert(q).inserted {
                            mapped.append(q)
                        }
                    }
                    self.availableQualities = mapped
                }

            case "captionInfo":
                guard self.isPlaybackActive else { return }
                if let rawList = body["tracks"] as? [[String: Any]] {
                    var seenCodes = Set<String>()
                    var parsedTracks: [CaptionTrackOption] = []
                    for item in rawList {
                        if let code = item["code"] as? String, !code.isEmpty, seenCodes.insert(code).inserted {
                            let name = (item["name"] as? String) ?? code
                            parsedTracks.append(CaptionTrackOption(languageCode: code, displayName: name))
                        }
                    }
                    self.availableCaptionTracks = parsedTracks
                }
                if let activeLang = body["activeLang"] as? String, !activeLang.isEmpty {
                    if self.activeCaptionLanguage.isEmpty {
                        self.activeCaptionLanguage = activeLang
                    }
                }

            case "ended":
                guard self.isPlaybackActive else { return }
                self.isPlaying = false
                self.isBuffering = false
                self.onVideoEnded?(self.currentVideoID)

            case "switchMismatch":
                guard self.isPlaybackActive, !self.didFallbackBootForCurrentSeq, !self.currentVideoID.isEmpty else { return }
                self.didFallbackBootForCurrentSeq = true
                self.bootEngine(videoId: self.currentVideoID, startSeconds: Int(self.timeline.currentTime), autoplay: true)

            case "error":
                guard self.isPlaybackActive else { return }
                self.isPlaying = false
                self.isBuffering = false
                self.isStartingPlayback = false
                self.playbackError = true

            default:
                break
            }
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.navigationType == .linkActivated {
            decisionHandler(.cancel)
            return
        }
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

        let isContainerRoot = scheme == "https" && host == Self.containerHost && (path.isEmpty || path == "/")
        let isAllowedEmbedHost = host == "www.youtube-nocookie.com"
            || host == "youtube-nocookie.com"
            || host == "www.youtube.com"
        let isEmbed = scheme == "https"
            && isAllowedEmbedHost
            && (path.hasPrefix("/embed/") || path.hasPrefix("/iframe_api"))

        decisionHandler((isContainerRoot || isEmbed) ? .allow : .cancel)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        return nil
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loadingSafetyTask?.cancel()
        clearBufferingImmediately()
        isEngineBooted = false
        isPlayerReady = false
        warmedSeedVideoID = ""
        isPlaying = false

        if isPlaybackActive && !currentVideoID.isEmpty {
            let resumeAt = Int(timeline.currentTime)
            if UIApplication.shared.applicationState == .active {
                activePlaySeq += 1
                didFallbackBootForCurrentSeq = false
                isStartingPlayback = true
                scheduleLoadingSafetyDismiss()
                bootEngine(videoId: currentVideoID, startSeconds: resumeAt, autoplay: true)
            } else {
                isStartingPlayback = false
            }
        }
    }
}

// MARK: - In-Bounds 320x180 Warmup Anchor (Keeps WKWebView Pre-Warmed Without WebKit Throttling)

struct PersistentPlayerWarmupAnchor: UIViewRepresentable {
    let seedVideoId: String?

    func makeUIView(context: Context) -> UIView {
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
        host.isUserInteractionEnabled = false
        host.backgroundColor = .clear
        PersistentYouTubePlayerEngine.shared.attachWarmupAnchor(host, seedVideoId: seedVideoId)
        return host
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        PersistentYouTubePlayerEngine.shared.warmUpIfNeeded(seedVideoId: seedVideoId)
    }
}

// MARK: - Persistent Player Viewport Slot (Zero-Redundant-Update Wrapper)

private struct PersistentYouTubePlayerViewport: UIViewRepresentable {
    let engine: PersistentYouTubePlayerEngine

    func makeUIView(context: Context) -> PlayerViewportContainerView {
        let container = PlayerViewportContainerView(frame: .zero)
        engine.attachViewport(container)
        return container
    }

    func updateUIView(_ uiView: PlayerViewportContainerView, context: Context) {
        engine.attachViewport(uiView)
    }

    static func dismantleUIView(_ uiView: PlayerViewportContainerView, coordinator: ()) {
        PersistentYouTubePlayerEngine.shared.detachViewportIfCurrent(uiView)
    }
}

// MARK: - Isolated Bottom Scrubber Bar (ONLY View Observing 500ms Timeline Ticks!)

private struct NativePlayerScrubberBar: View {
    @ObservedObject var timeline: PlayerTimelineState
    let accent: Color
    let language: AppLanguage
    let isLandscape: Bool
    let isMuted: Bool
    let captionsEnabled: Bool
    let qualityBadgeText: String
    let leadingPad: CGFloat
    let trailingPad: CGFloat
    let bottomPad: CGFloat
    @Binding var isScrubbing: Bool
    let onBeginScrub: () -> Void
    let onEndScrub: (Double) -> Void
    let onToggleMute: () -> Void
    let onOpenCaptions: () -> Void
    let onOpenQuality: () -> Void
    let onLockScreen: () -> Void
    let onToggleOrientation: () -> Void

    @State private var scrubPreviewTime: Double = 0

    var body: some View {
        let displayCurrent = isScrubbing ? scrubPreviewTime : timeline.currentTime
        let totalDur = max(timeline.duration, 1)
        let progress = min(1, max(0, displayCurrent / totalDur))

        VStack(spacing: 6) {
            GeometryReader { trackGeo in
                let tw = max(1, trackGeo.size.width)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.32))
                        .frame(height: isScrubbing ? 6 : 4)

                    Capsule()
                        .fill(accent)
                        .frame(width: max(4, tw * progress), height: isScrubbing ? 6 : 4)

                    Circle()
                        .fill(Color.white)
                        .frame(width: isScrubbing ? 16 : 12, height: isScrubbing ? 16 : 12)
                        .shadow(color: Color.black.opacity(0.45), radius: 3, y: 1)
                        .offset(x: min(max(0, tw * progress - (isScrubbing ? 8 : 6)), tw - (isScrubbing ? 16 : 12)))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isScrubbing {
                                isScrubbing = true
                                onBeginScrub()
                            }
                            let ratio = min(1, max(0, value.location.x / tw))
                            scrubPreviewTime = ratio * totalDur
                        }
                        .onEnded { value in
                            let ratio = min(1, max(0, value.location.x / tw))
                            let target = ratio * totalDur
                            isScrubbing = false
                            onEndScrub(target)
                        }
                )
            }
            .frame(height: 22)

            HStack(spacing: 2) {
                Text("\(Self.formatTime(displayCurrent)) / \(Self.formatTime(timeline.duration))")
                    .font(.system(.caption2, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.95))

                Spacer(minLength: 4)

                // Quality / Resolution Button (44pt min hit height)
                Button(action: onOpenQuality) {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 11, weight: .bold))
                        Text(qualityBadgeText)
                            .font(.system(.caption2, design: .rounded).weight(.heavy))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .frame(height: 34)
                    .background(Color.black.opacity(0.44))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.white.opacity(0.20), lineWidth: 0.8))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(language == .vi ? "Độ phân giải video: \(qualityBadgeText)" : "Video quality: \(qualityBadgeText)")

                // Captions / Subtitles Button (44x44pt hit target)
                Button(action: onOpenCaptions) {
                    Image(systemName: captionsEnabled ? "captions.bubble.fill" : "captions.bubble")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(captionsEnabled ? accent : .white.opacity(0.92))
                        .frame(width: 34, height: 34)
                        .background(captionsEnabled ? Color.white.opacity(0.18) : Color.black.opacity(0.36))
                        .overlay(Circle().stroke(captionsEnabled ? accent.opacity(0.75) : Color.white.opacity(0.18), lineWidth: 0.9))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(language == .vi ? (captionsEnabled ? "Chú thích đang bật" : "Chú thích video") : (captionsEnabled ? "Captions On" : "Captions"))

                // Child Touch Lock Button (44x44pt hit target)
                Button(action: onLockScreen) {
                    Image(systemName: "lock.open.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 34, height: 34)
                        .background(Color.black.opacity(0.36))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(language == .vi ? "Khóa cảm ứng màn hình" : "Lock Screen Touch")

                // Mute / Unmute Button (44x44pt hit target)
                Button(action: onToggleMute) {
                    Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(isMuted ? accent : .white)
                        .frame(width: 34, height: 34)
                        .background(Color.black.opacity(0.36))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(language == .vi ? (isMuted ? "Bật tiếng" : "Tắt tiếng") : (isMuted ? "Unmute" : "Mute"))

                // Portrait <-> Landscape Fullscreen Button (44x44pt hit target)
                Button(action: onToggleOrientation) {
                    Image(systemName: isLandscape ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.black.opacity(0.44))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(language == .vi ? (isLandscape ? "Thu nhỏ toàn màn hình" : "Xem toàn màn hình") : (isLandscape ? "Exit Fullscreen" : "Enter Fullscreen"))
            }
        }
        .padding(.leading, leadingPad)
        .padding(.trailing, trailingPad)
        .padding(.bottom, bottomPad)
        .onDisappear {
            if isScrubbing { isScrubbing = false }
        }
    }

    private static func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds > 0 else { return "0:00" }
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Seamless Adaptive Player + YouTube-Style Swipe-Down Floating Bottom-Right Mini-Player

struct KidsPlayerOverlay: View {
    let video: ManagedVideo
    @ObservedObject var store: KidsTubeStore
    let containerSize: CGSize
    let safeAreaInsets: EdgeInsets
    let bottomDockVisible: Bool
    let isPad: Bool

    @ObservedObject private var engine = PersistentYouTubePlayerEngine.shared
    @Environment(\.colorScheme) private var colorScheme

    @State private var cachedRelatedVideos: [ManagedVideo] = []
    @State private var showControls = false
    @State private var hudButtonsInteractive = true
    @State private var hudInteractiveTask: Task<Void, Never>? = nil
    @State private var isExpandedFullscreen = false
    @State private var showUpNextDrawer = false
    @State private var drawerDragOffset: CGFloat = 0
    @State private var isScrubbing = false
    @State private var skipFeedbackText: String? = nil
    @State private var skipFeedbackIsRight = true
    @State private var skipAccumulatedSeconds: Int = 0
    @State private var lastTapTimestamp: TimeInterval = 0
    @State private var lastTapZone: Int = -1
    @State private var hudVisibleBeforeTap: Bool = false
    @State private var controlsAutoHideTask: Task<Void, Never>? = nil
    @State private var skipFeedbackTask: Task<Void, Never>? = nil
    @State private var orientationResetTask: Task<Void, Never>? = nil

    // Interactive Swipe-Down to Minimize & Mini-Player Drag State
    @State private var minimizeDragY: CGFloat = 0
    @State private var miniPlayerDrag: CGSize = .zero

    // Video Settings (Resolution + Captions) Panel & Tap Confirmation Feedback
    @State private var showSettingsPanel = false
    @State private var isScreenLocked = false
    @State private var showUnlockHint = false
    @State private var isPressingUnlock = false
    @State private var unlockHintTask: Task<Void, Never>? = nil
    @State private var activeSettingsTab: PlayerSettingsTab = .quality
    @State private var openingRelatedId: String? = nil
    @State private var quickStatusPill: String? = nil
    @State private var quickStatusTask: Task<Void, Never>? = nil

    private var accent: Color { store.festiveTheme.readableAccentColor(for: colorScheme) }

    var body: some View {
        let safeW = max(1, containerSize.width)
        let safeH = max(1, containerSize.height)
        let isLandscape = safeW > safeH
        let isDevicePad = isPad || UIDevice.current.userInterfaceIdiom == .pad
        // On iPad, fullscreen is explicitly user-controlled (never broken by iPadOS ignoring programmatic rotation!).
        // On iPhone, physical landscape rotation OR tapping fullscreen button enters edge-to-edge fullscreen.
        let isFullscreen = isDevicePad ? isExpandedFullscreen : (isLandscape || isExpandedFullscreen)
        let isPadLandscapeTheater = isDevicePad && isLandscape && !isFullscreen
        let isMinimized = store.isPlayerMinimized
        let topBarHeight: CGFloat = 52
        let portraitPlayerHeight = max(1, safeW * 9.0 / 16.0)
        let fullScreenWidth = max(1, safeW + safeAreaInsets.leading + safeAreaInsets.trailing)
        let fullScreenHeight = max(1, safeH + safeAreaInsets.top + safeAreaInsets.bottom)
        // ZStack uses .topLeading (origin at safeAreaInsets.leading), so -safeAreaInsets.leading aligns flush to physical x = 0!
        let landscapeHorizontalOffset = -safeAreaInsets.leading

        // iPad Landscape Theater Geometry (Left: 16:9 Player + Metadata, Right: Scrollable Related Rail)
        let padSidePad: CGFloat = 14
        let padColGap: CGFloat = 14
        let padRightRailW: CGFloat = min(350, max(280, safeW * 0.33))
        let padLeftColW: CGFloat = max(300, safeW - padRightRailW - padSidePad * 2 - padColGap)
        let padMaxVideoH: CGFloat = max(180, safeH - topBarHeight - 112)
        let padVideoW: CGFloat = min(padLeftColW, padMaxVideoH * 16.0 / 9.0)
        let padVideoH: CGFloat = max(1, padVideoW * 9.0 / 16.0)
        let padVideoX: CGFloat = padSidePad + max(0, (padLeftColW - padVideoW) / 2.0)

        // Floating Mini-Player Geometry (16:9 Docked Bottom-Right Like YouTube!)
        let miniW: CGFloat = isDevicePad ? 268 : min(180, safeW * 0.46)
        let miniH: CGFloat = miniW * 9.0 / 16.0
        let miniMarginRight: CGFloat = isDevicePad ? 18 : 12
        let miniMarginBottom: CGFloat = bottomDockVisible ? 78 : (isDevicePad ? 20 : 16)
        let miniX: CGFloat = safeW - miniW - miniMarginRight
        let miniY: CGFloat = max(topBarHeight, safeH - miniH - miniMarginBottom)

        // Smooth live drag interpolation when swiping video down (BOTH in Normal Mode AND in Fullscreen!)
        let dragProgress: CGFloat = (!isMinimized)
            ? min(1, max(0, minimizeDragY / (isFullscreen ? 220.0 : 260.0)))
            : 0

        let normalBaseWidth: CGFloat = isPadLandscapeTheater ? padVideoW : safeW
        let normalBaseX: CGFloat = isPadLandscapeTheater ? padVideoX : 0

        let activeWidth: CGFloat = {
            if isMinimized { return miniW }
            if isFullscreen {
                return fullScreenWidth * (1.0 - dragProgress * 0.22)
            }
            return normalBaseWidth - (normalBaseWidth - miniW) * dragProgress * 0.42
        }()

        let activeHeight: CGFloat = {
            if isMinimized { return miniH }
            if isFullscreen {
                return fullScreenHeight * (1.0 - dragProgress * 0.22)
            }
            return activeWidth * 9.0 / 16.0
        }()

        let activeOffsetX: CGFloat = {
            if isMinimized { return miniX + miniPlayerDrag.width }
            if isFullscreen {
                return landscapeHorizontalOffset + (fullScreenWidth - activeWidth) * 0.5
            }
            return normalBaseX + (safeW - activeWidth - normalBaseX) * dragProgress
        }()

        let activeOffsetY: CGFloat = {
            if isMinimized { return miniY + miniPlayerDrag.height }
            if isFullscreen {
                return -safeAreaInsets.top + minimizeDragY * 0.55
            }
            return topBarHeight + minimizeDragY
        }()

        let activeCornerRadius: CGFloat = {
            if isMinimized { return 14 }
            if isFullscreen { return dragProgress * 18 }
            if isPadLandscapeTheater { return 14 }
            return dragProgress * 14
        }()

        let expandedChromeOpacity: Double = isMinimized ? 0 : Double(max(0, 1.0 - dragProgress * (isFullscreen ? 0.55 : 1.45)))
        let activeRelated = cachedRelatedVideos.filter { $0.id != video.id }
        let hudVisible = !isMinimized && !isScreenLocked && (showControls || (!engine.isPlaying && !engine.isStartingPlayback && !engine.isBuffering))

        ZStack(alignment: .topLeading) {
            // 1. Background & Detail Chrome — NOT mounted when minimized so entire screen behind mini-player is 100% interactive!
            if !isMinimized {
                Color.black
                    .frame(width: fullScreenWidth, height: fullScreenHeight)
                    .offset(x: -safeAreaInsets.leading, y: -safeAreaInsets.top)
                    .opacity(expandedChromeOpacity)
                    .allowsHitTesting(dragProgress < 0.5)

                if !isFullscreen {
                    portraitTopBar
                        .frame(width: safeW, height: topBarHeight)
                        .opacity(expandedChromeOpacity)

                    if isPadLandscapeTheater {
                        // Native iPad Landscape Theater Split: Metadata below left video + Scrollable Related Videos on right!
                        padTheaterMetadata(width: padLeftColW)
                            .frame(width: padLeftColW, height: max(1, safeH - topBarHeight - padVideoH - 10), alignment: .topLeading)
                            .offset(x: padSidePad, y: topBarHeight + padVideoH + 10)
                            .opacity(expandedChromeOpacity)

                        padTheaterRelatedRail(related: activeRelated)
                            .frame(width: padRightRailW, height: max(1, safeH - topBarHeight), alignment: .top)
                            .clipped()
                            .offset(x: padSidePad + padLeftColW + padColGap, y: topBarHeight)
                            .opacity(expandedChromeOpacity)
                    } else {
                        let bodyTop = topBarHeight + portraitPlayerHeight
                        portraitBody(related: activeRelated)
                            .frame(width: safeW, height: max(1, safeH - bodyTop), alignment: .top)
                            .clipped()
                            .offset(y: bodyTop)
                            .opacity(expandedChromeOpacity)
                    }
                }
            }

            // 2. SINGLE PERSISTENT PLAYER VIEWPORT — Smoothly Morphs Between Fullscreen, iPad Theater, Portrait & Bottom-Right Mini-Player!
            ZStack {
                PersistentYouTubePlayerViewport(engine: engine)

                if isMinimized {
                    // Compact YouTube-Style Mini-Player Overlay (Tap/Swipe-Up = Expand, Play/Pause, Close ✕, Swipe Down/Right = Close)
                    miniPlayerOverlay
                } else {
                    // Zero-Delay Gesture Layer (0ms Instant Single-Tap HUD + Reliable Double-Tap & Cumulative Multi-Tap Seek -10s / Play / +10s)
                    HStack(spacing: 0) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                handleViewportTap(zone: 0)
                            }

                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                handleViewportTap(zone: 1)
                            }

                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                handleViewportTap(zone: 2)
                            }
                    }

                    // 100% Opaque Thumbnail Cover While Starting (Zero Ghosting / Zero Double-Exposure Bleed-Through!)
                    if engine.isStartingPlayback {
                        ZStack {
                            Color.black
                            SafeThumbnailView(urls: video.thumbnailCandidateURLs, maxPixelSize: 1080)
                                .id(video.id)
                                .opacity(0.92)
                            Color.black.opacity(0.28)
                            ThemedLoadingIndicator(
                                theme: store.festiveTheme,
                                size: 42,
                                showBackdrop: true,
                                label: store.language == .vi ? "Đang phát..." : "Starting..."
                            )
                        }
                        .clipped()
                        .allowsHitTesting(false)
                        .transition(.opacity)
                    } else if engine.isBuffering && !engine.playbackError {
                        ThemedLoadingIndicator(
                            theme: store.festiveTheme,
                            size: 40,
                            showBackdrop: true
                        )
                        .allowsHitTesting(false)
                    }

                    // Double-Tap -10s / +10s Visual Feedback Pill
                    if let feedback = skipFeedbackText {
                        HStack {
                            if skipFeedbackIsRight { Spacer() }
                            HStack(spacing: 5) {
                                Image(systemName: skipFeedbackIsRight ? "goforward.10" : "gobackward.10")
                                    .font(.system(size: 15, weight: .bold))
                                Text(feedback)
                                    .font(.system(.caption, design: .rounded).weight(.heavy))
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Color.black.opacity(0.68))
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                            .padding(.horizontal, 28)
                            if !skipFeedbackIsRight { Spacer() }
                        }
                        .allowsHitTesting(false)
                        .transition(.scale.combined(with: .opacity))
                    }

                    // Brief Confirmation Pill When Changing Resolution or Captions
                    if let pill = quickStatusPill {
                        VStack {
                            Text(pill)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Color.black.opacity(0.76))
                                .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 0.8))
                                .clipShape(Capsule())
                                .padding(.top, 12)
                            Spacer()
                        }
                        .allowsHitTesting(false)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    // Friendly Playback Error Recovery Overlay
                    if engine.playbackError {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(.white)
                            Text(store.language == .vi ? "Không tải được video này" : "Couldn't load this video")
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                .foregroundStyle(.white)
                            HStack(spacing: 10) {
                                Button {
                                    HapticFeedback.impactLight()
                                    engine.retryCurrentVideo()
                                } label: {
                                    Text(store.language == .vi ? "Thử lại" : "Retry")
                                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                                        .padding(.horizontal, 18)
                                        .frame(minHeight: 44)
                                        .background(accent)
                                        .foregroundStyle(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())

                                if !activeRelated.isEmpty {
                                    Button {
                                        HapticFeedback.selectionChanged()
                                        playNextRelated()
                                    } label: {
                                        Text(store.language == .vi ? "Video tiếp theo" : "Next Video")
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                                            .padding(.horizontal, 16)
                                            .frame(minHeight: 44)
                                            .background(Color.white.opacity(0.20))
                                            .foregroundStyle(.white)
                                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(TactileControlButtonStyle())
                                }
                            }
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.75))
                    }

                    // Symmetrical Native SwiftUI Video Controls HUD
                    if hudVisible && !engine.isStartingPlayback && !engine.playbackError && !showUpNextDrawer && !showSettingsPanel && minimizeDragY < 8 {
                        nativePlayerControlsHUD(
                            isFullscreen: isFullscreen,
                            isDevicePad: isDevicePad,
                            hasNext: !activeRelated.isEmpty,
                            onNext: { playNextRelated() },
                            insets: safeAreaInsets
                        )
                        .transition(.opacity)
                    }
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 16)
                    .onChanged { value in
                        guard !isMinimized, !isScrubbing, !showSettingsPanel, !isScreenLocked, !showUpNextDrawer else { return }
                        if value.translation.height > 0 && abs(value.translation.height) > abs(value.translation.width) * 1.15 {
                            minimizeDragY = min(value.translation.height, safeH * 0.55)
                        }
                    }
                    .onEnded { value in
                        guard !isMinimized, !isScrubbing, !showSettingsPanel, !isScreenLocked else { return }
                        if isFullscreen {
                            let isVertical = abs(value.translation.height) > abs(value.translation.width) * 1.15
                            if showUpNextDrawer {
                                if isVertical && value.translation.height > 32 {
                                    closeLandscapeDrawer()
                                }
                            } else if isVertical && value.translation.height < -32 && !activeRelated.isEmpty {
                                minimizeDragY = 0
                                openLandscapeDrawer()
                            } else if minimizeDragY > 180 || value.predictedEndTranslation.height > 420 {
                                // Deep fast swipe down in fullscreen -> minimize directly to corner mini-player!
                                minimizeToCorner()
                            } else if minimizeDragY > 56 || value.predictedEndTranslation.height > 140 {
                                // Standard swipe down in fullscreen -> exit fullscreen cleanly back to normal/theater view!
                                exitFullscreen(isDevicePad: isDevicePad)
                            } else if minimizeDragY > 0 {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                    minimizeDragY = 0
                                }
                            }
                        } else {
                            if minimizeDragY > 72 || value.predictedEndTranslation.height > 160 {
                                minimizeToCorner()
                            } else if minimizeDragY > 0 {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                    minimizeDragY = 0
                                }
                            }
                        }
                    }
            )
            .frame(width: activeWidth, height: activeHeight)
            .clipShape(RoundedRectangle(cornerRadius: activeCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: activeCornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: store.festiveTheme.cardBorderColors(for: colorScheme),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isMinimized ? 2.0 : 0
                    )
            )
            .shadow(color: Color.black.opacity(isMinimized ? 0.42 : 0), radius: 14, y: 6)
            .offset(x: activeOffsetX, y: activeOffsetY)
            .zIndex(2)

            // 3. Fullscreen Top Bar + Swipe-Up Related Videos Drawer (Works in BOTH iPhone Landscape & iPad Fullscreen!)
            if !isMinimized && isFullscreen {
                landscapeFullscreenOverlay(
                    related: activeRelated,
                    showTopBar: (hudVisible || showUpNextDrawer) && !showSettingsPanel && minimizeDragY < 8
                )
                .frame(width: safeW, height: safeH)
                .zIndex(5)
            }

            // 4. Native Video Quality & Captions Settings Overlay (Works Smoothly in Portrait, Theater & Fullscreen!)
            if !isMinimized && showSettingsPanel && !isScreenLocked {
                playerSettingsOverlay(isLandscape: isFullscreen || isLandscape, safeW: safeW, safeH: safeH)
                    .frame(width: safeW, height: safeH)
                    .zIndex(8)
                    .transition(.opacity)
            }

            // 5. Child Touch Lock Shield (Blocks All Accidental Taps/Swipes; Long-Press 1.8s to Unlock!)
            if !isMinimized && isScreenLocked {
                ZStack(alignment: .topTrailing) {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            revealUnlockHint()
                        }

                    if showUnlockHint {
                        HStack(spacing: 6) {
                            Image(systemName: isPressingUnlock ? "lock.open.fill" : "lock.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(accent)
                            Text(
                                isPressingUnlock
                                    ? (store.language == .vi ? "Đang mở khóa..." : "Unlocking...")
                                    : (store.language == .vi ? "Giữ 2 giây để mở khóa" : "Hold 2s to unlock")
                            )
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(Color.black.opacity(isPressingUnlock ? 0.88 : 0.76))
                        .overlay(Capsule().stroke(accent.opacity(isPressingUnlock ? 1.0 : 0.8), lineWidth: isPressingUnlock ? 1.8 : 1.2))
                        .clipShape(Capsule())
                        .scaleEffect(isPressingUnlock ? 1.05 : 1.0)
                        .animation(.easeOut(duration: 0.16), value: isPressingUnlock)
                        .padding(.top, isFullscreen ? 10 : 6)
                        .padding(.trailing, 14)
                        .onLongPressGesture(
                            minimumDuration: 1.8,
                            pressing: { pressing in
                                isPressingUnlock = pressing
                                if pressing {
                                    // Keep unlock pill alive while parent is actively holding!
                                    unlockHintTask?.cancel()
                                } else if isScreenLocked && showUnlockHint {
                                    revealUnlockHint()
                                }
                            },
                            perform: {
                                HapticFeedback.impactLight()
                                unlockHintTask?.cancel()
                                isPressingUnlock = false
                                withAnimation(.easeOut(duration: 0.20)) {
                                    isScreenLocked = false
                                    showUnlockHint = false
                                }
                                showQuickStatus(store.language == .vi ? "Đã mở khóa màn hình" : "Screen unlocked")
                            }
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    }
                }
                .frame(width: safeW, height: safeH)
                .zIndex(9)
            }
        }
        .frame(width: safeW, height: safeH, alignment: .topLeading)
        .onAppear {
            let current = store.activeVideo ?? video
            openingRelatedId = nil
            isExpandedFullscreen = (!isDevicePad && isLandscape)
            refreshRelatedVideos(for: current)
            wireEngineCallbacks()
            startPlayback(for: current)
        }
        .onChange(of: video.id) { newVideoId in
            let current = (store.activeVideo?.id == newVideoId ? store.activeVideo : nil)
                ?? store.approvedVideosById[newVideoId]
                ?? video
            openingRelatedId = nil
            minimizeDragY = 0
            showSettingsPanel = false
            refreshRelatedVideos(for: current)
            wireEngineCallbacks()
            startPlayback(for: current)
        }
        .onChange(of: isLandscape) { landscapeNow in
            if !isDevicePad {
                isExpandedFullscreen = landscapeNow
            }
            if !landscapeNow && !isExpandedFullscreen {
                showUpNextDrawer = false
                drawerDragOffset = 0
            }
        }
        .onDisappear {
            controlsAutoHideTask?.cancel()
            hudInteractiveTask?.cancel()
            skipFeedbackTask?.cancel()
            orientationResetTask?.cancel()
            quickStatusTask?.cancel()
            unlockHintTask?.cancel()
            isScrubbing = false
            showSettingsPanel = false
            isScreenLocked = false
            showUnlockHint = false
            isPressingUnlock = false
            isExpandedFullscreen = false
            if store.activeVideo == nil {
                engine.onSaveProgress = nil
                engine.onVideoEnded = nil
            }
        }
    }

    // MARK: - Floating Bottom-Right Mini-Player Controls (YouTube-Style PiP)

    private var miniPlayerOverlay: some View {
        ZStack {
            // Subtle bottom gradient for crisp controls legibility + tap to expand
            LinearGradient(
                colors: [Color.black.opacity(0.28), Color.clear, Color.black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            .contentShape(Rectangle())
            .onTapGesture {
                expandFromMiniPlayer()
            }

            VStack(spacing: 0) {
                HStack {
                    // Expand Button (44x44pt hit target)
                    Button {
                        expandFromMiniPlayer()
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Color.black.opacity(0.58))
                            .clipShape(Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Mở rộng trình phát" : "Expand Player")

                    Spacer()

                    // Close Mini-Player Button (44x44pt hit target)
                    Button {
                        HapticFeedback.impactLight()
                        miniPlayerDrag = .zero
                        store.closePlayer()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Color.black.opacity(0.64))
                            .clipShape(Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Đóng trình phát" : "Close Player")
                }

                Spacer(minLength: 0)

                HStack(spacing: 2) {
                    // Play / Pause Directly on Mini-Player (44x44pt hit target)
                    Button {
                        HapticFeedback.impactLight()
                        engine.togglePlayPause()
                    } label: {
                        Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 13, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.black.opacity(0.64))
                            .clipShape(Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(engine.isPlaying ? (store.language == .vi ? "Tạm dừng" : "Pause") : (store.language == .vi ? "Phát tiếp" : "Play"))

                    Text(video.title)
                        .font(.system(.caption2, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.trailing, 8)

                    Spacer(minLength: 0)
                }
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    miniPlayerDrag = value.translation
                }
                .onEnded { value in
                    if value.translation.height < -42 || value.predictedEndTranslation.height < -110 {
                        // Swipe UP -> Expand back to full player!
                        expandFromMiniPlayer()
                    } else if value.translation.width > 60 || value.translation.height > 60 || value.predictedEndTranslation.width > 130 {
                        // Swipe RIGHT or DOWN -> Dismiss & stop video!
                        HapticFeedback.impactLight()
                        miniPlayerDrag = .zero
                        store.closePlayer()
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            miniPlayerDrag = .zero
                        }
                    }
                }
        )
    }

    // MARK: - Perfectly Symmetrical Native SwiftUI Controls HUD (Dead-Center Play/Pause!)

    private func nativePlayerControlsHUD(
        isFullscreen: Bool,
        isDevicePad: Bool,
        hasNext: Bool,
        onNext: @escaping () -> Void,
        insets: EdgeInsets
    ) -> some View {
        let isLandscape = isFullscreen
        let leadingPad: CGFloat = isFullscreen ? max(20, insets.leading + 12) : 14
        let trailingPad: CGFloat = isFullscreen ? max(20, insets.trailing + 12) : 14
        let bottomPad: CGFloat = isFullscreen ? max(16, insets.bottom + 8) : 10
        let sideBtnSize: CGFloat = (isFullscreen || isDevicePad) ? 40 : 34
        let skipBtnSize: CGFloat = (isFullscreen || isDevicePad) ? 46 : 40
        let playBtnSize: CGFloat = (isFullscreen || isDevicePad) ? 62 : 54

        return ZStack {
            // Non-blocking dimmed backdrop: taps on empty space pass cleanly to the 3-zone double-tap/seek gesture layer underneath!
            LinearGradient(
                colors: [Color.black.opacity(0.36), Color.black.opacity(0.24), Color.black.opacity(0.68)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            // Strictly Symmetrical 5-Slot Row: [Restart] [-10s] [Play/Pause] [+10s] [Next]
            // Guarantees Play/Pause is mathematically centered at 50% horizontal width with >=44pt hit targets!
            HStack(spacing: (isFullscreen || isDevicePad) ? 18 : 8) {
                Button {
                    HapticFeedback.selectionChanged()
                    engine.restartVideo()
                    scheduleAutoHideControls()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: isLandscape ? 15 : 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: sideBtnSize, height: sideBtnSize)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Phát lại từ đầu" : "Restart Video")

                Button {
                    triggerSkip(seconds: -10, isRight: false)
                    scheduleAutoHideControls()
                } label: {
                    Image(systemName: "gobackward.10")
                        .font(.system(size: isLandscape ? 21 : 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: skipBtnSize, height: skipBtnSize)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Circle())
                        .frame(width: max(44, skipBtnSize), height: max(44, skipBtnSize))
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Tua lùi 10 giây" : "Rewind 10 seconds")

                Button {
                    HapticFeedback.impactLight()
                    let willPlay = !engine.isPlaying
                    engine.togglePlayPause()
                    if willPlay {
                        scheduleAutoHideControls()
                    } else {
                        controlsAutoHideTask?.cancel()
                    }
                } label: {
                    Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: isLandscape ? 27 : 23, weight: .black))
                        .foregroundStyle(.white)
                        .offset(x: engine.isPlaying ? 0 : 2)
                        .frame(width: playBtnSize, height: playBtnSize)
                        .background(Color.black.opacity(0.56))
                        .overlay(Circle().stroke(Color.white.opacity(0.38), lineWidth: 1.2))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(engine.isPlaying ? (store.language == .vi ? "Tạm dừng" : "Pause") : (store.language == .vi ? "Phát" : "Play"))

                Button {
                    triggerSkip(seconds: 10, isRight: true)
                    scheduleAutoHideControls()
                } label: {
                    Image(systemName: "goforward.10")
                        .font(.system(size: isLandscape ? 21 : 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: skipBtnSize, height: skipBtnSize)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Circle())
                        .frame(width: max(44, skipBtnSize), height: max(44, skipBtnSize))
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Tua tới 10 giây" : "Forward 10 seconds")

                if hasNext {
                    Button {
                        HapticFeedback.selectionChanged()
                        onNext()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: isLandscape ? 15 : 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: sideBtnSize, height: sideBtnSize)
                            .background(Color.black.opacity(0.45))
                            .clipShape(Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Video tiếp theo" : "Next Video")
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }
            }
            .allowsHitTesting(hudButtonsInteractive)

            // Isolated Bottom Scrubber Bar (ONLY this subview re-renders on 500ms ticks!)
            VStack {
                Spacer()
                NativePlayerScrubberBar(
                    timeline: engine.timeline,
                    accent: accent,
                    language: store.language,
                    isLandscape: isLandscape,
                    isMuted: engine.isMuted,
                    captionsEnabled: engine.captionsEnabled,
                    qualityBadgeText: engine.selectedQuality == .auto
                        ? (engine.activePlaybackQuality == .auto ? "Auto" : engine.activePlaybackQuality.shortBadge)
                        : engine.selectedQuality.shortBadge,
                    leadingPad: leadingPad,
                    trailingPad: trailingPad,
                    bottomPad: bottomPad,
                    isScrubbing: $isScrubbing,
                    onBeginScrub: {
                        controlsAutoHideTask?.cancel()
                    },
                    onEndScrub: { target in
                        engine.seek(to: target)
                        scheduleAutoHideControls()
                    },
                    onToggleMute: {
                        HapticFeedback.selectionChanged()
                        engine.toggleMute()
                        scheduleAutoHideControls()
                    },
                    onOpenCaptions: {
                        openSettingsPanel(tab: .captions)
                    },
                    onOpenQuality: {
                        openSettingsPanel(tab: .quality)
                    },
                    onLockScreen: {
                        HapticFeedback.impactLight()
                        controlsAutoHideTask?.cancel()
                        withAnimation(.easeOut(duration: 0.2)) {
                            showControls = false
                            showSettingsPanel = false
                            showUpNextDrawer = false
                            isScreenLocked = true
                        }
                        revealUnlockHint()
                    },
                    onToggleOrientation: {
                        HapticFeedback.selectionChanged()
                        toggleFullscreen(currentlyFullscreen: isFullscreen, isDevicePad: isDevicePad)
                        scheduleAutoHideControls()
                    }
                )
            }
        }
    }

    // MARK: - Portrait Chrome & Vertical Related List

    private var portraitTopBar: some View {
        HStack(spacing: 4) {
            // Minimize to Corner Mini-Player Button (44x44pt hit target)
            Button {
                minimizeToCorner()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.14))
                    .clipShape(Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TactileControlButtonStyle())
            .accessibilityLabel(store.language == .vi ? "Thu nhỏ trình phát" : "Minimize Player")

            // Close Player Completely (44pt height hit target)
            Button {
                store.closePlayer()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                    Text(store.language == .vi ? "Quay lại" : "Back")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(Color.white.opacity(0.14))
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(TactileControlButtonStyle())

            Spacer()

            if engine.isMuted {
                unmutePillButton
            }

            HStack(spacing: 5) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 11))
                Text("\(max(0, store.remainingSecondsToday / 60))p")
                    .font(.system(.caption, design: .rounded).weight(.bold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.12))
            .foregroundStyle(.white.opacity(0.9))
            .clipShape(Capsule())

            Button {
                HapticFeedback.selectionChanged()
                store.toggleFavorite(video)
            } label: {
                Image(systemName: store.isFavorite(video.id) ? "heart.fill" : "heart")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(store.isFavorite(video.id) ? accent : .white)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.14))
                    .clipShape(Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TactileControlButtonStyle())
            .accessibilityLabel(store.isFavorite(video.id) ? (store.language == .vi ? "Bỏ yêu thích" : "Remove Favorite") : (store.language == .vi ? "Yêu thích video" : "Favorite Video"))
        }
        .padding(.horizontal, 10)
    }

    private var unmutePillButton: some View {
        Button {
            HapticFeedback.selectionChanged()
            engine.unmute()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 12, weight: .bold))
                Text(store.language == .vi ? "Bật tiếng" : "Unmute")
                    .font(.system(.caption, design: .rounded).weight(.bold))
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(accent)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileControlButtonStyle())
        .accessibilityLabel(store.language == .vi ? "Bật tiếng video" : "Unmute Video")
    }

    private func portraitBody(related: [ManagedVideo]) -> some View {
        ScrollViewReader { scrollProxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(video.title)
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)

                        HStack(spacing: 8) {
                            Text(video.channelName)
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .foregroundStyle(.white.opacity(0.85))
                                .lineLimit(1)
                            Image(systemName: video.primaryCategory.iconName)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(5)
                                .background(video.primaryCategory.accentColor.opacity(0.45))
                                .clipShape(Circle())

                            Spacer(minLength: 4)

                            // Quick Resolution & Captions Action Buttons (Consistent Native Rounded-Rects)
                            Button {
                                openSettingsPanel(tab: .quality)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "slider.horizontal.3")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(engine.selectedQuality == .auto
                                         ? (engine.activePlaybackQuality == .auto ? "Auto" : engine.activePlaybackQuality.shortBadge)
                                         : engine.selectedQuality.shortBadge)
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                }
                                .padding(.horizontal, 10)
                                .frame(minHeight: 34)
                                .background(Color.white.opacity(0.14))
                                .foregroundStyle(.white.opacity(0.94))
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(store.language == .vi ? "Chọn độ phân giải video" : "Video Quality")

                            Button {
                                openSettingsPanel(tab: .captions)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: engine.captionsEnabled ? "captions.bubble.fill" : "captions.bubble")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(store.language == .vi ? "Chú thích" : "CC")
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                }
                                .padding(.horizontal, 10)
                                .frame(minHeight: 34)
                                .background(engine.captionsEnabled ? accent.opacity(0.28) : Color.white.opacity(0.14))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(engine.captionsEnabled ? accent : Color.clear, lineWidth: 1))
                                .foregroundStyle(.white.opacity(0.94))
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(store.language == .vi ? "Cài đặt chú thích video" : "Caption Settings")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .id("portraitPlayerTop")

                    if !related.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "rectangle.stack.fill")
                                .font(.caption)
                                .foregroundStyle(accent)
                            Text(store.language == .vi ? "Video liên quan" : "Related Videos")
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                .foregroundStyle(.white.opacity(0.92))
                        }
                        .padding(.horizontal, 16)

                        LazyVStack(spacing: 10) {
                            ForEach(related) { nextVid in
                                let isOpening = (openingRelatedId == nextVid.id)
                                Button {
                                    if nextVid.id == store.activeVideo?.id {
                                        openingRelatedId = nil
                                        engine.play(videoId: nextVid.id, startSeconds: 0)
                                    } else {
                                        openingRelatedId = nextVid.id
                                        store.playVideo(nextVid)
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Color(uiColor: .secondarySystemFill)
                                            .frame(width: 144, height: 81)
                                            .overlay(SafeThumbnailView(urls: nextVid.thumbnailCandidateURLs, maxPixelSize: 640))
                                            .clipped()
                                            .overlay(
                                                Group {
                                                    if isOpening {
                                                        ZStack {
                                                            Color.black.opacity(0.52)
                                                            ThemedLoadingIndicator(theme: store.festiveTheme, size: 28)
                                                        }
                                                    } else if !nextVid.durationText.isEmpty {
                                                        Text(nextVid.isShortVideo ? "SHORTS" : nextVid.durationText)
                                                            .font(.system(.caption2, design: .rounded).weight(.bold))
                                                            .padding(.horizontal, 6)
                                                            .padding(.vertical, 2)
                                                            .background(nextVid.isShortVideo ? accent : Color.black.opacity(0.78))
                                                            .foregroundStyle(.white)
                                                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                                            .padding(5)
                                                    }
                                                },
                                                alignment: isOpening ? .center : .bottomTrailing
                                            )
                                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(nextVid.title)
                                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                                .foregroundStyle(isOpening ? accent : .white)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)

                                            HStack(spacing: 5) {
                                                Text(isOpening ? (store.language == .vi ? "Đang mở video..." : "Opening...") : nextVid.channelName)
                                                    .font(.system(.caption, design: .rounded).weight(isOpening ? .bold : .regular))
                                                    .foregroundStyle(isOpening ? accent : .white.opacity(0.68))
                                                    .lineLimit(1)
                                                if !isOpening {
                                                    Image(systemName: nextVid.primaryCategory.iconName)
                                                        .font(.system(size: 9))
                                                        .foregroundStyle(nextVid.primaryCategory.accentColor)
                                                }
                                            }
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(isOpening ? accent.opacity(0.18) : Color.white.opacity(0.04))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(isOpening ? accent.opacity(0.75) : Color.clear, lineWidth: 1.2)
                                    )
                                    .padding(.horizontal, 10)
                                }
                                .buttonStyle(TactileVideoButtonStyle(cornerRadius: 14))
                            }
                        }
                        .padding(.bottom, 28)
                    }
                }
            }
            .onChange(of: video.id) { _ in
                openingRelatedId = nil
                withAnimation(.easeOut(duration: 0.22)) {
                    scrollProxy.scrollTo("portraitPlayerTop", anchor: .top)
                }
            }
        }
    }

    // MARK: - iPad Landscape Theater Metadata & Related Videos Rail

    private func padTheaterMetadata(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(video.title)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(2)

            HStack(spacing: 8) {
                Text(video.channelName)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                Image(systemName: video.primaryCategory.iconName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(5)
                    .background(video.primaryCategory.accentColor.opacity(0.45))
                    .clipShape(Circle())

                Spacer(minLength: 4)

                Button {
                    openSettingsPanel(tab: .quality)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 11, weight: .bold))
                        Text(engine.selectedQuality == .auto
                             ? (engine.activePlaybackQuality == .auto ? "Auto" : engine.activePlaybackQuality.shortBadge)
                             : engine.selectedQuality.shortBadge)
                            .font(.system(.caption, design: .rounded).weight(.bold))
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 34)
                    .background(Color.white.opacity(0.14))
                    .foregroundStyle(.white.opacity(0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Chọn độ phân giải video" : "Video Quality")

                Button {
                    openSettingsPanel(tab: .captions)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: engine.captionsEnabled ? "captions.bubble.fill" : "captions.bubble")
                            .font(.system(size: 11, weight: .bold))
                        Text(store.language == .vi ? "Chú thích" : "CC")
                            .font(.system(.caption, design: .rounded).weight(.bold))
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 34)
                    .background(engine.captionsEnabled ? accent.opacity(0.28) : Color.white.opacity(0.14))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(engine.captionsEnabled ? accent : Color.clear, lineWidth: 1))
                    .foregroundStyle(.white.opacity(0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Cài đặt chú thích video" : "Caption Settings")

                Button {
                    HapticFeedback.selectionChanged()
                    toggleFullscreen(currentlyFullscreen: false, isDevicePad: true)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 11, weight: .bold))
                        Text(store.language == .vi ? "Toàn màn hình" : "Fullscreen")
                            .font(.system(.caption, design: .rounded).weight(.bold))
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 34)
                    .background(accent.opacity(0.26))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(accent.opacity(0.7), lineWidth: 1))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Xem toàn màn hình" : "Enter Fullscreen")
            }
        }
        .frame(width: width, alignment: .topLeading)
    }

    private func padTheaterRelatedRail(related: [ManagedVideo]) -> some View {
        ScrollViewReader { scrollProxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.caption)
                            .foregroundStyle(accent)
                        Text(store.language == .vi ? "Video liên quan" : "Related Videos")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    .padding(.horizontal, 4)
                    .id("padRelatedTop")

                    LazyVStack(spacing: 8) {
                        ForEach(related) { nextVid in
                            let isOpening = (openingRelatedId == nextVid.id)
                            Button {
                                if nextVid.id == store.activeVideo?.id {
                                    openingRelatedId = nil
                                    engine.play(videoId: nextVid.id, startSeconds: 0)
                                } else {
                                    openingRelatedId = nextVid.id
                                    store.playVideo(nextVid)
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Color(uiColor: .secondarySystemFill)
                                        .frame(width: 120, height: 68)
                                        .overlay(SafeThumbnailView(urls: nextVid.thumbnailCandidateURLs, maxPixelSize: 480))
                                        .clipped()
                                        .overlay(
                                            Group {
                                                if isOpening {
                                                    ZStack {
                                                        Color.black.opacity(0.52)
                                                        ThemedLoadingIndicator(theme: store.festiveTheme, size: 24)
                                                    }
                                                } else if !nextVid.durationText.isEmpty {
                                                    Text(nextVid.isShortVideo ? "SHORTS" : nextVid.durationText)
                                                        .font(.system(.caption2, design: .rounded).weight(.bold))
                                                        .padding(.horizontal, 5)
                                                        .padding(.vertical, 2)
                                                        .background(nextVid.isShortVideo ? accent : Color.black.opacity(0.78))
                                                        .foregroundStyle(.white)
                                                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                                        .padding(4)
                                                }
                                            },
                                            alignment: isOpening ? .center : .bottomTrailing
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(nextVid.title)
                                            .font(.system(.caption, design: .rounded).weight(.bold))
                                            .foregroundStyle(isOpening ? accent : .white)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        Text(isOpening ? (store.language == .vi ? "Đang mở..." : "Opening...") : nextVid.channelName)
                                            .font(.system(.caption2, design: .rounded).weight(isOpening ? .bold : .regular))
                                            .foregroundStyle(isOpening ? accent : .white.opacity(0.68))
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(7)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(isOpening ? accent.opacity(0.18) : Color.white.opacity(0.05))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(isOpening ? accent.opacity(0.75) : Color.clear, lineWidth: 1.1)
                                )
                            }
                            .buttonStyle(TactileVideoButtonStyle(cornerRadius: 12))
                        }
                    }
                    .padding(.bottom, 24)
                }
            }
            .onChange(of: video.id) { _ in
                openingRelatedId = nil
                withAnimation(.easeOut(duration: 0.22)) {
                    scrollProxy.scrollTo("padRelatedTop", anchor: .top)
                }
            }
        }
    }

    // MARK: - Native Video Quality & Captions Settings Overlay (Portrait & Landscape Safe)

    private func playerSettingsOverlay(isLandscape: Bool, safeW: CGFloat, safeH: CGFloat) -> some View {
        ZStack(alignment: isLandscape ? .trailing : .bottom) {
            Color.black.opacity(0.54)
                .ignoresSafeArea()
                .onTapGesture {
                    closeSettingsPanel()
                }

            VStack(alignment: .leading, spacing: 14) {
                // Header + Segmented Tab Bar
                HStack(spacing: 10) {
                    Text(store.language == .vi ? "Cài đặt video" : "Video Settings")
                        .font(.system(.headline, design: .rounded).weight(.heavy))
                        .foregroundStyle(.white)

                    Spacer()

                    Button {
                        closeSettingsPanel()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .black))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 32, height: 32)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Đóng cài đặt video" : "Close Video Settings")
                }

                // 2-Tab Selector: Độ phân giải | Chú thích
                HStack(spacing: 8) {
                    settingsTabPill(
                        tab: .quality,
                        icon: "slider.horizontal.3",
                        label: store.language == .vi ? "Độ phân giải" : "Quality"
                    )
                    settingsTabPill(
                        tab: .captions,
                        icon: "captions.bubble.fill",
                        label: store.language == .vi ? "Chú thích" : "Captions"
                    )
                }

                ScrollView(showsIndicators: false) {
                    if activeSettingsTab == .quality {
                        qualitySettingsContent
                    } else {
                        captionsSettingsContent
                    }
                }
            }
            .padding(16)
            .frame(
                width: isLandscape ? min(360, safeW * 0.56) : min(safeW - 20, 460),
                height: isLandscape ? max(220, safeH - 24) : min(safeH * 0.58, 420)
            )
            .background(
                ZStack {
                    Color(red: 0.10, green: 0.11, blue: 0.14).opacity(0.96)
                    LinearGradient(
                        colors: [Color.white.opacity(0.08), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 1.0)
            )
            .shadow(color: Color.black.opacity(0.45), radius: 18, y: 8)
            .contentShape(Rectangle())
            .onTapGesture {}
            .padding(isLandscape ? 12 : 10)
        }
    }

    private func settingsTabPill(tab: PlayerSettingsTab, icon: String, label: String) -> some View {
        let active = activeSettingsTab == tab
        return Button {
            HapticFeedback.selectionChanged()
            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                activeSettingsTab = tab
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(label)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(active ? accent : Color.white.opacity(0.10))
            .foregroundStyle(.white)
            .clipShape(Capsule())
        }
        .buttonStyle(TactileControlButtonStyle())
    }

    private var qualitySettingsContent: some View {
        let optionsToShow: [VideoQualityOption] = {
            if engine.availableQualities.isEmpty {
                return VideoQualityOption.allCases
            }
            return [.auto] + engine.availableQualities
        }()

        return VStack(alignment: .leading, spacing: 10) {
            // Playback Speed Row (0.75x / 1x / 1.25x / 1.5x)
            VStack(alignment: .leading, spacing: 6) {
                Text(store.language == .vi ? "Tốc độ phát" : "Playback Speed")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(.white.opacity(0.75))

                HStack(spacing: 8) {
                    ForEach(PlaybackSpeedOption.allCases) { spd in
                        let selected = engine.playbackSpeed == spd
                        Button {
                            HapticFeedback.selectionChanged()
                            engine.setPlaybackSpeed(spd)
                            showQuickStatus(
                                store.language == .vi
                                    ? "Tốc độ: \(spd.label)"
                                    : "Speed: \(spd.label)"
                            )
                        } label: {
                            Text(spd.label)
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(selected ? accent : Color.white.opacity(0.10))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            .padding(.bottom, 4)

            HStack(spacing: 6) {
                Image(systemName: "tv")
                    .font(.caption)
                    .foregroundStyle(accent)
                Text(
                    store.language == .vi
                        ? "Đang phát: \(engine.activePlaybackQuality == .auto ? "Tự động" : engine.activePlaybackQuality.shortBadge)"
                        : "Currently playing: \(engine.activePlaybackQuality.shortBadge)"
                )
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.white.opacity(0.76))
            }

            ForEach(optionsToShow) { option in
                let isSelected = engine.selectedQuality == option
                Button {
                    HapticFeedback.selectionChanged()
                    engine.setQuality(option)
                    showQuickStatus(
                        store.language == .vi
                            ? "Độ phân giải: \(option.shortBadge)"
                            : "Quality: \(option.shortBadge)"
                    )
                    closeSettingsPanel()
                } label: {
                    HStack(spacing: 10) {
                        Text(option.title(lang: store.language))
                            .font(.system(.subheadline, design: .rounded).weight(isSelected ? .bold : .semibold))
                            .foregroundStyle(.white)

                        if option == .hd1080 || option == .hd720 {
                            Text("HD")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(accent.opacity(0.28))
                                .foregroundStyle(accent)
                                .clipShape(Capsule())
                        }

                        Spacer()

                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(isSelected ? accent : .white.opacity(0.35))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(isSelected ? accent.opacity(0.18) : Color.white.opacity(0.07))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(isSelected ? accent.opacity(0.75) : Color.clear, lineWidth: 1.1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(TactileVideoButtonStyle(cornerRadius: 13))
            }
        }
    }

    private var captionsSettingsContent: some View {
        let quickAutoTranslateLangs: [CaptionTrackOption] = [
            CaptionTrackOption(languageCode: "", displayName: store.language == .vi ? "Tự động theo video" : "Auto (Video Default)"),
            CaptionTrackOption(languageCode: "vi", displayName: "Tiếng Việt"),
            CaptionTrackOption(languageCode: "en", displayName: "English"),
            CaptionTrackOption(languageCode: "ja", displayName: "日本語 (Japanese)"),
            CaptionTrackOption(languageCode: "ko", displayName: "한국어 (Korean)"),
            CaptionTrackOption(languageCode: "zh-Hans", displayName: "中文 (Chinese)")
        ]

        // Combine real fetched tracks first, then quick translate languages without duplicates
        let displayedTracks: [CaptionTrackOption] = {
            var seen = Set<String>()
            var result: [CaptionTrackOption] = []
            if let firstQuick = quickAutoTranslateLangs.first { result.append(firstQuick) }
            seen.insert("")
            for tr in engine.availableCaptionTracks where seen.insert(tr.languageCode).inserted {
                result.append(tr)
            }
            for fallback in quickAutoTranslateLangs.dropFirst() where seen.insert(fallback.languageCode).inserted {
                result.append(fallback)
            }
            return result
        }()

        return VStack(alignment: .leading, spacing: 12) {
            // 1. On / Off Toggle Card
            HStack(spacing: 10) {
                Image(systemName: engine.captionsEnabled ? "captions.bubble.fill" : "captions.bubble")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(engine.captionsEnabled ? accent : .white.opacity(0.7))
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.language == .vi ? "Hiển thị chú thích / phụ đề" : "Show Captions / Subtitles")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    Text(
                        engine.captionsEnabled
                            ? (store.language == .vi ? "Đang bật • Tự căn giữa không cắt chữ" : "On • Auto-centered")
                            : (store.language == .vi ? "Đang tắt" : "Turned off")
                    )
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.white.opacity(0.68))
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { engine.captionsEnabled },
                    set: { val in
                        HapticFeedback.selectionChanged()
                        engine.setCaptionsEnabled(val)
                        showQuickStatus(
                            store.language == .vi
                                ? (val ? "Chú thích: Đã bật" : "Chú thích: Đã tắt")
                                : (val ? "Captions: On" : "Captions: Off")
                        )
                    }
                ))
                .labelsHidden()
                .tint(accent)
            }
            .padding(12)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            // 2. Caption Font Size Selector (Small / Medium / Large — real font-size, zero overflow!)
            VStack(alignment: .leading, spacing: 7) {
                Text(store.language == .vi ? "Cỡ chữ chú thích" : "Caption Font Size")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(.white.opacity(0.75))

                HStack(spacing: 8) {
                    ForEach(CaptionSizeOption.allCases) { sz in
                        let selected = engine.captionSize == sz
                        Button {
                            HapticFeedback.selectionChanged()
                            engine.setCaptionSize(sz)
                            showQuickStatus(
                                store.language == .vi
                                    ? "Cỡ chữ: \(sz.title(lang: .vi))"
                                    : "Font Size: \(sz.title(lang: .en))"
                            )
                        } label: {
                            Text(sz.title(lang: store.language))
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(selected ? accent : Color.white.opacity(0.10))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }

            // 3. Caption Background Style Selector (Soft Box / Solid Dark / Outline Only)
            VStack(alignment: .leading, spacing: 7) {
                Text(store.language == .vi ? "Kiểu nền chú thích" : "Caption Background Style")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(.white.opacity(0.75))

                HStack(spacing: 8) {
                    ForEach(CaptionStyleOption.allCases) { st in
                        let selected = engine.captionStyle == st
                        Button {
                            HapticFeedback.selectionChanged()
                            engine.setCaptionStyle(st)
                            showQuickStatus(
                                store.language == .vi
                                    ? "Kiểu nền: \(st.title(lang: .vi))"
                                    : "Style: \(st.title(lang: .en))"
                            )
                        } label: {
                            Text(st.title(lang: store.language))
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(selected ? accent : Color.white.opacity(0.10))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }

            // 4. Caption Vertical Position Selector (Bottom / Raised)
            VStack(alignment: .leading, spacing: 7) {
                Text(store.language == .vi ? "Vị trí hiển thị" : "Caption Position")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(.white.opacity(0.75))

                HStack(spacing: 8) {
                    ForEach(CaptionPositionOption.allCases) { pos in
                        let selected = engine.captionPosition == pos
                        Button {
                            HapticFeedback.selectionChanged()
                            engine.setCaptionPosition(pos)
                            showQuickStatus(
                                store.language == .vi
                                    ? "Vị trí: \(pos.title(lang: .vi))"
                                    : "Position: \(pos.title(lang: .en))"
                            )
                        } label: {
                            Text(pos.title(lang: store.language))
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(selected ? accent : Color.white.opacity(0.10))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }

            // 5. Subtitle Language Track List (Real YouTube Tracks + Auto-Translate Support)
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(store.language == .vi ? "Ngôn ngữ phụ đề" : "Subtitle Language")
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .foregroundStyle(.white.opacity(0.75))
                    if engine.isLoadingCaptionTracks {
                        ThemedLoadingIndicator(theme: store.festiveTheme, size: 15)
                    } else if !engine.availableCaptionTracks.isEmpty {
                        Text("(\(engine.availableCaptionTracks.count) \(store.language == .vi ? "kênh gốc" : "native"))")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(accent)
                    } else {
                        Text(store.language == .vi ? "(Video này chưa có phụ đề gốc)" : "(No native subtitles)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.orange.opacity(0.9))
                    }
                }

                ForEach(displayedTracks) { tr in
                    captionTrackRow(tr)
                }
            }
        }
    }

    private func captionTrackRow(_ track: CaptionTrackOption) -> some View {
        let isSelected = engine.captionsEnabled && engine.activeCaptionLanguage == track.languageCode
        return Button {
            HapticFeedback.selectionChanged()
            engine.selectCaptionTrack(track.languageCode)
            showQuickStatus(
                store.language == .vi
                    ? "Chú thích: \(track.displayName)"
                    : "Captions: \(track.displayName)"
            )
            closeSettingsPanel()
        } label: {
            HStack(spacing: 10) {
                Text(track.displayName)
                    .font(.system(.subheadline, design: .rounded).weight(isSelected ? .bold : .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? accent : .white.opacity(0.35))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(isSelected ? accent.opacity(0.18) : Color.white.opacity(0.07))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? accent.opacity(0.75) : Color.clear, lineWidth: 1.1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(TactileVideoButtonStyle(cornerRadius: 12))
    }

    // MARK: - Landscape Fullscreen Floating Chrome & Swipe-Up / Swipe-Down Approved Drawer

    private func landscapeFullscreenOverlay(related: [ManagedVideo], showTopBar: Bool) -> some View {
        ZStack(alignment: .bottom) {
            if showUpNextDrawer {
                Color.black.opacity(0.38)
                    .ignoresSafeArea()
                    .onTapGesture {
                        closeLandscapeDrawer()
                    }
                    .gesture(
                        DragGesture(minimumDistance: 12)
                            .onEnded { value in
                                if value.translation.height > 28 {
                                    closeLandscapeDrawer()
                                }
                            }
                    )
                    .transition(.opacity)
            }

            if showTopBar {
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Button {
                            minimizeToCorner()
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.black.opacity(0.58))
                                .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.9))
                                .clipShape(Circle())
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityLabel(store.language == .vi ? "Thu nhỏ trình phát" : "Minimize Player")

                        Button {
                            showUpNextDrawer = false
                            store.closePlayer()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 14, weight: .bold))
                                Text(store.language == .vi ? "Quay lại" : "Back")
                                    .font(.system(.footnote, design: .rounded).weight(.bold))
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(Color.black.opacity(0.58))
                            .foregroundStyle(.white)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 0.9))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())

                        Text(video.title)
                            .font(.system(.footnote, design: .rounded).weight(.bold))
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                            .shadow(color: Color.black.opacity(0.65), radius: 3, y: 1)

                        Spacer()

                        HStack(spacing: 8) {
                            if engine.isMuted {
                                unmutePillButton
                            }

                            Button {
                                HapticFeedback.selectionChanged()
                                store.toggleFavorite(video)
                                scheduleAutoHideControls()
                            } label: {
                                Image(systemName: store.isFavorite(video.id) ? "heart.fill" : "heart")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(store.isFavorite(video.id) ? accent : .white)
                                    .frame(width: 36, height: 36)
                                    .background(Color.black.opacity(0.58))
                                    .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.9))
                                    .clipShape(Circle())
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(store.isFavorite(video.id) ? (store.language == .vi ? "Bỏ yêu thích" : "Remove Favorite") : (store.language == .vi ? "Yêu thích video" : "Favorite Video"))

                            if !related.isEmpty {
                                Button {
                                    if showUpNextDrawer {
                                        closeLandscapeDrawer()
                                    } else {
                                        openLandscapeDrawer()
                                    }
                                } label: {
                                    Image(systemName: showUpNextDrawer ? "chevron.down" : "rectangle.stack.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 36, height: 36)
                                        .background(showUpNextDrawer ? accent : Color.black.opacity(0.58))
                                        .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.9))
                                        .clipShape(Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .accessibilityLabel(store.language == .vi ? "Danh sách video liên quan" : "Related Videos")
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                    Spacer()
                }
                .transition(.opacity)
            }

            if showUpNextDrawer && !related.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(spacing: 6) {
                        Capsule()
                            .fill(Color.white.opacity(0.42))
                            .frame(width: 38, height: 4)

                        HStack(spacing: 8) {
                            Image(systemName: "rectangle.stack.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(accent)
                            Text(store.language == .vi ? "Video liên quan" : "Related Videos")
                                .font(.system(.footnote, design: .rounded).weight(.heavy))
                                .foregroundStyle(.white)
                            Text("• \(video.title)")
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(.white.opacity(0.70))
                                .lineLimit(1)
                            Spacer()
                            Button {
                                closeLandscapeDrawer()
                            } label: {
                                Image(systemName: "chevron.down.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(.white.opacity(0.85))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(store.language == .vi ? "Đóng danh sách liên quan" : "Close Related Videos")
                        }
                        .padding(.horizontal, 18)
                    }
                    .padding(.top, 10)
                    .contentShape(Rectangle())

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(related) { nextVid in
                                Button {
                                    closeLandscapeDrawer()
                                    store.playVideo(nextVid)
                                } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Color(uiColor: .secondarySystemFill)
                                            .frame(width: 172, height: 97)
                                            .overlay(SafeThumbnailView(urls: nextVid.thumbnailCandidateURLs, maxPixelSize: 640))
                                            .clipped()
                                            .overlay(
                                                Text(nextVid.isShortVideo ? "SHORTS" : nextVid.durationText)
                                                    .font(.system(.caption2, design: .rounded).weight(.bold))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(nextVid.isShortVideo ? accent : Color.black.opacity(0.78))
                                                    .foregroundStyle(.white)
                                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                                    .padding(6),
                                                alignment: .bottomTrailing
                                            )
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                        Text(nextVid.title)
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                            .frame(width: 172, alignment: .leading)

                                        Text(nextVid.channelName)
                                            .font(.system(size: 10, weight: .medium, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.68))
                                            .lineLimit(1)
                                            .frame(width: 172, alignment: .leading)
                                    }
                                }
                                .buttonStyle(TactileVideoButtonStyle(cornerRadius: 12))
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 14)
                    }
                }
                .background(
                    LinearGradient(
                        colors: [Color.black.opacity(0.80), Color.black.opacity(0.96)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .offset(y: max(0, drawerDragOffset))
                .gesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { value in
                            if value.translation.height > 0 {
                                drawerDragOffset = value.translation.height
                            }
                        }
                        .onEnded { value in
                            if value.translation.height > 44 || value.predictedEndTranslation.height > 100 {
                                closeLandscapeDrawer()
                            } else {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                    drawerDragOffset = 0
                                }
                            }
                        }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    // MARK: - Helpers

    private func refreshRelatedVideos(for targetVideo: ManagedVideo) {
        let pool = store.approvedVideosForActiveChild.filter { $0.id != targetVideo.id }
        let currentCats = Set(targetVideo.categories)
        let scored = pool.map { candidate -> (video: ManagedVideo, score: Int) in
            var score = 0
            if candidate.channelId == targetVideo.channelId { score += 3 }
            if !currentCats.isDisjoint(with: candidate.categories) { score += 4 }
            return (candidate, score)
        }
        cachedRelatedVideos = scored
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.video.publishedText > rhs.video.publishedText
            }
            .prefix(15)
            .map { $0.video }
    }

    private func minimizeToCorner() {
        HapticFeedback.impactLight()
        controlsAutoHideTask?.cancel()
        hudInteractiveTask?.cancel()
        showControls = false
        hudButtonsInteractive = true
        isScrubbing = false
        showUpNextDrawer = false
        showSettingsPanel = false
        isExpandedFullscreen = false
        if UIDevice.current.userInterfaceIdiom != .pad
            && AppOrientationDelegate.orientationLock != AppOrientationDelegate.defaultUnlockedMask {
            requestOrientation(landscape: false)
        }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            minimizeDragY = 0
            miniPlayerDrag = .zero
            store.isPlayerMinimized = true
        }
    }

    private func toggleFullscreen(currentlyFullscreen: Bool, isDevicePad: Bool) {
        if currentlyFullscreen {
            exitFullscreen(isDevicePad: isDevicePad)
        } else {
            enterFullscreen(isDevicePad: isDevicePad)
        }
    }

    private func enterFullscreen(isDevicePad: Bool) {
        HapticFeedback.selectionChanged()
        showSettingsPanel = false
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            minimizeDragY = 0
            isExpandedFullscreen = true
        }
        if !isDevicePad {
            requestOrientation(landscape: true)
        }
    }

    private func exitFullscreen(isDevicePad: Bool) {
        HapticFeedback.impactLight()
        showUpNextDrawer = false
        drawerDragOffset = 0
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            minimizeDragY = 0
            isExpandedFullscreen = false
        }
        if !isDevicePad {
            requestOrientation(landscape: false)
        }
    }

    private func expandFromMiniPlayer() {
        HapticFeedback.selectionChanged()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            miniPlayerDrag = .zero
            minimizeDragY = 0
            store.isPlayerMinimized = false
        }
    }

    private func wireEngineCallbacks() {
        engine.onSaveProgress = { vid, sec in
            store.updatePlaybackProgress(videoId: vid, positionSeconds: sec, completed: false)
        }
        engine.onVideoEnded = { vid in
            store.updatePlaybackProgress(videoId: vid, positionSeconds: 0, completed: true)
            playNextRelated(excludingId: vid)
        }
    }

    private func startPlayback(for vid: ManagedVideo) {
        showControls = false
        controlsAutoHideTask?.cancel()
        engine.ensurePlaying(videoId: vid.id, startSeconds: store.activeResumeSeconds)
    }

    private func openSettingsPanel(tab: PlayerSettingsTab) {
        HapticFeedback.selectionChanged()
        controlsAutoHideTask?.cancel()
        engine.refreshPlayerMetadata()
        activeSettingsTab = tab
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            showUpNextDrawer = false
            showSettingsPanel = true
        }
    }

    private func revealUnlockHint() {
        unlockHintTask?.cancel()
        withAnimation(.easeOut(duration: 0.18)) {
            showUnlockHint = true
        }
        unlockHintTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.22)) {
                    showUnlockHint = false
                }
            }
        }
    }

    private func closeSettingsPanel() {
        guard showSettingsPanel else { return }
        withAnimation(.easeOut(duration: 0.20)) {
            showSettingsPanel = false
        }
        if showControls {
            scheduleAutoHideControls()
        }
    }

    private func showQuickStatus(_ text: String) {
        quickStatusTask?.cancel()
        withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
            quickStatusPill = text
        }
        quickStatusTask = Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.20)) {
                    quickStatusPill = nil
                }
            }
        }
    }

    private func revealControlsHUD(fromSingleTap: Bool = false) {
        hudInteractiveTask?.cancel()
        if fromSingleTap {
            // Brief 180ms pass-through guard on newly spawned center buttons so a fast double-tap never accidentally hits Restart/Next!
            hudButtonsInteractive = false
            hudInteractiveTask = Task {
                try? await Task.sleep(nanoseconds: 180_000_000)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    hudButtonsInteractive = true
                }
            }
        } else {
            hudButtonsInteractive = true
        }
        withAnimation(.easeOut(duration: 0.12)) {
            showControls = true
        }
        scheduleAutoHideControls()
    }

    private func hideControlsHUD() {
        controlsAutoHideTask?.cancel()
        hudInteractiveTask?.cancel()
        hudButtonsInteractive = true
        withAnimation(.easeOut(duration: 0.14)) {
            showControls = false
        }
    }

    private func scheduleAutoHideControls() {
        controlsAutoHideTask?.cancel()
        controlsAutoHideTask = Task {
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if engine.isPlaying && !isScrubbing {
                    withAnimation(.easeOut(duration: 0.22)) {
                        showControls = false
                    }
                }
            }
        }
    }

    private func handleViewportTap(zone: Int) {
        let now = Date().timeIntervalSinceReferenceDate
        let dt = now - lastTapTimestamp

        // Consecutive rapid multi-tap during active seek pill (+20s, +30s like native YouTube!)
        if skipFeedbackText != nil && zone != 1 && ((zone == 2 && skipFeedbackIsRight) || (zone == 0 && !skipFeedbackIsRight)) && dt < 0.80 {
            lastTapTimestamp = now
            lastTapZone = zone
            triggerSkip(seconds: zone == 2 ? 10 : -10, isRight: zone == 2)
            return
        }

        // Reliable double-tap (<350ms in same zone): triggers seek/play immediately and restores pre-tap HUD state!
        if dt < 0.35 && lastTapZone == zone {
            lastTapTimestamp = 0
            lastTapZone = -1
            if zone == 1 {
                HapticFeedback.impactLight()
                engine.togglePlayPause()
                revealControlsHUD(fromSingleTap: false)
            } else {
                if !hudVisibleBeforeTap && showControls {
                    hideControlsHUD()
                }
                triggerSkip(seconds: zone == 2 ? 10 : -10, isRight: zone == 2)
            }
            return
        }

        // Single tap while PAUSED on center zone: resume playback cleanly instead of dead-toggling an always-visible HUD!
        if !engine.isPlaying && !engine.isStartingPlayback && !engine.playbackError && zone == 1 {
            lastTapTimestamp = now
            lastTapZone = zone
            HapticFeedback.impactLight()
            engine.resumePlay()
            revealControlsHUD(fromSingleTap: false)
            return
        }

        // Single tap: ZERO 300ms delay — toggle controls HUD instantaneously!
        hudVisibleBeforeTap = showControls
        lastTapTimestamp = now
        lastTapZone = zone
        HapticFeedback.selectionChanged()
        if showControls {
            hideControlsHUD()
        } else {
            revealControlsHUD(fromSingleTap: true)
        }
    }

    private func triggerSkip(seconds: Double, isRight: Bool) {
        HapticFeedback.selectionChanged()
        engine.skip(by: seconds)
        if skipFeedbackText != nil && skipFeedbackIsRight == isRight {
            skipAccumulatedSeconds += Int(abs(seconds))
        } else {
            skipAccumulatedSeconds = Int(abs(seconds))
        }
        skipFeedbackIsRight = isRight
        withAnimation(.spring(response: 0.18, dampingFraction: 0.82)) {
            skipFeedbackText = isRight ? "+\(skipAccumulatedSeconds)s" : "-\(skipAccumulatedSeconds)s"
        }
        skipFeedbackTask?.cancel()
        skipFeedbackTask = Task {
            try? await Task.sleep(nanoseconds: 720_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.15)) {
                    skipFeedbackText = nil
                    skipAccumulatedSeconds = 0
                }
            }
        }
    }

    private func requestOrientation(landscape: Bool) {
        orientationResetTask?.cancel()
        if landscape {
            AppOrientationDelegate.applyOrientation(.landscapeRight)
            orientationResetTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard !Task.isCancelled else { return }
                if AppOrientationDelegate.orientationLock == .landscapeRight {
                    AppOrientationDelegate.orientationLock = .landscape
                }
            }
        } else {
            AppOrientationDelegate.applyOrientation(.portrait)
            orientationResetTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 600_000_000)
                guard !Task.isCancelled else { return }
                if AppOrientationDelegate.orientationLock == .portrait {
                    AppOrientationDelegate.orientationLock = AppOrientationDelegate.defaultUnlockedMask
                }
            }
        }
    }

    private func openLandscapeDrawer() {
        guard !showUpNextDrawer else { return }
        HapticFeedback.impactLight()
        drawerDragOffset = 0
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            showUpNextDrawer = true
        }
    }

    private func closeLandscapeDrawer() {
        guard showUpNextDrawer else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            showUpNextDrawer = false
            drawerDragOffset = 0
        }
    }

    private func playNextRelated(excludingId: String? = nil) {
        let activeId = excludingId ?? store.activeVideo?.id ?? video.id
        if let first = cachedRelatedVideos.first(where: { $0.id != activeId }) {
            store.playVideo(first)
        } else if let current = store.activeVideo ?? store.approvedVideosById[activeId] {
            store.playNextApprovedVideo(after: current)
        } else {
            store.playNextApprovedVideo(after: video)
        }
    }
}
