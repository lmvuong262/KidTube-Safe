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

// MARK: - Persistent Official YouTube IFrame Player (Reliable Autoplay + Zero-Reload Rotation + Instant Switch)

struct SafeYouTubeIFramePlayer: UIViewRepresentable {
    let videoId: String
    let startSeconds: Int
    let unmuteTrigger: Int
    let forcePlayTrigger: Int
    let onPlaybackReady: () -> Void
    let onPlaybackStarted: (_ isMuted: Bool) -> Void
    let onProgress: (Int) -> Void
    let onEnded: () -> Void
    let onSwipeUp: () -> Void
    let onSwipeDown: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onPlaybackReady: onPlaybackReady,
            onPlaybackStarted: onPlaybackStarted,
            onProgress: onProgress,
            onEnded: onEnded,
            onSwipeUp: onSwipeUp,
            onSwipeDown: onSwipeDown
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        // Critical for iOS/iPadOS WKWebView: allow video & audio autoplay without requiring a second tap inside WebView
        config.mediaTypesRequiringUserActionForPlayback = []

        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs

        let controller = WKUserContentController()
        controller.add(WeakScriptMessageProxy(target: context.coordinator), name: Coordinator.handlerName)
        config.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.backgroundColor = .black
        webView.isOpaque = true
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        // Native simultaneous vertical swipe gestures (never blocks YouTube taps or horizontal seeking)
        let swipeUp = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSwipeUp))
        swipeUp.direction = .up
        swipeUp.delegate = context.coordinator
        webView.addGestureRecognizer(swipeUp)

        let swipeDown = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSwipeDown))
        swipeDown.direction = .down
        swipeDown.delegate = context.coordinator
        webView.addGestureRecognizer(swipeDown)

        context.coordinator.lastUnmuteTrigger = unmuteTrigger
        context.coordinator.lastForcePlayTrigger = forcePlayTrigger
        context.coordinator.load(videoId: videoId, startSeconds: startSeconds, in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onPlaybackReady = onPlaybackReady
        context.coordinator.onPlaybackStarted = onPlaybackStarted
        context.coordinator.onProgress = onProgress
        context.coordinator.onEnded = onEnded
        context.coordinator.onSwipeUp = onSwipeUp
        context.coordinator.onSwipeDown = onSwipeDown

        if context.coordinator.lastUnmuteTrigger != unmuteTrigger {
            context.coordinator.lastUnmuteTrigger = unmuteTrigger
            webView.evaluateJavaScript("if (typeof window.bapBoUnmute === 'function') { window.bapBoUnmute(); }", completionHandler: nil)
        }

        if context.coordinator.lastForcePlayTrigger != forcePlayTrigger {
            context.coordinator.lastForcePlayTrigger = forcePlayTrigger
            webView.evaluateJavaScript("if (typeof window.bapBoForcePlay === 'function') { window.bapBoForcePlay(); }", completionHandler: nil)
        }

        // Only switch when videoId changes — rotation resizing NEVER reloads playback!
        if context.coordinator.currentVideoID != videoId {
            context.coordinator.switchOrLoad(videoId: videoId, startSeconds: startSeconds, in: webView)
        }
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.handlerName)
        webView.loadHTMLString("", baseURL: nil)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, UIGestureRecognizerDelegate {
        static let handlerName = "bapBoPlayer"
        // Matching HTTPS YouTube embed origin ensures YT IFrame postMessage & autoplay handshake always succeed
        private static let containerHost = "www.youtube-nocookie.com"
        private static let containerOrigin = "https://www.youtube-nocookie.com"
        private static let containerURL = URL(string: "https://www.youtube-nocookie.com")

        var currentVideoID: String = ""
        var lastUnmuteTrigger: Int = 0
        var lastForcePlayTrigger: Int = 0
        private var isPlayerReady: Bool = false

        var onPlaybackReady: () -> Void
        var onPlaybackStarted: (_ isMuted: Bool) -> Void
        var onProgress: (Int) -> Void
        var onEnded: () -> Void
        var onSwipeUp: () -> Void
        var onSwipeDown: () -> Void

        init(
            onPlaybackReady: @escaping () -> Void,
            onPlaybackStarted: @escaping (_ isMuted: Bool) -> Void,
            onProgress: @escaping (Int) -> Void,
            onEnded: @escaping () -> Void,
            onSwipeUp: @escaping () -> Void,
            onSwipeDown: @escaping () -> Void
        ) {
            self.onPlaybackReady = onPlaybackReady
            self.onPlaybackStarted = onPlaybackStarted
            self.onProgress = onProgress
            self.onEnded = onEnded
            self.onSwipeUp = onSwipeUp
            self.onSwipeDown = onSwipeDown
        }

        @objc func handleSwipeUp() {
            DispatchQueue.main.async {
                self.onSwipeUp()
            }
        }

        @objc func handleSwipeDown() {
            DispatchQueue.main.async {
                self.onSwipeDown()
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            return true
        }

        func switchOrLoad(videoId: String, startSeconds: Int, in webView: WKWebView) {
            guard YouTubeValidator.isValidVideoID(videoId) else { return }
            let safeStart = max(0, startSeconds)
            if isPlayerReady {
                currentVideoID = videoId
                let js = "if (typeof window.bapBoLoadVideo === 'function') { window.bapBoLoadVideo('\(videoId)', \(safeStart)); true; } else { false; }"
                webView.evaluateJavaScript(js) { [weak self, weak webView] result, error in
                    guard let self = self, let webView = webView else { return }
                    let ok = (result as? Bool) == true && error == nil
                    if !ok {
                        self.load(videoId: videoId, startSeconds: safeStart, in: webView)
                    }
                }
            } else {
                load(videoId: videoId, startSeconds: safeStart, in: webView)
            }
        }

        func load(videoId: String, startSeconds: Int, in webView: WKWebView) {
            guard YouTubeValidator.isValidVideoID(videoId) else { return }
            currentVideoID = videoId
            isPlayerReady = false
            let safeStart = max(0, startSeconds)
            let encodedOrigin = "https%3A%2F%2Fwww.youtube-nocookie.com"

            // Render explicit <iframe> with allow="autoplay" immediately (faster startup)
            // then bind official YT.Player API + multi-stage autoplay watchdog
            let html = """
            <!DOCTYPE html>
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">
            <style>
              * { box-sizing: border-box; margin: 0; padding: 0; }
              html, body { width: 100vw; height: 100vh; background: #000; overflow: hidden; }
              #player { position: fixed; inset: 0; width: 100vw !important; height: 100vh !important; border: 0; }
            </style>
            </head>
            <body>
              <iframe
                id="player"
                src="https://www.youtube-nocookie.com/embed/\(videoId)?autoplay=1&playsinline=1&enablejsapi=1&rel=0&modestbranding=1&fs=1&iv_load_policy=3&start=\(safeStart)&origin=\(encodedOrigin)&widget_referrer=\(encodedOrigin)"
                allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share; fullscreen"
                referrerpolicy="strict-origin-when-cross-origin"
                allowfullscreen>
              </iframe>
              <script src="https://www.youtube.com/iframe_api"></script>
              <script>
                var player = null;
                var progressTimer = null;
                var retryTimers = [];
                var hasStartedPlaying = false;
                var usedMutedFallback = false;

                function postMsg(obj) {
                  try { window.webkit.messageHandlers.bapBoPlayer.postMessage(obj); } catch (e) {}
                }

                function clearRetryTimers() {
                  for (var i = 0; i < retryTimers.length; i++) {
                    clearTimeout(retryTimers[i]);
                  }
                  retryTimers = [];
                }

                function syncPlayerViewport() {
                  var el = document.getElementById('player');
                  if (el) {
                    el.style.width = window.innerWidth + 'px';
                    el.style.height = window.innerHeight + 'px';
                  }
                  if (player && typeof player.setSize === 'function') {
                    try { player.setSize(window.innerWidth, window.innerHeight); } catch (e) {}
                  }
                }

                function attemptPlay(allowMutedFallback) {
                  if (!player || hasStartedPlaying) return;
                  var state = -1;
                  try {
                    if (typeof player.getPlayerState === 'function') {
                      state = player.getPlayerState();
                    }
                  } catch (e) {}

                  if (state === 1) {
                    hasStartedPlaying = true;
                    clearRetryTimers();
                    var mutedNow = false;
                    try { mutedNow = !!player.isMuted(); } catch (e) {}
                    postMsg({ type: 'playing', muted: mutedNow });
                    return;
                  }
                  if (state === 3) {
                    // Already buffering; do not interrupt
                    postMsg({ type: 'buffering' });
                    return;
                  }

                  try {
                    if (allowMutedFallback) {
                      usedMutedFallback = true;
                      if (typeof player.mute === 'function') player.mute();
                      if (typeof player.playVideo === 'function') player.playVideo();
                    } else {
                      if (typeof player.unMute === 'function') player.unMute();
                      if (typeof player.setVolume === 'function') player.setVolume(100);
                      if (typeof player.playVideo === 'function') player.playVideo();
                    }
                  } catch (e) {}
                }

                function scheduleAutoplayWatchdog() {
                  clearRetryTimers();
                  hasStartedPlaying = false;
                  usedMutedFallback = false;

                  attemptPlay(false);
                  retryTimers.push(setTimeout(function() { attemptPlay(false); }, 200));
                  retryTimers.push(setTimeout(function() { attemptPlay(false); }, 550));
                  retryTimers.push(setTimeout(function() { attemptPlay(false); }, 1050));
                  // Safety net: if WebKit or YouTube still holds unmuted state, start muted then auto-unmute
                  retryTimers.push(setTimeout(function() { attemptPlay(true); }, 1650));
                }

                window.bapBoKickAutoplay = function() {
                  if (!hasStartedPlaying) {
                    attemptPlay(false);
                  }
                };

                window.bapBoForcePlay = function() {
                  if (!player) return;
                  try {
                    if (typeof player.unMute === 'function') player.unMute();
                    if (typeof player.setVolume === 'function') player.setVolume(100);
                    if (typeof player.playVideo === 'function') player.playVideo();
                  } catch (e) {}
                };

                window.bapBoUnmute = function() {
                  if (!player) return;
                  try {
                    usedMutedFallback = false;
                    if (typeof player.unMute === 'function') player.unMute();
                    if (typeof player.setVolume === 'function') player.setVolume(100);
                    if (typeof player.playVideo === 'function') player.playVideo();
                    postMsg({ type: 'playing', muted: false });
                  } catch (e) {}
                };

                window.bapBoLoadVideo = function(vid, startSec) {
                  if (player && typeof player.loadVideoById === 'function') {
                    clearRetryTimers();
                    hasStartedPlaying = false;
                    usedMutedFallback = false;
                    player.loadVideoById({ videoId: vid, startSeconds: startSec || 0 });
                    syncPlayerViewport();
                    scheduleAutoplayWatchdog();
                  }
                };

                window.addEventListener('resize', syncPlayerViewport);
                window.addEventListener('orientationchange', function() {
                  setTimeout(syncPlayerViewport, 60);
                  setTimeout(syncPlayerViewport, 240);
                });

                function startProgressPolling() {
                  if (progressTimer) clearInterval(progressTimer);
                  progressTimer = setInterval(function() {
                    if (player && typeof player.getCurrentTime === 'function') {
                      try {
                        var t = Math.floor(player.getCurrentTime() || 0);
                        if (t > 0) postMsg({ type: 'progress', seconds: t });
                      } catch (e) {}
                    }
                  }, 5000);
                }

                function onYouTubeIframeAPIReady() {
                  player = new YT.Player('player', {
                    events: {
                      onReady: function(e) {
                        syncPlayerViewport();
                        postMsg({ type: 'ready' });
                        startProgressPolling();
                        scheduleAutoplayWatchdog();
                      },
                      onStateChange: function(e) {
                        if (e.data === 1) {
                          hasStartedPlaying = true;
                          clearRetryTimers();
                          if (usedMutedFallback) {
                            setTimeout(function() {
                              try {
                                if (typeof player.unMute === 'function') player.unMute();
                                if (typeof player.setVolume === 'function') player.setVolume(100);
                              } catch (err) {}
                              setTimeout(function() {
                                var stillMuted = false;
                                try { stillMuted = !!player.isMuted(); } catch (err) {}
                                postMsg({ type: 'playing', muted: stillMuted });
                              }, 140);
                            }, 120);
                          } else {
                            var mutedFlag = false;
                            try { mutedFlag = !!player.isMuted(); } catch (err) {}
                            postMsg({ type: 'playing', muted: mutedFlag });
                          }
                        } else if (e.data === 3) {
                          postMsg({ type: 'buffering' });
                        } else if (e.data === 5 && !hasStartedPlaying) {
                          attemptPlay(false);
                        } else if (e.data === 0) {
                          postMsg({ type: 'ended' });
                        }
                      }
                    }
                  });
                }
              </script>
            </body>
            </html>
            """
            webView.loadHTMLString(html, baseURL: Self.containerURL)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak webView] in
                webView?.evaluateJavaScript(
                    "if (typeof window.bapBoKickAutoplay === 'function') { window.bapBoKickAutoplay(); }",
                    completionHandler: nil
                )
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let type = body["type"] as? String else { return }
            DispatchQueue.main.async {
                switch type {
                case "ready":
                    self.isPlayerReady = true
                    self.onPlaybackReady()
                case "buffering":
                    self.onPlaybackReady()
                case "playing":
                    self.isPlayerReady = true
                    let isMuted = (body["muted"] as? Bool) ?? false
                    self.onPlaybackStarted(isMuted)
                case "progress":
                    if let sec = body["seconds"] as? Int {
                        self.onProgress(sec)
                    }
                case "ended":
                    self.onEnded()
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
            // Strictly prevent child from tapping links out to Safari or open YouTube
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
    }
}

// MARK: - Seamless Adaptive Player Overlay (Auto-Play + Continuous Rotation + Landscape Swipe-Up/Down Drawer)

struct KidsPlayerOverlay: View {
    let video: ManagedVideo
    @ObservedObject var store: KidsTubeStore

    @State private var showUpNextDrawer = false
    @State private var drawerDragOffset: CGFloat = 0
    @State private var isStartingPlayback = true
    @State private var isMutedFallbackActive = false
    @State private var unmuteTrigger = 0
    @State private var forcePlayTrigger = 0
    @State private var loadingHideTask: Task<Void, Never>? = nil

    // Smart related approved videos: same channel & category first, then same category, then same channel, then other approved
    private var relatedVideos: [ManagedVideo] {
        let pool = store.approvedVideosForActiveChild.filter { $0.id != video.id }
        let currentCats = Set(video.categories)
        let scored = pool.map { candidate -> (video: ManagedVideo, score: Int) in
            var score = 0
            if candidate.channelId == video.channelId { score += 3 }
            if !currentCats.isDisjoint(with: candidate.categories) { score += 4 }
            return (candidate, score)
        }
        return scored
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.video.publishedText > rhs.video.publishedText
            }
            .prefix(15)
            .map { $0.video }
    }

    private var accent: Color { store.festiveTheme.accentColor }

    var body: some View {
        GeometryReader { geo in
            let safeW = max(1, geo.size.width)
            let safeH = max(1, geo.size.height)
            let isLandscape = safeW > safeH
            let topBarHeight: CGFloat = 52
            let portraitPlayerHeight = max(1, safeW * 9.0 / 16.0)
            let fullScreenWidth = max(1, safeW + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing)
            let fullScreenHeight = max(1, safeH + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)

            ZStack(alignment: .top) {
                Color.black.ignoresSafeArea()

                // 1. Portrait Details & Vertical Related Videos List (below portrait player)
                if !isLandscape {
                    portraitBody(topOffset: topBarHeight + portraitPlayerHeight)
                        .transition(.opacity)

                    portraitTopBar
                        .frame(height: topBarHeight)
                }

                // 2. SINGLE PERSISTENT PLAYER INSTANCE — NEVER DESTROYED ON PORTRAIT <-> LANDSCAPE ROTATION!
                ZStack {
                    SafeYouTubeIFramePlayer(
                        videoId: video.id,
                        startSeconds: store.activeResumeSeconds,
                        unmuteTrigger: unmuteTrigger,
                        forcePlayTrigger: forcePlayTrigger,
                        onPlaybackReady: {
                            scheduleLoadingDismiss(delaySeconds: 0.45)
                        },
                        onPlaybackStarted: { isMuted in
                            dismissLoadingImmediately()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isMutedFallbackActive = isMuted
                            }
                        },
                        onProgress: { sec in
                            store.updatePlaybackProgress(videoId: video.id, positionSeconds: sec, completed: false)
                        },
                        onEnded: {
                            store.updatePlaybackProgress(videoId: video.id, positionSeconds: 0, completed: true)
                            playNextRelated()
                        },
                        onSwipeUp: {
                            guard isLandscape, !relatedVideos.isEmpty else { return }
                            openLandscapeDrawer()
                        },
                        onSwipeDown: {
                            guard isLandscape, showUpNextDrawer else { return }
                            closeLandscapeDrawer()
                        }
                    )

                    // Smooth non-blocking loading cover while autoplay initializes (auto-hides fast)
                    if isStartingPlayback {
                        ZStack {
                            SafeThumbnailView(urls: video.thumbnailCandidateURLs, maxPixelSize: 1080)
                                .opacity(0.45)
                            Color.black.opacity(0.35)
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(.white)
                                .scaleEffect(1.25)
                        }
                        .clipped()
                        .onTapGesture {
                            forcePlayTrigger += 1
                            dismissLoadingImmediately()
                        }
                        .transition(.opacity)
                    }
                }
                .frame(
                    width: isLandscape ? fullScreenWidth : safeW,
                    height: isLandscape ? fullScreenHeight : portraitPlayerHeight
                )
                .offset(y: isLandscape ? -geo.safeAreaInsets.top : topBarHeight)
                .zIndex(2)

                // 3. Landscape Fullscreen Floating Controls + Swipe-Up/Down Related Videos Drawer
                if isLandscape {
                    landscapeFullscreenOverlay
                        .zIndex(5)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                beginLoadingState()
            }
            .onChange(of: video.id) { _ in
                beginLoadingState()
            }
            .onChange(of: isLandscape) { landscapeNow in
                if !landscapeNow {
                    showUpNextDrawer = false
                    drawerDragOffset = 0
                }
            }
            .onDisappear {
                loadingHideTask?.cancel()
            }
        }
    }

    // MARK: - Portrait Chrome & Vertical Related List

    private var portraitTopBar: some View {
        HStack(spacing: 10) {
            Button {
                store.closePlayer()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .bold))
                    Text(store.language == .vi ? "Quay lại" : "Back")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.14))
                .foregroundStyle(.white)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            if isMutedFallbackActive {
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
                store.toggleFavorite(video)
            } label: {
                Image(systemName: store.isFavorite(video.id) ? "heart.fill" : "heart")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(store.isFavorite(video.id) ? accent : .white)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.14))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
    }

    private var unmutePillButton: some View {
        Button {
            HapticFeedback.selectionChanged()
            unmuteTrigger += 1
            withAnimation(.easeOut(duration: 0.2)) {
                isMutedFallbackActive = false
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 12, weight: .bold))
                Text(store.language == .vi ? "Bật tiếng" : "Unmute")
                    .font(.system(.caption, design: .rounded).weight(.bold))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(accent)
            .foregroundStyle(.white)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func portraitBody(topOffset: CGFloat) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(video.title)
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Text(video.channelName)
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Image(systemName: video.primaryCategory.iconName)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(5)
                            .background(video.primaryCategory.accentColor.opacity(0.45))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)

                if !relatedVideos.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.caption)
                            .foregroundStyle(accent)
                        Text(store.language == .vi ? "Video liên quan" : "Related Videos")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    .padding(.horizontal, 16)

                    LazyVStack(spacing: 12) {
                        ForEach(relatedVideos) { nextVid in
                            Button {
                                store.playVideo(nextVid)
                            } label: {
                                HStack(spacing: 12) {
                                    Color(uiColor: .secondarySystemFill)
                                        .frame(width: 144, height: 81)
                                        .overlay(SafeThumbnailView(urls: nextVid.thumbnailCandidateURLs, maxPixelSize: 640))
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(nextVid.title)
                                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        HStack(spacing: 5) {
                                            Text(nextVid.channelName)
                                                .font(.system(.caption, design: .rounded))
                                                .foregroundStyle(.white.opacity(0.65))
                                                .lineLimit(1)
                                            Image(systemName: nextVid.primaryCategory.iconName)
                                                .font(.system(size: 9))
                                                .foregroundStyle(nextVid.primaryCategory.accentColor)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.bottom, 28)
                }
            }
        }
        .padding(.top, topOffset)
    }

    // MARK: - Landscape Fullscreen Floating Chrome & Swipe-Up / Swipe-Down Related Drawer

    private var landscapeFullscreenOverlay: some View {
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

            VStack(spacing: 0) {
                HStack(spacing: 10) {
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
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.58))
                        .foregroundStyle(.white)
                        .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 0.9))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    HStack(spacing: 8) {
                        if isMutedFallbackActive {
                            unmutePillButton
                        }

                        Button {
                            store.toggleFavorite(video)
                        } label: {
                            Image(systemName: store.isFavorite(video.id) ? "heart.fill" : "heart")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(store.isFavorite(video.id) ? accent : .white)
                                .frame(width: 34, height: 34)
                                .background(Color.black.opacity(0.58))
                                .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.9))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)

                        if !relatedVideos.isEmpty {
                            Button {
                                if showUpNextDrawer {
                                    closeLandscapeDrawer()
                                } else {
                                    openLandscapeDrawer()
                                }
                            } label: {
                                Image(systemName: showUpNextDrawer ? "chevron.down" : "rectangle.stack.fill")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(showUpNextDrawer ? accent : Color.black.opacity(0.58))
                                    .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.9))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                Spacer()

                if !showUpNextDrawer && !relatedVideos.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 10, weight: .black))
                        Image(systemName: "rectangle.stack.fill")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(.white.opacity(0.88))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.45))
                    .overlay(Capsule().stroke(Color.white.opacity(0.20), lineWidth: 0.8))
                    .clipShape(Capsule())
                    .padding(.bottom, 6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        openLandscapeDrawer()
                    }
                    .gesture(
                        DragGesture(minimumDistance: 10)
                            .onEnded { value in
                                if value.translation.height < -18 {
                                    openLandscapeDrawer()
                                }
                            }
                    )
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }

            if showUpNextDrawer && !relatedVideos.isEmpty {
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
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 18)
                    }
                    .padding(.top, 10)
                    .contentShape(Rectangle())

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(relatedVideos) { nextVid in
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
                                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(nextVid.isShortVideo ? accent : Color.black.opacity(0.75))
                                                    .foregroundStyle(.white)
                                                    .clipShape(Capsule())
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
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 14)
                    }
                }
                .background(
                    LinearGradient(
                        colors: [Color.black.opacity(0.78), Color.black.opacity(0.95)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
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

    private func beginLoadingState() {
        loadingHideTask?.cancel()
        isStartingPlayback = true
        isMutedFallbackActive = false
        // Guarantee loading cover never lingers past 2.2s even on slow networks
        scheduleLoadingDismiss(delaySeconds: 2.2)
    }

    private func scheduleLoadingDismiss(delaySeconds: Double) {
        loadingHideTask?.cancel()
        loadingHideTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                dismissLoadingImmediately()
            }
        }
    }

    private func dismissLoadingImmediately() {
        loadingHideTask?.cancel()
        if isStartingPlayback {
            withAnimation(.easeOut(duration: 0.22)) {
                isStartingPlayback = false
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

    private func playNextRelated() {
        if let first = relatedVideos.first {
            store.playVideo(first)
        } else {
            store.playNextApprovedVideo(after: video)
        }
    }
}
