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

// MARK: - Persistent Official YouTube IFrame Player (Zero-Reload Rotation + Instant Video Switch)

struct SafeYouTubeIFramePlayer: UIViewRepresentable {
    let videoId: String
    let startSeconds: Int
    let onProgress: (Int) -> Void
    let onEnded: () -> Void
    let onSwipeUp: () -> Void
    let onSwipeDown: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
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

        let swipeUp = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSwipeUp))
        swipeUp.direction = .up
        swipeUp.delegate = context.coordinator
        webView.addGestureRecognizer(swipeUp)

        let swipeDown = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSwipeDown))
        swipeDown.direction = .down
        swipeDown.delegate = context.coordinator
        webView.addGestureRecognizer(swipeDown)

        context.coordinator.load(videoId: videoId, startSeconds: startSeconds, in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onProgress = onProgress
        context.coordinator.onEnded = onEnded
        context.coordinator.onSwipeUp = onSwipeUp
        context.coordinator.onSwipeDown = onSwipeDown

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
        private static let containerHost = "bapbotv.local"
        private static let containerURL = URL(string: "https://bapbotv.local")

        var currentVideoID: String = ""
        private var isPlayerReady: Bool = false
        var onProgress: (Int) -> Void
        var onEnded: () -> Void
        var onSwipeUp: () -> Void
        var onSwipeDown: () -> Void

        init(
            onProgress: @escaping (Int) -> Void,
            onEnded: @escaping () -> Void,
            onSwipeUp: @escaping () -> Void,
            onSwipeDown: @escaping () -> Void
        ) {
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

            let html = """
            <!DOCTYPE html>
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">
            <style>
              * { box-sizing: border-box; margin: 0; padding: 0; }
              html, body { width: 100vw; height: 100vh; background: #000; overflow: hidden; }
              #player, iframe { position: fixed; inset: 0; width: 100vw !important; height: 100vh !important; border: 0; }
            </style>
            </head>
            <body>
              <div id="player"></div>
              <script src="https://www.youtube.com/iframe_api"></script>
              <script>
                var player = null;
                var timer = null;
                function postMsg(obj) {
                  try { window.webkit.messageHandlers.bapBoPlayer.postMessage(obj); } catch (e) {}
                }
                function syncPlayerViewport() {
                  if (player && typeof player.setSize === 'function') {
                    try { player.setSize(window.innerWidth, window.innerHeight); } catch (e) {}
                  }
                }
                window.bapBoLoadVideo = function(vid, startSec) {
                  if (player && typeof player.loadVideoById === 'function') {
                    player.loadVideoById({ videoId: vid, startSeconds: startSec || 0 });
                    syncPlayerViewport();
                  }
                };
                window.addEventListener('resize', syncPlayerViewport);
                window.addEventListener('orientationchange', function() {
                  setTimeout(syncPlayerViewport, 60);
                  setTimeout(syncPlayerViewport, 240);
                });
                function onYouTubeIframeAPIReady() {
                  player = new YT.Player('player', {
                    host: 'https://www.youtube-nocookie.com',
                    width: window.innerWidth,
                    height: window.innerHeight,
                    videoId: '\(videoId)',
                    playerVars: {
                      autoplay: 1,
                      playsinline: 1,
                      enablejsapi: 1,
                      rel: 0,
                      modestbranding: 1,
                      fs: 1,
                      start: \(safeStart)
                    },
                    events: {
                      onReady: function(e) {
                        syncPlayerViewport();
                        postMsg({ type: 'ready' });
                        e.target.playVideo();
                        if (timer) clearInterval(timer);
                        timer = setInterval(function() {
                          if (player && typeof player.getCurrentTime === 'function') {
                            var t = Math.floor(player.getCurrentTime() || 0);
                            if (t > 0) postMsg({ type: 'progress', seconds: t });
                          }
                        }, 5000);
                      },
                      onStateChange: function(e) {
                        if (e.data === 0) {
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

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let type = body["type"] as? String else { return }
            DispatchQueue.main.async {
                if type == "ready" {
                    self.isPlayerReady = true
                } else if type == "progress", let sec = body["seconds"] as? Int {
                    self.onProgress(sec)
                } else if type == "ended" {
                    self.onEnded()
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
            if scheme == "https" && host == Self.containerHost {
                decisionHandler(.allow)
                return
            }
            let isEmbed = scheme == "https"
                && (host == "www.youtube-nocookie.com" || host == "youtube-nocookie.com" || host == "www.youtube.com")
                && (path.hasPrefix("/embed/") || path.hasPrefix("/iframe_api"))

            decisionHandler(isEmbed ? .allow : .cancel)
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

// MARK: - Seamless Adaptive Player Overlay (Continuous Rotation + Landscape Swipe-Up/Down Related Drawer)

struct KidsPlayerOverlay: View {
    let video: ManagedVideo
    @ObservedObject var store: KidsTubeStore

    @State private var showUpNextDrawer = false
    @State private var drawerDragOffset: CGFloat = 0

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
            let isLandscape = geo.size.width > geo.size.height
            let topBarHeight: CGFloat = 52
            let portraitPlayerHeight = geo.size.width * 9.0 / 16.0
            let fullScreenWidth = geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
            let fullScreenHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom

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
                SafeYouTubeIFramePlayer(
                    videoId: video.id,
                    startSeconds: store.activeResumeSeconds,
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
                .frame(
                    width: isLandscape ? fullScreenWidth : geo.size.width,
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
            .onChange(of: isLandscape) { landscapeNow in
                if !landscapeNow {
                    showUpNextDrawer = false
                    drawerDragOffset = 0
                }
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
                                        .overlay(SafeThumbnailView(url: nextVid.thumbnailURL))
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
            // Tap or swipe down on dark backdrop scrim to dismiss drawer when open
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
                // Minimal Top Corners Bar (Back & Favorite)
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

                // Bottom Swipe-Up Pill Hint when Drawer is Hidden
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

            // Interactive Slide-Up / Swipe-Down Related Videos Drawer
            if showUpNextDrawer && !relatedVideos.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    // Drag Grabber Pill + Title Header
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
                                            .overlay(SafeThumbnailView(url: nextVid.thumbnailURL))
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
