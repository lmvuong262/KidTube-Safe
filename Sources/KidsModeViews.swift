import SwiftUI
import UIKit

// MARK: - Scroll Offset Tracker for Full-Content Immersion Mode (iOS 15+ Safe)

private struct KidsScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct ScrollOffsetAnchor: View {
    var body: some View {
        GeometryReader { proxy in
            Color.clear.preference(
                key: KidsScrollOffsetKey.self,
                value: proxy.frame(in: .named("kidsScrollSpace")).minY
            )
        }
        .frame(height: 1)
    }
}

private struct KidsPullToRefreshModifier: ViewModifier {
    let onRefresh: @MainActor () async -> Void

    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.refreshable {
                await MainActor.run {
                    HapticFeedback.impactLight()
                }
                await onRefresh()
            }
        } else {
            content
        }
    }
}

// MARK: - Modern Visual Kids Mode Shell (Full-Content Scroll + Festive Themes + iOS/iPadOS 15+)

struct KidsTubeRootView: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showParentGate = false
    @State private var showParentDashboard = false
    @State private var pendingParentProfileSwitchId: String? = nil
    @State private var showSearchBar = false
    @State private var showChildSwitcher = false
    @State private var showThemePicker = false

    // Full-content scroll immersion state
    @State private var isChromeHidden = false
    @State private var lastScrollY: CGFloat = 0
    @State private var isPadSidebarCollapsed = false
    @State private var homeDisplayLimit = 48
    @State private var pullDownDistance: CGFloat = 0
    @State private var pullRefreshArmed: Bool = false

    // Swipeable bottom navigation bar state
    @Namespace private var bottomNavNamespace
    @State private var navDragStartTab: KidsTab? = nil
    @State private var navDidScrubChange = false
    @State private var navIsDragging = false

    private var isPadRegular: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .regular
    }

    private var isCompactHeight: Bool {
        verticalSizeClass == .compact
    }

    private var activeAccent: Color {
        store.festiveTheme.accentColor
    }

    private var readableAccent: Color {
        store.festiveTheme.readableAccentColor(for: colorScheme)
    }

    private var shouldAnimateParticles: Bool {
        store.themeEffectsEnabled
            && store.festiveTheme.hasParticles
            && !reduceMotion
            && !ProcessInfo.processInfo.isLowPowerModeEnabled
            && store.activeVideo == nil
            && !store.isTimeLimitLocked
            && !showParentGate
            && !showParentDashboard
            && !showThemePicker
            && !showChildSwitcher
            && scenePhase == .active
    }

    var body: some View {
        GeometryReader { geo in
            let usePadSplit = isPadRegular && geo.size.width >= 740
            let sidebarWidth: CGFloat = (usePadSplit && !isPadSidebarCollapsed) ? 212 : 0

            ZStack {
                // In-Bounds 320x180 Warmup Anchor (strictly behind opaque Layer 1 backdrop so WebKit never throttles pre-warming!)
                PersistentPlayerWarmupAnchor(seedVideoId: store.approvedVideosForActiveChild.first?.id)
                    .frame(width: 320, height: 180)
                    .opacity(0.01)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                // Layer 1: Themed Ambient Gradient Backdrop
                store.festiveTheme.backgroundGradient(for: colorScheme)
                    .ignoresSafeArea()

                // Layer 2: Seasonal Backdrop Artwork (Moon, Branches, Waves, Nebula — behind cards)
                FestiveBackdropAtmosphere(theme: store.festiveTheme)

                // Layer 3: Realistic Falling / Floating Effects STRICTLY BEHIND Video Cards!
                FestiveParticlesOverlay(theme: store.festiveTheme, isActive: shouldAnimateParticles)

                // Layer 4: Main Content Layer (Opaque Cards Sit Cleanly Above Effects)
                if usePadSplit {
                    HStack(spacing: 0) {
                        if !isPadSidebarCollapsed {
                            iPadSidebar
                                .transition(.move(edge: .leading).combined(with: .opacity))
                            Divider().opacity(0.35)
                        }
                        mainContentColumn(availableWidth: geo.size.width - sidebarWidth, usePadSplit: true)
                    }
                } else {
                    mainContentColumn(availableWidth: geo.size.width, usePadSplit: false)
                }

                // Floating iPhone Bottom Capsule Navigation Bar (remains visible when video is minimized to corner!)
                let showFloatingDock = !usePadSplit && !isCompactHeight && !isChromeHidden
                    && (store.activeVideo == nil || store.isPlayerMinimized)
                    && !store.isTimeLimitLocked

                if showFloatingDock {
                    VStack {
                        Spacer()
                        floatingBottomNavBar
                            .padding(.horizontal, 16)
                            .padding(.bottom, 8)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(4)
                }

                if store.isTimeLimitLocked {
                    TimeLimitLockedView(store: store) {
                        showParentGate = true
                    }
                    .transition(.opacity)
                    .zIndex(10)
                }

                if let video = store.activeVideo {
                    KidsPlayerOverlay(
                        video: video,
                        store: store,
                        containerSize: geo.size,
                        safeAreaInsets: geo.safeAreaInsets,
                        bottomDockVisible: showFloatingDock,
                        isPad: usePadSplit
                    )
                    .transition(.opacity)
                    .zIndex(15)
                }

                if let toast = store.toastMessage {
                    VStack {
                        Spacer()
                        HStack(spacing: 8) {
                            Image(systemName: store.toastIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            Text(toast)
                                .font(.system(.footnote, design: .rounded).weight(.bold))
                                .lineLimit(2)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(store.toastIsError ? BrandPalette.red : Color(uiColor: .label).opacity(0.92))
                        .foregroundStyle(store.toastIsError ? Color.white : Color(uiColor: .systemBackground))
                        .clipShape(Capsule())
                        .shadow(color: Color.black.opacity(0.18), radius: 8, y: 4)
                        .padding(.bottom, (!usePadSplit && !isChromeHidden) ? 74 : 22)
                    }
                    .zIndex(25)
                }
            }
        }
        .preferredColorScheme(store.themeMode.colorScheme)
        .onChange(of: store.searchQuery) { query in
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && store.selectedTab != .home && store.selectedTab != .channels {
                withAnimation(.easeInOut(duration: 0.18)) {
                    store.selectedTab = .home
                    store.selectedChannelId = nil
                    store.selectedPlaylistId = nil
                }
            }
            if store.isActiveProfileParent {
                store.triggerParentLiveSearch(immediate: false)
            }
        }
        .sheet(isPresented: $showParentGate) {
            ParentAuthGateSheet(store: store) {
                showParentGate = false
                if let targetParentId = pendingParentProfileSwitchId {
                    pendingParentProfileSwitchId = nil
                    store.switchActiveChild(targetParentId)
                } else {
                    showParentDashboard = true
                }
            }
        }
        .onChange(of: showParentGate) { isOpen in
            if !isOpen {
                pendingParentProfileSwitchId = nil
            }
        }
        .sheet(isPresented: $showParentDashboard) {
            ParentDashboardSheet(store: store)
        }
        .sheet(isPresented: $showChildSwitcher) {
            ChildProfileSwitcherSheet(store: store) { targetParentId in
                showChildSwitcher = false
                pendingParentProfileSwitchId = targetParentId
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                    showParentGate = true
                }
            }
        }
        .sheet(isPresented: $showThemePicker) {
            FestiveThemePickerSheet(store: store)
        }
    }

    // MARK: - Scroll Immersion Handler (Smooth Hysteresis, Zero Flicker)

    private func handleScrollOffset(_ offset: CGFloat) {
        guard !showSearchBar else {
            if isChromeHidden {
                withAnimation(.easeOut(duration: 0.22)) { isChromeHidden = false }
            }
            lastScrollY = offset
            return
        }

        if offset >= 0 {
            if isChromeHidden {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    isChromeHidden = false
                }
            }
            if #unavailable(iOS 16.0) {
                let clampedPull = min(offset, 110)
                if abs(clampedPull - pullDownDistance) >= 2 || (clampedPull <= 2 && pullDownDistance > 0) {
                    pullDownDistance = clampedPull <= 2 ? 0 : clampedPull
                }
                if offset >= 48 && !pullRefreshArmed && !store.isSyncing {
                    pullRefreshArmed = true
                    HapticFeedback.impactLight()
                    homeDisplayLimit = 48
                    store.pullToRefreshFeed()
                } else if offset <= 10 && pullRefreshArmed {
                    pullRefreshArmed = false
                }
            }
            lastScrollY = 0
            return
        }
        if pullDownDistance > 0 { pullDownDistance = 0 }
        if pullRefreshArmed { pullRefreshArmed = false }
        let delta = offset - lastScrollY
        if abs(delta) < 8 { return }

        if delta < -14 && offset < -48 && !isChromeHidden {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                isChromeHidden = true
            }
        } else if (delta > 14 || offset > -18) && isChromeHidden {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                isChromeHidden = false
            }
        }
        lastScrollY = offset
    }

    private func resetChromeForTabSwitch() {
        lastScrollY = 0
        pullDownDistance = 0
        pullRefreshArmed = false
        if isChromeHidden {
            withAnimation(.easeOut(duration: 0.22)) {
                isChromeHidden = false
            }
        }
    }

    @ViewBuilder
    private var pullToRefreshHeader: some View {
        let isPulling = pullDownDistance > 12
        let isReady = pullDownDistance >= 48 || pullRefreshArmed
        if store.isSyncing || isPulling {
            HStack(spacing: 8) {
                if store.isSyncing {
                    ThemedLoadingIndicator(theme: store.festiveTheme, size: 22)
                    Text(store.language == .vi ? "Đang làm mới video..." : "Refreshing videos...")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(readableAccent)
                } else {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(readableAccent)
                        .rotationEffect(.degrees(isReady ? 180 : 0))
                        .animation(.spring(response: 0.22, dampingFraction: 0.8), value: isReady)
                    Text(
                        isReady
                            ? (store.language == .vi ? "Đang kích hoạt làm mới..." : "Refreshing...")
                            : (store.language == .vi ? "Kéo xuống để làm mới" : "Pull down to refresh")
                    )
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Color(uiColor: .systemBackground).opacity(0.92))
            .overlay(
                Capsule().stroke(readableAccent.opacity(0.32), lineWidth: 1.0)
            )
            .clipShape(Capsule())
            .shadow(color: Color.black.opacity(0.08), radius: 5, y: 2)
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
        }
    }

    // MARK: - Sleek Visual iPad Sidebar

    private var iPadSidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                KidsTubeBrandMark(compact: false, theme: store.festiveTheme)
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        isPadSidebarCollapsed = true
                    }
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Color(uiColor: .secondarySystemFill))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            // Active Child Pill
            Button {
                showChildSwitcher = true
            } label: {
                HStack(spacing: 10) {
                    ChildAvatarBadge(child: store.activeChild, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.activeChild.nickname)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Image(systemName: store.isActiveProfileParent ? "infinity" : "clock.fill")
                                .font(.system(size: 10, weight: .bold))
                            Text(
                                store.isActiveProfileParent
                                    ? (store.language == .vi ? "Phụ huynh" : "Parent")
                                    : formatLimitShort(max(0, store.remainingSecondsToday / 60))
                            )
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(readableAccent)
                    }
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .padding(9)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)

            // Navigation Items
            VStack(spacing: 4) {
                ForEach(KidsTab.allCases) { tab in
                    let active = store.selectedTab == tab
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.selectedTab = tab
                            if tab == .home { store.selectedChannelId = nil; store.selectedPlaylistId = nil }
                            resetChromeForTabSwitch()
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: tab.iconName)
                                .font(.system(size: 16, weight: .bold))
                                .frame(width: 24)
                            Text(tab.title(lang: store.language, isParent: store.isActiveProfileParent))
                                .font(.system(.subheadline, design: .rounded).weight(active ? .bold : .semibold))
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(active ? readableAccent.opacity(colorScheme == .dark ? 0.22 : 0.14) : Color.clear)
                        .foregroundStyle(active ? readableAccent : Color.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            // Quick Visual Theme + Parent Lock Row
            HStack(spacing: 8) {
                Button {
                    showThemePicker = true
                } label: {
                    Image(systemName: store.festiveTheme.iconName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(
                            LinearGradient(
                                colors: store.festiveTheme.previewGradientColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    showParentGate = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                        Text(store.language == .vi ? "Phụ huynh" : "Parents")
                            .font(.system(.footnote, design: .rounded).weight(.bold))
                        Spacer(minLength: 0)
                        if !store.pendingVideos.isEmpty {
                            Text("\(store.pendingVideos.count)")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(activeAccent)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 42)
                    .background(readableAccent.opacity(colorScheme == .dark ? 0.20 : 0.12))
                    .foregroundStyle(readableAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 16)
        }
        .frame(width: 212)
        .background(.regularMaterial)
    }

    // MARK: - Main Content Column with Auto-Hiding Header

    private func mainContentColumn(availableWidth: CGFloat, usePadSplit: Bool) -> some View {
        VStack(spacing: 0) {
            if !isChromeHidden {
                compactTopHeader(availableWidth: availableWidth, usePadSplit: usePadSplit)
                    .transition(.move(edge: .top).combined(with: .opacity))

                if showSearchBar && !usePadSplit {
                    searchFieldRow
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                // Compact horizontal tab bar when iPhone is rotated to landscape (replaces hidden bottom dock)
                if !usePadSplit && isCompactHeight {
                    compactLandscapeTabStrip
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }

            ZStack(alignment: .topTrailing) {
                Group {
                    switch store.selectedTab {
                    case .home:
                        homeFeed(width: availableWidth, usePadSplit: usePadSplit)
                    case .categories:
                        categoriesDirectoryView(width: availableWidth, usePadSplit: usePadSplit)
                    case .channels:
                        channelsDirectoryView(width: availableWidth, usePadSplit: usePadSplit)
                    case .favorites:
                        favoritesView(width: availableWidth, usePadSplit: usePadSplit)
                    case .history:
                        historyView(width: availableWidth, usePadSplit: usePadSplit)
                    }
                }
                .coordinateSpace(name: "kidsScrollSpace")
                .onPreferenceChange(KidsScrollOffsetKey.self) { val in
                    handleScrollOffset(val)
                }

                // Subtle floating reveal button when chrome is hidden in Full-Content Mode
                if isChromeHidden {
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            isChromeHidden = false
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .black))
                            .foregroundStyle(.primary)
                            .frame(width: 34, height: 34)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.12), radius: 5, y: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                    .padding(.trailing, 14)
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Minimal Icon-Forward Top Header

    private func compactTopHeader(availableWidth: CGFloat, usePadSplit: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: usePadSplit ? 8 : 6) {
            if usePadSplit && isPadSidebarCollapsed {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        isPadSidebarCollapsed = false
                    }
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            if !usePadSplit || isPadSidebarCollapsed {
                Button {
                    store.selectedTab = .home
                    store.selectedCategory = .all
                    store.selectedChannelId = nil
                    store.selectedPlaylistId = nil
                    store.searchQuery = ""
                    homeDisplayLimit = 48
                } label: {
                    KidsTubeBrandMark(compact: isCompactHeight || availableWidth < 340, narrow: availableWidth < 390, theme: store.festiveTheme)
                }
                .buttonStyle(.plain)
            }

            if usePadSplit {
                // Clean visual search capsule on iPad
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(
                        store.isActiveProfileParent
                            ? (store.language == .vi ? "Tìm mọi video & kênh YouTube..." : "Search all YouTube videos & channels...")
                            : (store.language == .vi ? "Tìm video..." : "Search..."),
                        text: $store.searchQuery
                    )
                    .font(.system(.subheadline, design: .rounded))
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .submitLabel(.search)
                    .onSubmit {
                        if store.isActiveProfileParent { store.triggerParentLiveSearch(immediate: true) }
                    }

                    if !store.searchQuery.isEmpty {
                        Button { store.searchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: 380)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(Capsule())

                Spacer(minLength: 6)
            } else {
                Spacer(minLength: 4)

                // Child Avatar Quick Switcher
                Button {
                    showChildSwitcher = true
                } label: {
                    ChildAvatarBadge(child: store.activeChild, size: 32)
                        .overlay(Circle().stroke(readableAccent.opacity(0.60), lineWidth: 1.6))
                }
                .buttonStyle(.plain)

                // Search Icon Button
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        showSearchBar.toggle()
                        if !showSearchBar { store.searchQuery = "" }
                    }
                } label: {
                    Image(systemName: showSearchBar ? "xmark" : "magnifyingglass")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(showSearchBar ? .white : .primary)
                        .frame(width: 32, height: 32)
                        .background(showSearchBar ? activeAccent : Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            // Theme Picker Icon Button (vibrant gradient)
            if !usePadSplit || isPadSidebarCollapsed {
                Button {
                    showThemePicker = true
                } label: {
                    Image(systemName: store.festiveTheme.iconName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(
                            LinearGradient(
                                colors: store.festiveTheme.previewGradientColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            // Refresh Icon Button (Live Sync + Fresh Discovery Feed Rotation)
            Button {
                HapticFeedback.impactLight()
                homeDisplayLimit = 48
                Task {
                    await store.pullToRefreshFeedAsync()
                }
            } label: {
                Group {
                    if store.isSyncing {
                        ThemedLoadingIndicator(theme: store.festiveTheme, size: 22)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }
                .frame(width: 32, height: 32)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(Circle())
            }
            .buttonStyle(.plain)

            // Parent Lock Button (on iPhone or collapsed iPad sidebar)
            if !usePadSplit || isPadSidebarCollapsed {
                Button {
                    showParentGate = true
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(readableAccent)
                            .frame(width: 32, height: 32)
                            .background(readableAccent.opacity(colorScheme == .dark ? 0.22 : 0.14))
                            .clipShape(Circle())

                        if !store.pendingVideos.isEmpty {
                            Circle()
                                .fill(activeAccent)
                                .frame(width: 9, height: 9)
                                .offset(x: 2, y: -2)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
            .padding(.horizontal, 12)
            .padding(.top, isCompactHeight ? 6 : 8)
            .padding(.bottom, store.festiveTheme == .classic ? (isCompactHeight ? 6 : 8) : 4)

            if store.festiveTheme == .classic {
                Divider().opacity(0.18)
            } else {
                FestiveHeaderGarland(theme: store.festiveTheme)
            }
        }
        .background(.regularMaterial)
    }

    private var searchFieldRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(
                store.isActiveProfileParent
                    ? (store.language == .vi ? "Tìm mọi video & kênh YouTube..." : "Search all YouTube videos & channels...")
                    : (store.language == .vi ? "Tìm video..." : "Search videos..."),
                text: $store.searchQuery
            )
            .font(.system(.subheadline, design: .rounded))
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
            .submitLabel(.search)
            .onSubmit {
                if store.isActiveProfileParent { store.triggerParentLiveSearch(immediate: true) }
            }

            if !store.searchQuery.isEmpty {
                Button { store.searchQuery = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(Capsule())
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(.regularMaterial)
    }

    private var compactLandscapeTabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(KidsTab.allCases) { tab in
                    let active = store.selectedTab == tab
                    Button {
                        selectBottomTab(tab, withHaptic: true)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.iconName)
                                .font(.system(size: 12, weight: .bold))
                            Text(tab.title(lang: store.language, isParent: store.isActiveProfileParent))
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(active ? activeAccent : Color(uiColor: .secondarySystemGroupedBackground))
                        .foregroundStyle(active ? .white : .primary)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
        }
        .background(.regularMaterial)
    }

    // MARK: - Tab 1: Home Feed

    private func homeFeed(width: CGFloat, usePadSplit: Bool) -> some View {
        let cols = makeVideoGridColumns(for: width)
        let bottomInset: CGFloat = usePadSplit ? 24 : 88

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                ScrollOffsetAnchor()
                pullToRefreshHeader

                // Vibrant Icon-Forward Category Chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(LearningCategory.allCases) { cat in
                            let selected = store.selectedCategory == cat
                            let pillColor = (cat == .all) ? activeAccent : cat.accentColor
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    store.selectedCategory = cat
                                    homeDisplayLimit = 48
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: cat.iconName)
                                        .font(.system(size: 13, weight: .bold))
                                    Text(cat.title(lang: store.language))
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(selected ? pillColor : Color(uiColor: .systemBackground).opacity(0.92))
                                .foregroundStyle(selected ? .white : .primary)
                                .clipShape(Capsule())
                                .shadow(color: selected ? pillColor.opacity(0.28) : Color.black.opacity(0.04), radius: 5, y: 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .padding(.top, 10)

                // Visual Channel Avatar Strip
                if !store.approvedChannelsForActiveChild.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ChannelChipButton(
                                title: store.language == .vi ? "Tất cả" : "All",
                                initial: "★",
                                color: readableAccent,
                                avatarURL: nil,
                                isSelected: store.selectedChannelId == nil
                            ) {
                                store.selectedChannelId = nil
                                store.selectedPlaylistId = nil
                            }

                            ForEach(store.approvedChannelsForActiveChild) { ch in
                                ChannelChipButton(
                                    title: ch.name,
                                    initial: String(ch.name.prefix(1)).uppercased(),
                                    color: ColorHex.color(from: ch.avatarColorHex),
                                    avatarURL: ch.avatarURL,
                                    isSelected: store.selectedChannelId == ch.id
                                ) {
                                    let next = (store.selectedChannelId == ch.id) ? nil : ch.id
                                    store.selectedChannelId = next
                                    store.selectedPlaylistId = nil
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }

                // Direct Playlist Filter Strip when a channel with multiple playlists is selected
                if let selChId = store.selectedChannelId,
                   let selCh = store.approvedChannelsForActiveChild.first(where: { $0.id == selChId }),
                   selCh.playlists.count >= 2 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Button {
                                HapticFeedback.selectionChanged()
                                store.selectedPlaylistId = nil
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "list.bullet.rectangle")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(store.language == .vi ? "Tất cả Playlist" : "All Playlists")
                                        .font(.system(.caption2, design: .rounded).weight(.bold))
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(store.selectedPlaylistId == nil ? activeAccent : Color(uiColor: .systemBackground).opacity(0.92))
                                .foregroundStyle(store.selectedPlaylistId == nil ? .white : .primary)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            ForEach(selCh.playlists) { pl in
                                let active = store.selectedPlaylistId == pl.id
                                Button {
                                    HapticFeedback.selectionChanged()
                                    store.selectedPlaylistId = active ? nil : pl.id
                                } label: {
                                    Text("\(pl.title) (\(pl.videoIDs.count))")
                                        .font(.system(.caption2, design: .rounded).weight(.bold))
                                        .lineLimit(1)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(active ? Color.purple : Color(uiColor: .systemBackground).opacity(0.92))
                                        .foregroundStyle(active ? .white : .primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }

                // Continue Watching Strip (Single-Pass Cached)
                let continueItems = (store.searchQuery.isEmpty && store.selectedCategory == .all && store.selectedChannelId == nil)
                    ? store.continueWatchingVideos
                    : []
                if !continueItems.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(continueItems.prefix(6), id: \.video.id) { item in
                                Button {
                                    store.playVideo(item.video)
                                } label: {
                                    HStack(spacing: 9) {
                                        Color(uiColor: .secondarySystemFill)
                                            .frame(width: 96, height: 54)
                                            .overlay(SafeThumbnailView(urls: item.video.thumbnailCandidateURLs, maxPixelSize: 640))
                                            .clipped()
                                            .overlay(
                                                Image(systemName: "play.fill")
                                                    .font(.system(size: 14, weight: .black))
                                                    .foregroundStyle(.white)
                                                    .padding(6)
                                                    .background(Color.black.opacity(0.55))
                                                    .clipShape(Circle())
                                            )
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(item.video.title)
                                                .font(.system(.caption, design: .rounded).weight(.bold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(2)
                                            HStack(spacing: 4) {
                                                Image(systemName: "clock.fill")
                                                    .font(.system(size: 9))
                                                Text(formatClock(item.position))
                                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                            }
                                            .foregroundStyle(activeAccent)
                                        }
                                        .frame(width: 132, alignment: .leading)
                                    }
                                    .padding(7)
                                    .background(Color(uiColor: .systemBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(LinearGradient(colors: store.festiveTheme.cardBorderColors(for: colorScheme), startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: store.festiveTheme == .classic ? 0.6 : 1.3))
                                    .shadow(color: Color.black.opacity(0.05), radius: 5, y: 2)
                                }
                                .buttonStyle(TactileVideoButtonStyle(cornerRadius: 14))
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }

                // Parent Profile Unrestricted YouTube Mode Banner & Quick Search Box
                if store.isActiveProfileParent && !usePadSplit && !showSearchBar {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(readableAccent)
                        TextField(
                            store.language == .vi ? "Tìm tự do mọi video & kênh YouTube..." : "Search any YouTube video or channel...",
                            text: $store.searchQuery
                        )
                        .font(.system(.subheadline, design: .rounded))
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .submitLabel(.search)
                        .onSubmit { store.triggerParentLiveSearch(immediate: true) }

                        if store.isSearchingYouTubeLive {
                            ThemedLoadingIndicator(theme: store.festiveTheme, size: 18)
                        } else if !store.searchQuery.isEmpty {
                            Button {
                                store.searchQuery = ""
                                store.clearParentLiveSearch()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(Color(uiColor: .systemBackground).opacity(0.95))
                    .overlay(
                        Capsule().stroke(readableAccent.opacity(0.35), lineWidth: 1.1)
                    )
                    .clipShape(Capsule())
                    .padding(.horizontal, 14)
                }

                // Parent Profile LIVE YouTube Search Results (Channels with 1-tap Subscribe + Unlimited Videos)
                if store.isActiveProfileParent && !store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    parentLiveYouTubeResultsSection(cols: cols, bottomInset: bottomInset)
                } else {
                // Main Video Grid
                let items = store.filteredKidsVideos
                if items.isEmpty {
                    emptySearchOrFeedView
                } else {
                    let hasCornerArt = store.festiveTheme != .classic && store.frameCharactersEnabled
                    let visibleSlice = Array(items.prefix(homeDisplayLimit))
                    LazyVGrid(columns: cols, alignment: .center, spacing: hasCornerArt ? 22 : 14) {
                        ForEach(visibleSlice) { vid in
                            KidsVideoCard(
                                video: vid,
                                channelColor: store.channelColor(for: vid.channelId),
                                channelAvatarURL: store.channelAvatarURL(for: vid.channelId),
                                theme: store.festiveTheme,
                                showFrameCharacters: store.frameCharactersEnabled,
                                isFavorite: store.isFavorite(vid.id),
                                language: store.language,
                                onToggleFav: { store.toggleFavorite(vid) },
                                onTap: { store.playVideo(vid) }
                            )
                            .onAppear {
                                if vid.id == visibleSlice.last?.id && items.count > homeDisplayLimit {
                                    homeDisplayLimit += 48
                                }
                            }
                        }
                    }
                    .padding(.horizontal, hasCornerArt ? 16 : 14)
                    .padding(.top, hasCornerArt ? 8 : 2)
                    .padding(.bottom, bottomInset)
                }
                }
            }
        }
        .coordinateSpace(name: "kidsScrollSpace")
        .modifier(KidsPullToRefreshModifier {
            homeDisplayLimit = 48
            await store.pullToRefreshFeedAsync()
        })
    }

    @ViewBuilder
    private func parentLiveYouTubeResultsSection(cols: [GridItem], bottomInset: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if store.isSearchingYouTubeLive && store.parentLiveVideos.isEmpty && store.parentLiveChannels.isEmpty {
                VStack(spacing: 10) {
                    ThemedLoadingIndicator(theme: store.festiveTheme, size: 38, showBackdrop: true, label: store.language == .vi ? "Đang tìm trên YouTube..." : "Searching YouTube...")
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 36)
            } else if let err = store.parentLiveSearchError, store.parentLiveVideos.isEmpty && store.parentLiveChannels.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 32))
                        .foregroundStyle(.secondary)
                    Text(err)
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 36)
            } else {
                // 1. Matching YouTube Channels with 1-tap Subscribe / Unsubscribe
                if !store.parentLiveChannels.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "person.crop.circle.badge.plus")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(readableAccent)
                            Text(store.language == .vi ? "Kênh YouTube" : "YouTube Channels")
                                .font(.system(.footnote, design: .rounded).weight(.heavy))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)

                        VStack(spacing: 8) {
                            ForEach(store.parentLiveChannels) { chRes in
                                let subscribed = store.isChannelSubscribedByActiveParent(chRes.id)
                                HStack(spacing: 10) {
                                    ChannelAvatarView(
                                        name: chRes.title,
                                        colorHex: chRes.suggestedCategory.defaultColorHex,
                                        avatarURLString: chRes.avatarURL,
                                        size: 42
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(chRes.title)
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                                            .lineLimit(1)
                                        Text(chRes.subscriberText)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 6)
                                    Button {
                                        HapticFeedback.selectionChanged()
                                        if subscribed {
                                            store.unsubscribeChannelForActiveParent(chRes.id)
                                        } else {
                                            store.subscribeChannelForActiveParent(chRes)
                                        }
                                    } label: {
                                        Text(
                                            subscribed
                                                ? (store.language == .vi ? "Đã đăng ký" : "Subscribed")
                                                : (store.language == .vi ? "Đăng ký" : "Subscribe")
                                        )
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(subscribed ? Color(uiColor: .secondarySystemFill) : activeAccent)
                                        .foregroundStyle(subscribed ? Color.primary : Color.white)
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(TactileControlButtonStyle())
                                }
                                .padding(10)
                                .background(Color(uiColor: .systemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .shadow(color: Color.black.opacity(0.04), radius: 5, y: 2)
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }

                // 2. Unlimited Live YouTube Video Results
                if !store.parentLiveVideos.isEmpty {
                    let hasCornerArt = store.festiveTheme != .classic && store.frameCharactersEnabled
                    LazyVGrid(columns: cols, alignment: .center, spacing: hasCornerArt ? 22 : 14) {
                        ForEach(store.parentLiveVideos) { vid in
                            KidsVideoCard(
                                video: vid,
                                channelColor: store.channelColor(for: vid.channelId),
                                channelAvatarURL: store.channelAvatarURL(for: vid.channelId),
                                theme: store.festiveTheme,
                                showFrameCharacters: store.frameCharactersEnabled,
                                isFavorite: store.isFavorite(vid.id),
                                language: store.language,
                                onToggleFav: { store.toggleFavorite(vid) },
                                onTap: { store.playVideo(vid) }
                            )
                        }
                    }
                    .padding(.horizontal, hasCornerArt ? 16 : 14)
                    .padding(.bottom, bottomInset)
                } else if store.parentLiveChannels.isEmpty {
                    emptySearchOrFeedView
                }
            }
        }
    }

    // MARK: - Tab 2: Visual Learning Categories Grid

    private func categoriesDirectoryView(width: CGFloat, usePadSplit: Bool) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: width >= 720 ? 3 : 2)
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                ScrollOffsetAnchor()

                LazyVGrid(columns: cols, spacing: 12) {
                    ForEach(LearningCategory.contentCategories) { cat in
                        let count = store.categoryVideoCount(for: cat)
                        Button {
                            store.selectedCategory = cat
                                    homeDisplayLimit = 48
                            store.selectedChannelId = nil
                            store.selectedPlaylistId = nil
                            store.selectedTab = .home
                            resetChromeForTabSwitch()
                        } label: {
                            VStack(spacing: 10) {
                                HStack {
                                    ZStack {
                                        Circle()
                                            .fill(cat.accentColor.opacity(0.16))
                                            .frame(width: 48, height: 48)
                                        Image(systemName: cat.iconName)
                                            .font(.system(size: 22, weight: .bold))
                                            .foregroundStyle(cat.accentColor)
                                    }
                                    Spacer()
                                    Text("\(count)")
                                        .font(.system(.caption, design: .rounded).weight(.heavy))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(cat.accentColor.opacity(0.14))
                                        .foregroundStyle(cat.accentColor)
                                        .clipShape(Capsule())
                                }

                                HStack {
                                    Text(cat.title(lang: store.language))
                                        .font(.system(.headline, design: .rounded).weight(.bold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer()
                                }
                            }
                            .padding(14)
                            .background(Color(uiColor: .systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(LinearGradient(colors: store.festiveTheme.cardBorderColors(for: colorScheme), startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: store.festiveTheme == .classic ? 0.6 : 1.4))
                            .shadow(color: Color.black.opacity(0.05), radius: 6, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, usePadSplit ? 24 : 88)
            }
        }
    }

    // MARK: - Tab 3: Visual Approved Channels Grid

    private func channelsDirectoryView(width: CGFloat, usePadSplit: Bool) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: width >= 720 ? 3 : 2)
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                ScrollOffsetAnchor()
                pullToRefreshHeader

                if store.isActiveProfileParent {
                    VStack(spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(readableAccent)
                            TextField(
                                store.language == .vi ? "Tìm kênh YouTube để đăng ký tự do..." : "Search YouTube channels to subscribe...",
                                text: $store.searchQuery
                            )
                            .font(.system(.subheadline, design: .rounded))
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .submitLabel(.search)
                            .onSubmit { store.triggerParentLiveSearch(immediate: true) }

                            if store.isSearchingYouTubeLive {
                                ThemedLoadingIndicator(theme: store.festiveTheme, size: 18)
                            } else if !store.searchQuery.isEmpty {
                                Button {
                                    store.searchQuery = ""
                                    store.clearParentLiveSearch()
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                        .background(Color(uiColor: .systemBackground))
                        .clipShape(Capsule())

                        if !store.parentLiveChannels.isEmpty {
                            VStack(spacing: 8) {
                                ForEach(store.parentLiveChannels) { chRes in
                                    let subscribed = store.isChannelSubscribedByActiveParent(chRes.id)
                                    HStack(spacing: 10) {
                                        ChannelAvatarView(
                                            name: chRes.title,
                                            colorHex: chRes.suggestedCategory.defaultColorHex,
                                            avatarURLString: chRes.avatarURL,
                                            size: 40
                                        )
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(chRes.title)
                                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                                .lineLimit(1)
                                            Text(chRes.subscriberText)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 6)
                                        Button {
                                            HapticFeedback.selectionChanged()
                                            if subscribed {
                                                store.unsubscribeChannelForActiveParent(chRes.id)
                                            } else {
                                                store.subscribeChannelForActiveParent(chRes)
                                            }
                                        } label: {
                                            Text(
                                                subscribed
                                                    ? (store.language == .vi ? "Đã đăng ký" : "Subscribed")
                                                    : (store.language == .vi ? "Đăng ký" : "Subscribe")
                                            )
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 13)
                                            .padding(.vertical, 7)
                                            .background(subscribed ? Color(uiColor: .secondarySystemFill) : activeAccent)
                                            .foregroundStyle(subscribed ? Color.primary : Color.white)
                                            .clipShape(Capsule())
                                        }
                                        .buttonStyle(TactileControlButtonStyle())
                                    }
                                    .padding(10)
                                    .background(Color(uiColor: .systemBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                }

                if store.approvedChannelsForActiveChild.isEmpty {
                    emptySearchOrFeedView
                } else {
                    LazyVGrid(columns: cols, spacing: 12) {
                        ForEach(store.approvedChannelsForActiveChild) { ch in
                            let vidCount = store.visibleVideoCount(for: ch)
                            Button {
                                store.selectedChannelId = ch.id
                                store.selectedPlaylistId = nil
                                store.selectedCategory = .all
                                homeDisplayLimit = 48
                                store.selectedTab = .home
                                resetChromeForTabSwitch()
                            } label: {
                                VStack(spacing: 10) {
                                    ChannelAvatarView(
                                        name: ch.name,
                                        colorHex: ch.avatarColorHex,
                                        avatarURLString: ch.avatarURL,
                                        size: 62
                                    )
                                    .shadow(color: ColorHex.color(from: ch.avatarColorHex).opacity(0.25), radius: 6, y: 3)

                                    Text(ch.name)
                                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)

                                    HStack(spacing: 6) {
                                        Image(systemName: ch.isRestrictedToPlaylists ? "list.bullet.rectangle" : ch.category.iconName)
                                            .foregroundStyle(ch.isRestrictedToPlaylists ? Color.purple : ch.category.accentColor)
                                        Text("\(vidCount)")
                                            .font(.system(.caption, design: .rounded).weight(.bold))
                                    }
                                    .font(.system(.caption, design: .rounded))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(ch.category.accentColor.opacity(0.12))
                                    .foregroundStyle(.primary)
                                    .clipShape(Capsule())

                                    if store.isActiveProfileParent {
                                        Button {
                                            HapticFeedback.selectionChanged()
                                            store.unsubscribeChannelForActiveParent(ch.id)
                                        } label: {
                                            Text(store.language == .vi ? "Hủy đăng ký" : "Unsubscribe")
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 4)
                                                .background(Color(uiColor: .secondarySystemFill))
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(TactileControlButtonStyle())
                                    }
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity)
                                .background(Color(uiColor: .systemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .stroke(
                                            LinearGradient(
                                                colors: store.festiveTheme.cardBorderColors(for: colorScheme),
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            ),
                                            lineWidth: store.festiveTheme == .classic ? 0.6 : 1.3
                                        )
                                )
                                .shadow(color: Color.black.opacity(0.05), radius: 6, y: 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, usePadSplit ? 24 : 88)
                }
            }
        }
        .coordinateSpace(name: "kidsScrollSpace")
        .modifier(KidsPullToRefreshModifier {
            await store.pullToRefreshFeedAsync()
        })
    }

    // MARK: - Tab 4: Favorites

    private func favoritesView(width: CGFloat, usePadSplit: Bool) -> some View {
        let cols = makeVideoGridColumns(for: width)
        let items = store.favoriteVideosForActiveChild
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                ScrollOffsetAnchor()
                pullToRefreshHeader

                if items.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "heart.circle.fill")
                            .font(.system(size: 50))
                            .foregroundStyle(activeAccent.opacity(0.45))
                        Text(store.language == .vi ? "Chưa có video yêu thích" : "No favorites yet")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
                } else {
                    let hasCornerArt = store.festiveTheme != .classic && store.frameCharactersEnabled
                    LazyVGrid(columns: cols, spacing: hasCornerArt ? 22 : 14) {
                        ForEach(items) { vid in
                            KidsVideoCard(
                                video: vid,
                                channelColor: store.channelColor(for: vid.channelId),
                                channelAvatarURL: store.channelAvatarURL(for: vid.channelId),
                                theme: store.festiveTheme,
                                showFrameCharacters: store.frameCharactersEnabled,
                                isFavorite: true,
                                language: store.language,
                                onToggleFav: { store.toggleFavorite(vid) },
                                onTap: { store.playVideo(vid) }
                            )
                        }
                    }
                    .padding(.horizontal, hasCornerArt ? 16 : 14)
                    .padding(.top, hasCornerArt ? 18 : 12)
                    .padding(.bottom, usePadSplit ? 24 : 88)
                }
            }
        }
        .coordinateSpace(name: "kidsScrollSpace")
        .modifier(KidsPullToRefreshModifier {
            await store.pullToRefreshFeedAsync()
        })
    }

    // MARK: - Tab 5: Watch History

    private func historyView(width: CGFloat, usePadSplit: Bool) -> some View {
        let entries = store.historyForActiveChild
        let videoMap = store.approvedVideosById
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                ScrollOffsetAnchor()

                if entries.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 50))
                            .foregroundStyle(activeAccent.opacity(0.45))
                        Text(store.language == .vi ? "Chưa có lịch sử xem" : "No history yet")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(entries) { entry in
                            if let vid = (videoMap[entry.videoId] ?? (store.isActiveProfileParent ? store.resolveVideoForHistoryEntry(entry) : nil)) {
                                Button {
                                    store.playVideo(vid)
                                } label: {
                                    HStack(spacing: 12) {
                                        Color(uiColor: .secondarySystemFill)
                                            .frame(width: 132, height: 74)
                                            .overlay(SafeThumbnailView(urls: vid.thumbnailCandidateURLs, maxPixelSize: 640))
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(vid.title)
                                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)

                                            HStack(spacing: 6) {
                                                Text(vid.channelName)
                                                    .font(.system(.caption, design: .rounded))
                                                    .foregroundStyle(.secondary)
                                                if entry.lastPositionSeconds >= 10 {
                                                    Text("• \(formatClock(entry.lastPositionSeconds))")
                                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                                        .foregroundStyle(activeAccent)
                                                }
                                            }
                                        }
                                        Spacer()
                                    }
                                    .padding(9)
                                    .background(Color(uiColor: .systemBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LinearGradient(colors: store.festiveTheme.cardBorderColors(for: colorScheme), startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: store.festiveTheme == .classic ? 0.6 : 1.3))
                                }
                                .buttonStyle(TactileVideoButtonStyle(cornerRadius: 16))
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, usePadSplit ? 24 : 88)
                }
            }
        }
    }

    // MARK: - Modern Swipeable Floating Glass Bottom Bar (Tap + Swipe/Scrub + Haptics)

    private var floatingBottomNavBar: some View {
        let tabs = KidsTab.allCases
        let isDark = (colorScheme == .dark)
        let inactiveColor = isDark ? Color.white.opacity(0.86) : Color(red: 0.20, green: 0.22, blue: 0.28)
        let glassBacking = Color(uiColor: .systemBackground).opacity(isDark ? 0.78 : 0.88)

        return GeometryReader { barGeo in
            let horizontalInset: CGFloat = 7
            let innerWidth = max(1, barGeo.size.width - horizontalInset * 2)

            HStack(spacing: 3) {
                ForEach(tabs) { tab in
                    let active = store.selectedTab == tab
                    Button {
                        if active && tab == .home {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                store.selectedChannelId = nil
                                store.selectedPlaylistId = nil
                                store.selectedCategory = .all
                                homeDisplayLimit = 48
                            }
                        } else {
                            selectBottomTab(tab, withHaptic: true)
                        }
                    } label: {
                        VStack(spacing: 2.5) {
                            Image(systemName: tab.iconName)
                                .symbolRenderingMode(.monochrome)
                                .font(.system(size: active ? 19 : 18, weight: active ? .bold : .semibold))
                                .scaleEffect(active && navIsDragging ? 1.07 : 1.0)
                            Text(tab.title(lang: store.language, isParent: store.isActiveProfileParent))
                                .font(.system(size: 9.5, weight: active ? .bold : .semibold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .padding(.horizontal, 2)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(
                            ZStack {
                                if active {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: store.festiveTheme.previewGradientColors,
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .shadow(color: activeAccent.opacity(isDark ? 0.42 : 0.30), radius: 5, y: 2)
                                        .matchedGeometryEffect(id: "floatingActiveTabPill", in: bottomNavNamespace)
                                }
                            }
                        )
                        .foregroundStyle(active ? Color.white : inactiveColor)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, horizontalInset)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                ZStack {
                    Capsule().fill(.regularMaterial)
                    Capsule().fill(glassBacking)
                }
            )
            .overlay(
                Capsule().stroke(
                    LinearGradient(
                        colors: store.festiveTheme.cardBorderColors(for: colorScheme),
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    lineWidth: store.festiveTheme == .classic ? 1.0 : 1.7
                )
            )
            .overlay(
                Capsule()
                    .inset(by: 1.2)
                    .stroke(Color.white.opacity(isDark ? 0.14 : 0.55), lineWidth: 0.6)
            )
            .clipShape(Capsule())
            .shadow(color: Color.black.opacity(isDark ? 0.42 : 0.14), radius: 14, y: 6)
            .shadow(color: activeAccent.opacity(store.festiveTheme == .classic ? 0.08 : 0.22), radius: 10, y: 3)
            .contentShape(Capsule())
            .simultaneousGesture(
                DragGesture(minimumDistance: 10, coordinateSpace: .local)
                    .onChanged { value in
                        guard abs(value.translation.width) >= abs(value.translation.height) * 0.85 else { return }
                        if navDragStartTab == nil {
                            navDragStartTab = store.selectedTab
                            navDidScrubChange = false
                            withAnimation(.easeOut(duration: 0.14)) {
                                navIsDragging = true
                            }
                        }
                        let localX = min(max(0, value.location.x - horizontalInset), innerWidth - 1)
                        let idx = min(tabs.count - 1, max(0, Int((localX / innerWidth) * CGFloat(tabs.count))))
                        let targetTab = tabs[idx]
                        if targetTab != store.selectedTab {
                            navDidScrubChange = true
                            selectBottomTab(targetTab, withHaptic: true)
                        }
                    }
                    .onEnded { value in
                        defer {
                            navDragStartTab = nil
                            navDidScrubChange = false
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                navIsDragging = false
                            }
                        }
                        guard !navDidScrubChange,
                              abs(value.translation.width) > 22,
                              abs(value.translation.width) > abs(value.translation.height),
                              let currentIdx = tabs.firstIndex(of: store.selectedTab) else {
                            return
                        }
                        let step = value.translation.width > 0 ? 1 : -1
                        let nextIdx = min(tabs.count - 1, max(0, currentIdx + step))
                        if nextIdx != currentIdx {
                            selectBottomTab(tabs[nextIdx], withHaptic: true)
                        }
                    }
            )
        }
        .frame(height: 60)
    }

    private func selectBottomTab(_ tab: KidsTab, withHaptic: Bool) {
        guard store.selectedTab != tab else { return }
        if withHaptic {
            HapticFeedback.selectionChanged()
        }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
            store.selectedTab = tab
            resetChromeForTabSwitch()
        }
    }

    private var emptySearchOrFeedView: some View {
        VStack(spacing: 12) {
            Image(systemName: store.searchQuery.isEmpty ? "play.tv.fill" : "magnifyingglass")
                .font(.system(size: 42))
                .foregroundStyle(activeAccent.opacity(0.7))
            Text(
                store.searchQuery.isEmpty
                    ? (store.language == .vi ? "Chưa có video" : "No videos yet")
                    : (store.language == .vi ? "Chưa tìm thấy video phù hợp. Bé hãy thử từ khóa khác nhé!" : "No matching videos found.")
            )
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 64)
    }

    private func makeVideoGridColumns(for width: CGFloat) -> [GridItem] {
        let count: Int
        if width >= 1040 {
            count = 4
        } else if width >= 720 {
            count = 3
        } else if width >= 480 {
            count = 2
        } else {
            count = 1
        }
        return Array(repeating: GridItem(.flexible(), spacing: 20, alignment: .top), count: count)
    }

    private func formatClock(_ totalSeconds: Int) -> String {
        let m = totalSeconds / 60
        let s = totalSeconds % 60
        return String(format: "%d:%02d", m, s)
    }

    private func formatLimitShort(_ minutes: Int) -> String {
        if minutes >= 60 {
            let h = minutes / 60
            let rem = minutes % 60
            return rem == 0 ? "\(h)h" : "\(h)h\(rem)p"
        }
        return "\(minutes)p"
    }
}

// MARK: - Modern Visual Components

struct ChildAvatarPreview: View {
    let symbol: String
    let colorHex: String
    let size: CGFloat

    var body: some View {
        let baseColor = ColorHex.color(from: colorHex)
        ZStack {
            if symbol.hasPrefix("photo:"), let customImg = ChildPhotoStorage.loadAvatarPhoto(symbol: symbol) {
                Circle()
                    .fill(baseColor.opacity(0.18))
                Image(uiImage: customImg)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(baseColor.opacity(0.88), lineWidth: max(1.6, size * 0.055))
                    )
            } else if symbol.hasPrefix("chibi:") {
                let assetName = String(symbol.dropFirst("chibi:".count))
                Circle()
                    .fill(baseColor.opacity(0.18))
                Image(assetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(baseColor.opacity(0.88), lineWidth: max(1.6, size * 0.055))
                    )
            } else if symbol.hasPrefix("emoji:") {
                let emojiStr = String(symbol.dropFirst("emoji:".count))
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [baseColor.opacity(0.82), baseColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.32), lineWidth: max(1.0, size * 0.04))
                    )
                Text(emojiStr)
                    .font(.system(size: size * 0.56))
                    .minimumScaleFactor(0.7)
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [baseColor.opacity(0.86), baseColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: symbol)
                    .font(.system(size: size * 0.48, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

struct ChildAvatarBadge: View {
    let child: ChildProfile
    let size: CGFloat

    var body: some View {
        ChildAvatarPreview(symbol: child.avatarSymbol, colorHex: child.avatarColorHex, size: size)
    }
}

private struct ChannelChipButton: View {
    let title: String
    let initial: String
    let color: Color
    let avatarURL: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(color)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Text(initial)
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                        )
                    if let urlStr = avatarURL, let url = URL(string: urlStr) {
                        SafeThumbnailView(url: url, fallbackIcon: "person.fill", maxPixelSize: 180)
                            .frame(width: 24, height: 24)
                            .clipShape(Circle())
                    }
                }
                Text(title)
                    .font(.system(.caption, design: .rounded).weight(isSelected ? .bold : .semibold))
                    .foregroundStyle(isSelected ? color : .primary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.leading, 4)
            .padding(.trailing, 10)
            .padding(.vertical, 4)
            .background(isSelected ? color.opacity(0.15) : Color(uiColor: .systemBackground).opacity(0.92))
            .overlay(
                Capsule().stroke(isSelected ? color : Color(uiColor: .separator).opacity(0.2), lineWidth: isSelected ? 1.5 : 0.7)
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct KidsVideoCard: View {
    let video: ManagedVideo
    let channelColor: Color
    let channelAvatarURL: String?
    let theme: FestiveTheme
    let showFrameCharacters: Bool
    let isFavorite: Bool
    let language: AppLanguage
    let onToggleFav: () -> Void
    let onTap: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    private var themeAccent: Color { theme.accentColor }
    private var readableThemeAccent: Color { theme.readableAccentColor(for: colorScheme) }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                Color(uiColor: .secondarySystemFill)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .overlay(SafeThumbnailView(urls: video.thumbnailCandidateURLs, maxPixelSize: 1080))
                    .clipped()
                    .overlay(
                        HStack(spacing: 3) {
                            if video.isShortVideo {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 9, weight: .black))
                            }
                            Text(video.isShortVideo ? "SHORTS" : video.durationText)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(video.isShortVideo ? themeAccent : Color.black.opacity(0.76))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .padding(8),
                        alignment: .bottomTrailing
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.primary.opacity(0.08), lineWidth: 0.6)
                    )

                HStack(alignment: .top, spacing: 9) {
                    ZStack {
                        Circle()
                            .fill(channelColor)
                            .frame(width: 32, height: 32)
                            .overlay(
                                Text(String(video.channelName.prefix(1)).uppercased())
                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                            )
                        if let urlStr = channelAvatarURL, let url = URL(string: urlStr) {
                            SafeThumbnailView(url: url, fallbackIcon: "person.fill", maxPixelSize: 200)
                                .frame(width: 32, height: 32)
                                .clipShape(Circle())
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(video.title)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .frame(minHeight: 36, alignment: .topLeading)

                        HStack(spacing: 6) {
                            Text(video.channelName)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)

                            Image(systemName: video.primaryCategory.iconName)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(video.primaryCategory.accentColor)
                                .padding(4)
                                .background(video.primaryCategory.accentColor.opacity(0.14))
                                .clipShape(Circle())
                        }
                    }

                    Spacer(minLength: 0)

                    Button(action: onToggleFav) {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(isFavorite ? readableThemeAccent : .secondary.opacity(0.82))
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 2)
            }
            .padding(9)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Color(uiColor: .systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
            .overlay(FestiveVideoCardFrameOverlay(theme: theme, cornerRadius: 19, showCornerCharacters: showFrameCharacters))
            .shadow(color: theme.accentColor.opacity(theme == .classic ? 0.06 : 0.16), radius: 10, y: 4)
        }
        .buttonStyle(TactileVideoButtonStyle(cornerRadius: 19))
    }
}

// MARK: - Child Switcher & Time's Up Screen

private struct ChildProfileSwitcherSheet: View {
    @ObservedObject var store: KidsTubeStore
    let onRequestParentSwitch: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var editingChild: ChildProfile? = nil

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 14) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(store.children) { child in
                            let selected = child.id == store.activeChild.id
                            ZStack(alignment: .topTrailing) {
                                Button {
                                    HapticFeedback.selectionChanged()
                                    if child.isParent && !store.isActiveProfileParent {
                                        // Require PIN / Face ID before entering unrestricted Parent Profile
                                        onRequestParentSwitch(child.id)
                                    } else {
                                        store.switchActiveChild(child.id)
                                        dismiss()
                                    }
                                } label: {
                                    VStack(spacing: 10) {
                                        ZStack(alignment: .bottomTrailing) {
                                            ChildAvatarBadge(child: child, size: 68)
                                                .shadow(color: ColorHex.color(from: child.avatarColorHex).opacity(0.28), radius: 6, y: 3)

                                            if child.isParent {
                                                Image(systemName: "lock.shield.fill")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundStyle(.white)
                                                    .frame(width: 24, height: 24)
                                                    .background(BrandPalette.blue)
                                                    .overlay(Circle().stroke(Color(uiColor: .secondarySystemGroupedBackground), lineWidth: 2))
                                                    .clipShape(Circle())
                                            }
                                        }

                                        Text(child.nickname)
                                            .font(.system(.headline, design: .rounded).weight(.bold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)

                                        if child.isParent {
                                            HStack(spacing: 4) {
                                                Image(systemName: "infinity")
                                                    .font(.caption2.weight(.bold))
                                                Text(store.language == .vi ? "Phụ huynh" : "Parent")
                                                    .font(.caption.weight(.bold))
                                            }
                                            .foregroundStyle(BrandPalette.blue)
                                        } else {
                                            let hrs = child.dailyLimitMinutes / 60
                                            let rem = child.dailyLimitMinutes % 60
                                            let limitLabel = hrs > 0 ? (rem == 0 ? "\(hrs)h/ngày" : "\(hrs)h\(rem)p") : "\(child.dailyLimitMinutes)p"
                                            HStack(spacing: 4) {
                                                Image(systemName: "clock.fill")
                                                    .font(.caption2)
                                                Text(store.language == .vi ? limitLabel : "\(child.dailyLimitMinutes)m")
                                                    .font(.caption.weight(.bold))
                                            }
                                            .foregroundStyle(.secondary)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 18)
                                    .padding(.horizontal, 8)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .stroke(selected ? (child.isParent ? BrandPalette.blue : store.festiveTheme.accentColor) : Color.clear, lineWidth: 2.5)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                }
                                .buttonStyle(TactileVideoButtonStyle(cornerRadius: 20))

                                // Allow quick avatar/name edit on child profiles (parent profiles edited inside Parent Settings)
                                if !child.isParent || store.isActiveProfileParent {
                                    Button {
                                        HapticFeedback.selectionChanged()
                                        editingChild = child
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 28, height: 28)
                                            .background(child.isParent ? BrandPalette.blue : store.festiveTheme.accentColor)
                                            .clipShape(Circle())
                                            .shadow(color: Color.black.opacity(0.18), radius: 3, y: 1)
                                    }
                                    .buttonStyle(TactileControlButtonStyle())
                                    .padding(9)
                                }
                            }
                        }
                    }

                    Text(
                        store.language == .vi
                            ? "Để thêm hồ sơ Trẻ em hoặc Hồ sơ Phụ huynh mới, hãy mở Chế độ Phụ huynh → Hồ sơ."
                            : "To add a new Kid or Parent profile, open Parent Mode → Profiles."
                    )
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(store.language == .vi ? "Chọn hồ sơ" : "Profiles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.language == .vi ? "Đóng" : "Close") { dismiss() }
                }
            }
            .sheet(item: $editingChild) { target in
                ChildProfileEditorSheet(store: store, child: target)
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Child Profile Editor & Creator Sheet (Photo Library + 3 Chibi Portraits + 12 Cute Icons + Age Band)

struct ChildProfileEditorSheet: View {
    @ObservedObject var store: KidsTubeStore
    var child: ChildProfile? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var draftId: String = UUID().uuidString
    @State private var nickname: String = ""
    @State private var selectedSymbol: String = "chibi:ProfileChibiBap"
    @State private var selectedHex: String = "FF6B35"
    @State private var selectedAgeBand: String = "6-8"
    @State private var showPhotoPicker = false

    private var isCreating: Bool { child == nil }
    private var accent: Color { store.festiveTheme.accentColor }

    private let cuteColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(spacing: 12) {
                        ChildAvatarPreview(symbol: selectedSymbol, colorHex: selectedHex, size: 96)
                            .shadow(color: ColorHex.color(from: selectedHex).opacity(0.35), radius: 10, y: 4)

                        Button {
                            HapticFeedback.selectionChanged()
                            showPhotoPicker = true
                        } label: {
                            Label(
                                store.language == .vi ? "Chọn ảnh từ Thư viện" : "Choose from Photos",
                                systemImage: "photo.on.rectangle.angled"
                            )
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(accent.opacity(0.14))
                            .foregroundStyle(accent)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(TactileControlButtonStyle())

                        TextField(
                            store.language == .vi ? (isCreating ? "Nhập tên bé (VD: Bé Sóc)" : "Tên bé") : "Child Name",
                            text: $nickname
                        )
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .frame(maxWidth: 260)

                        if child?.isParent != true {
                        HStack(spacing: 8) {
                            ForEach(["3-5", "6-8", "9-12"], id: \.self) { band in
                                let active = selectedAgeBand == band
                                Button {
                                    HapticFeedback.selectionChanged()
                                    selectedAgeBand = band
                                } label: {
                                    Text(store.language == .vi ? "\(band) tuổi" : "\(band) yrs")
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 6)
                                        .background(active ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                        .foregroundStyle(active ? .white : .primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                            }
                        }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                    VStack(alignment: .leading, spacing: 10) {
                        Label(
                            store.language == .vi ? "Ảnh Chibi gia đình (tách từ Logo)" : "Chibi Family Portraits",
                            systemImage: "sparkles"
                        )
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))

                        LazyVGrid(columns: cuteColumns, spacing: 10) {
                            ForEach(ChildProfile.chibiOptions) { opt in
                                let isChosen = selectedSymbol == opt.symbolValue
                                Button {
                                    HapticFeedback.selectionChanged()
                                    withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                                        selectedSymbol = opt.symbolValue
                                        selectedHex = opt.defaultHex
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        ChildAvatarPreview(symbol: opt.symbolValue, colorHex: opt.defaultHex, size: 62)
                                            .overlay(
                                                Circle()
                                                    .stroke(isChosen ? accent : Color.clear, lineWidth: 3.0)
                                                    .padding(-3)
                                            )
                                        Text(opt.label(lang: store.language))
                                            .font(.system(size: 11, weight: isChosen ? .heavy : .semibold, design: .rounded))
                                            .foregroundStyle(isChosen ? accent : .primary)
                                            .lineLimit(1)
                                    }
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity)
                                    .background(isChosen ? accent.opacity(0.10) : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(TactileControlButtonStyle())
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                    VStack(alignment: .leading, spacing: 10) {
                        Label(
                            store.language == .vi ? "Icon ngộ nghĩnh cho bé" : "Cute Kid Icons",
                            systemImage: "face.smiling.fill"
                        )
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))

                        LazyVGrid(columns: cuteColumns, spacing: 10) {
                            ForEach(ChildProfile.cuteIconOptions) { opt in
                                let isChosen = selectedSymbol == opt.symbolValue
                                Button {
                                    HapticFeedback.selectionChanged()
                                    withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                                        selectedSymbol = opt.symbolValue
                                        selectedHex = opt.defaultHex
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        ChildAvatarPreview(symbol: opt.symbolValue, colorHex: opt.defaultHex, size: 54)
                                            .overlay(
                                                Circle()
                                                    .stroke(isChosen ? accent : Color.clear, lineWidth: 3.0)
                                                    .padding(-3)
                                            )
                                        Text(opt.label(lang: store.language))
                                            .font(.system(size: 10.5, weight: isChosen ? .heavy : .semibold, design: .rounded))
                                            .foregroundStyle(isChosen ? accent : .primary)
                                            .lineLimit(1)
                                    }
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity)
                                    .background(isChosen ? accent.opacity(0.10) : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(TactileControlButtonStyle())
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                    VStack(alignment: .leading, spacing: 10) {
                        Label(
                            store.language == .vi ? "Màu nền / viền ảnh" : "Ring & Background Color",
                            systemImage: "paintpalette.fill"
                        )
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))

                        HStack(spacing: 10) {
                            ForEach(ChildProfile.avatarColorSwatches, id: \.self) { hex in
                                let active = selectedHex.uppercased() == hex.uppercased()
                                Button {
                                    HapticFeedback.selectionChanged()
                                    selectedHex = hex
                                } label: {
                                    Circle()
                                        .fill(ColorHex.color(from: hex))
                                        .frame(width: 32, height: 32)
                                        .overlay(
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 12, weight: .black))
                                                .foregroundStyle(.white)
                                                .opacity(active ? 1 : 0)
                                        )
                                        .overlay(
                                            Circle()
                                                .stroke(Color.primary, lineWidth: active ? 2.2 : 0)
                                                .padding(-3)
                                        )
                                }
                                .buttonStyle(TactileControlButtonStyle())
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(14)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(
                isCreating
                    ? (store.language == .vi ? "Thêm hồ sơ bé" : "Add Child Profile")
                    : (store.language == .vi ? "Chỉnh sửa hồ sơ bé" : "Edit Child Profile")
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.language == .vi ? "Hủy" : "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        saveChanges()
                    } label: {
                        Text(isCreating ? (store.language == .vi ? "Tạo" : "Create") : (store.language == .vi ? "Lưu" : "Save"))
                            .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    }
                    .disabled(nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $showPhotoPicker) {
                ChildPhotoPicker { pickedImage in
                    let photoOwnerId = child?.id ?? draftId
                    if let savedSymbol = ChildPhotoStorage.saveAvatarPhoto(pickedImage, for: photoOwnerId) {
                        HapticFeedback.selectionChanged()
                        selectedSymbol = savedSymbol
                    }
                }
            }
            .onAppear {
                if let existing = child {
                    draftId = existing.id
                    nickname = existing.nickname
                    selectedSymbol = existing.avatarSymbol
                    selectedHex = existing.avatarColorHex
                    selectedAgeBand = existing.ageBand
                } else {
                    let nextPreset = ChildProfile.avatarOptions[store.children.count % ChildProfile.avatarOptions.count]
                    nickname = ""
                    selectedSymbol = nextPreset.symbol
                    selectedHex = nextPreset.hex
                    selectedAgeBand = "6-8"
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func saveChanges() {
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if var updated = child {
            updated.nickname = trimmed
            updated.avatarSymbol = selectedSymbol
            updated.avatarColorHex = selectedHex
            updated.ageBand = selectedAgeBand
            store.updateChild(updated)
            HapticFeedback.selectionChanged()
            store.showToast(
                store.language == .vi ? "Đã cập nhật hồ sơ \(trimmed)!" : "Updated \(trimmed)'s profile!",
                isError: false
            )
        } else {
            store.addChildProfile(
                nickname: trimmed,
                avatarSymbol: selectedSymbol,
                avatarHex: selectedHex,
                ageBand: selectedAgeBand,
                dailyLimitMinutes: ChildProfile.defaultChildDailyLimitMinutes
            )
            HapticFeedback.selectionChanged()
        }
        dismiss()
    }
}

private struct TimeLimitLockedView: View {
    @ObservedObject var store: KidsTubeStore
    let onOpenParentGate: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(BrandPalette.softYellow.opacity(0.28))
                    .frame(width: 110, height: 110)
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(store.festiveTheme.accentColor)
            }

            Text(store.language == .vi ? "Đến giờ nghỉ ngơi rồi!" : "Time for a Break!")
                .font(.system(.title, design: .rounded).weight(.heavy))

            Text(store.timeLockReason)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button {
                onOpenParentGate()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill")
                    Text(store.language == .vi ? "Mở khóa" : "Unlock")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(store.festiveTheme.accentColor)
            .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }
}
