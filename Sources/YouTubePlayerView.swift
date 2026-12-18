import SwiftUI
import WebKit

// MARK: - Compliant Official YouTube IFrame Player (Auto-Next Approved Queue + Safe Navigation Lock)

struct SafeYouTubeIFramePlayer: UIViewRepresentable {
    let videoId: String
    let startSeconds: Int
    let onProgress: (Int) -> Void
    let onEnded: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onProgress: onProgress, onEnded: onEnded)
    }

    func makeUIView(context: Context) -> WKWebView {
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
        controller.add(context.coordinator, name: "kidstubePlayer")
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

        context.coordinator.load(videoId: videoId, startSeconds: startSeconds, in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onProgress = onProgress
        context.coordinator.onEnded = onEnded
        if context.coordinator.currentVideoID != videoId {
            context.coordinator.load(videoId: videoId, startSeconds: startSeconds, in: webView)
        }
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "kidstubePlayer")
        webView.loadHTMLString("", baseURL: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private static let containerHost = "kidstube.local"
        private static let containerURL = URL(string: "https://kidstube.local")!

        var currentVideoID: String = ""
        var onProgress: (Int) -> Void
        var onEnded: () -> Void

        init(onProgress: @escaping (Int) -> Void, onEnded: @escaping () -> Void) {
            self.onProgress = onProgress
            self.onEnded = onEnded
        }

        func load(videoId: String, startSeconds: Int, in webView: WKWebView) {
            guard YouTubeValidator.isValidVideoID(videoId) else { return }
            currentVideoID = videoId
            let safeStart = max(0, startSeconds)

            let html = """
            <!DOCTYPE html>
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>
              * { box-sizing: border-box; margin: 0; padding: 0; }
              html, body, #player { width: 100%; height: 100%; background: #000; overflow: hidden; }
            </style>
            </head>
            <body>
              <div id="player"></div>
              <script src="https://www.youtube.com/iframe_api"></script>
              <script>
                var player;
                var timer = null;
                function postMsg(obj) {
                  try { window.webkit.messageHandlers.kidstubePlayer.postMessage(obj); } catch (e) {}
                }
                function onYouTubeIframeAPIReady() {
                  player = new YT.Player('player', {
                    host: 'https://www.youtube-nocookie.com',
                    width: '100%',
                    height: '100%',
                    videoId: '\(videoId)',
                    playerVars: {
                      autoplay: 1,
                      playsinline: 1,
                      rel: 0,
                      modestbranding: 1,
                      fs: 1,
                      start: \(safeStart)
                    },
                    events: {
                      onReady: function(e) {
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
                if type == "progress", let sec = body["seconds"] as? Int {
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

// MARK: - Full-Screen Adaptive Player Overlay (iPhone Portrait/Landscape & iPad)

struct KidsPlayerOverlay: View {
    let video: ManagedVideo
    @ObservedObject var store: KidsTubeStore
    @State private var showUpNextDrawer = false

    private var upNextVideos: [ManagedVideo] {
        let base = store.filteredKidsVideos.isEmpty ? store.approvedVideosForActiveChild : store.filteredKidsVideos
        return Array(base.filter { $0.id != video.id }.prefix(12))
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            if isLandscape {
                ZStack {
                    Color.black.ignoresSafeArea()

                    SafeYouTubeIFramePlayer(
                        videoId: video.id,
                        startSeconds: store.activeResumeSeconds,
                        onProgress: { sec in
                            store.updatePlaybackProgress(videoId: video.id, positionSeconds: sec, completed: false)
                        },
                        onEnded: {
                            store.updatePlaybackProgress(videoId: video.id, positionSeconds: 0, completed: true)
                            store.playNextApprovedVideo(after: video)
                        }
                    )
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea(.all, edges: .vertical)

                    VStack {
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
                                .background(Color.black.opacity(0.66))
                                .foregroundStyle(.white)
                                .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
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
                                        .foregroundStyle(store.isFavorite(video.id) ? BrandPalette.red : .white)
                                        .frame(width: 34, height: 34)
                                        .background(Color.black.opacity(0.66))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)

                                if !upNextVideos.isEmpty {
                                    Button {
                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                            showUpNextDrawer.toggle()
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: showUpNextDrawer ? "chevron.down" : "rectangle.stack.fill")
                                                .font(.system(size: 12, weight: .bold))
                                            Text(store.language == .vi ? "Tiếp theo" : "Up Next")
                                                .font(.system(.caption, design: .rounded).weight(.bold))
                                        }
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 8)
                                        .background(showUpNextDrawer ? BrandPalette.red : Color.black.opacity(0.68))
                                        .foregroundStyle(.white)
                                        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)

                        Spacer()

                        if showUpNextDrawer && !upNextVideos.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(video.title)
                                        .font(.system(.footnote, design: .rounded).weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Spacer()
                                    Button {
                                        withAnimation(.easeOut(duration: 0.2)) { showUpNextDrawer = false }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.white.opacity(0.75))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 16)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(upNextVideos) { nextVid in
                                            Button {
                                                showUpNextDrawer = false
                                                store.playVideo(nextVid)
                                            } label: {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Color(uiColor: .secondarySystemFill)
                                                        .frame(width: 156, height: 88)
                                                        .overlay(SafeThumbnailView(url: nextVid.thumbnailURL))
                                                        .clipped()
                                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                                    Text(nextVid.title)
                                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                                        .foregroundStyle(.white)
                                                        .lineLimit(1)
                                                        .frame(width: 156, alignment: .leading)
                                                }
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                }
                            }
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    colors: [Color.black.opacity(0), Color.black.opacity(0.92)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                }
            } else {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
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

                        Text(formatRemaining(store.remainingSecondsToday))
                            .font(.system(.caption, design: .rounded).weight(.bold))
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
                                .foregroundStyle(store.isFavorite(video.id) ? BrandPalette.red : .white)
                                .frame(width: 36, height: 36)
                                .background(Color.white.opacity(0.14))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                    SafeYouTubeIFramePlayer(
                        videoId: video.id,
                        startSeconds: store.activeResumeSeconds,
                        onProgress: { sec in
                            store.updatePlaybackProgress(videoId: video.id, positionSeconds: sec, completed: false)
                        },
                        onEnded: {
                            store.updatePlaybackProgress(videoId: video.id, positionSeconds: 0, completed: true)
                            store.playNextApprovedVideo(after: video)
                        }
                    )
                    .frame(width: geo.size.width, height: geo.size.width * 9.0 / 16.0)
                    .background(Color.black)
                    .layoutPriority(1)

                    ScrollView {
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
                                    Text("•")
                                        .foregroundStyle(.white.opacity(0.5))
                                    Text(video.primaryCategory.title(lang: store.language))
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(video.primaryCategory.accentColor.opacity(0.28))
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 14)

                            if !upNextVideos.isEmpty {
                                Text(store.language == .vi ? "Video đã duyệt tiếp theo" : "Up Next (Approved)")
                                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .padding(.horizontal, 16)

                                LazyVStack(spacing: 12) {
                                    ForEach(upNextVideos) { nextVid in
                                        Button {
                                            store.playVideo(nextVid)
                                        } label: {
                                            HStack(spacing: 12) {
                                                Color(uiColor: .secondarySystemFill)
                                                    .frame(width: 144, height: 81)
                                                    .overlay(SafeThumbnailView(url: nextVid.thumbnailURL))
                                                    .clipped()
                                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                                VStack(alignment: .leading, spacing: 5) {
                                                    Text(nextVid.title)
                                                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                                        .foregroundStyle(.white)
                                                        .lineLimit(2)
                                                        .multilineTextAlignment(.leading)

                                                    Text(nextVid.channelName)
                                                        .font(.system(.caption, design: .rounded))
                                                        .foregroundStyle(.white.opacity(0.65))
                                                        .lineLimit(1)
                                                }
                                                Spacer(minLength: 0)
                                            }
                                            .padding(.horizontal, 16)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.bottom, 24)
                            }
                        }
                    }
                }
                .background(Color.black.ignoresSafeArea())
            }
        }
    }

    private func formatRemaining(_ seconds: Int) -> String {
        let m = max(0, seconds / 60)
        return store.language == .vi ? "Còn \(m) phút" : "\(m)m left"
    }
}
