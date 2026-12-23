# BapBoTV (KidTube-Safe) Project Chart

## Platform & Stack
- Platforms: iOS 15.0+ (iPhone) and iPadOS 15.0+ (iPad, Split View, Portrait & Landscape)
- Stack: Native SwiftUI + UIKit bridges (`WKWebView`, `PHPickerViewController`, `AppOrientationDelegate`), Swift 5.9, XcodeGen (`project.yml`), Codemagic CI (`codemagic.yaml`)
- Zero external third-party SDK dependencies (native CryptoKit, MultipeerConnectivity, AVFoundation, LocalAuthentication, ImageIO)

## Top User Tasks
1. Kids Mode: Browse approved Home/Categories/Channels/Favorites/History feeds, filter/search safely, and watch YouTube videos with zero clutter, instant double-tap seek, swipe-down mini-player, child touch lock, and iPad Theater Split / Fullscreen toggle.
2. Parent Mode: Unlock via native 3x4 PIN keypad or Face ID / Touch ID; manage approved channels, playlists, video moderation, child profiles (Chibi portraits, Photos library, daily screen-time limits), themes, and encrypted multi-device Family Sync (Wi-Fi LAN + optional Supabase HTTPS Cloud).

## Real Brand Decisions (Do Not Remove or Dilute)
- Brand name: `Bắp Bơ TV` (`CFBundleDisplayName`), `BapBoAvatar`, `BapBoWordmark`.
- Family Chibi portraits (`ProfileChibiBap`, `ProfileChibiBo`, `ProfileChibiDad` @1x/@2x/@3x).
- 8 Festive Themes (`classic`, `christmas`, `tet`, `midAutumn`, `ocean`, `space`, `superhero`, `dinosaur`) with synchronized `ThemedLoadingIndicator`, `FestiveHeaderGarland`, `FestiveBackdropAtmosphere`, `FestiveParticlesOverlay`, and 8 Home Screen AppIcons.

## Accepted Exceptions
- Floating 1-layer `.ultraThinMaterial` bottom navigation dock on iPhone (user explicitly chose to keep swipeable floating dock instead of switching to stock `TabView`).
- Hybrid AppIcon architecture: 1 primary `1024x1024` opaque PNG in `Assets.xcassets` + 7 lightweight `CFBundleAlternateIcons` (`120x120 @2x` & `180x180 @3x`) in `AlternateIcons/` to save >90% alternate icon size while keeping all 8 Home Screen icons switchable.
- Settings card intentionally hides internal Build number (`CFBundleVersion`) and displays clean `v4.0.0` marketing version only.
- `sparkles` SF Symbol is retained ONLY for festive falling-particles toggles/indicators (replaced everywhere else with semantic symbols).

## Standing Engineering & UI/UX Guardrails
- Target-level Release size optimization (`-Osize`, `wholemodule`, `GCC_OPTIMIZATION_LEVEL: s`, `STRIP_SWIFT_SYMBOLS`, `ASSETCATALOG_COMPILER_OPTIMIZATION: space`, `-configuration Release`, `zip -9qry`).
- Zero sibling `.sheet()` modifiers on any view node (single unified `.sheet(item:)` enum per view for iOS/iPadOS 15 stability).
- Strict width-locking and `.clipped()` on iPadOS Layer 4 split/sidebar and all 5 tab `ScrollView`s; outer root `ZStack` remains unclipped for edge-to-edge landscape fullscreen across Dynamic Island.
- Minimum `44x44 pt` hit targets on interactive controls, 100% bilingual Vietnamese/English VoiceOver `.accessibilityLabel` coverage, and explicit `Color.primary` / `Color.secondary` inside `.foregroundStyle` ternaries.
- Embedded `WKWebView` keeps outer YT shell warm, uses `preferredContentMode = .mobile`, direct HTML5 `<video>` command bridge (`__bapBoDirectCmd`), warm switching with 1.4s clean-iframe fallback, `webViewWebContentProcessDidTerminate` recovery, and MainActor-safe `AVAudioSession` interruption/route observers.
- Zero `DateFormatter()` and zero raw `ProgressView()` instances across all 11 Swift files (value-type `Calendar` formatting + theme-synchronized `ThemedLoadingIndicator` everywhere).
- Strict `isTrustedYouTubeHost` allowlist, bounded network/XML/image payload ceilings (3 MB sync / 6 MB HTML / 12 MB image), O(1) precomputed Favorites/History/CategoryWatchStats caches, Equatable `FestiveVideoCardFrameOverlay` & `KidsTubeBrandMark`, and `deinit` resource cleanup on every controller/engine.
