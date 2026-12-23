import SwiftUI
import UIKit

// MARK: - Scroll Offset Tracker for Full-Content Immersion Mode (iOS 15+ Safe)

private final class ScrollOffsetTracker {
    var lastScrollY: CGFloat = 0
}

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

private enum KidsRootSheet: String, Identifiable {
    case parentGate
    case parentDashboard
    case childSwitcher
    case themePicker

    var id: String { rawValue }
}

struct KidsTubeRootView: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var activeSheet: KidsRootSheet? = nil
    @State private var pendingOpenParentDashboard = false
    @State private var showSearchBar = false
    @FocusState private var isSearchFieldFocused: Bool

    // Full-content scroll immersion state
    @State private var isChromeHidden = false
    @State private var scrollTracker = ScrollOffsetTracker()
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
            && activeSheet == nil
            && scenePhase == .active
    }

    var body: some View {
        GeometryReader { geo in
            let safeW = max(1, geo.size.width)
            let safeH = max(1, geo.size.height)
            let usePadSplit = isPadRegular && safeW >= 740
            let dividerWidth: CGFloat = (usePadSplit && !isPadSidebarCollapsed) ? 1 : 0
            let sidebarWidth: CGFloat = (usePadSplit && !isPadSidebarCollapsed) ? 212 : 0
            let contentWidth: CGFloat = max(1, safeW - sidebarWidth - dividerWidth)

            ZStack(alignment: .topLeading) {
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
                FestiveBackdropAtmosphere(theme: store.festiveTheme, colorScheme: colorScheme).equatable()

                // Layer 3: Realistic Falling / Floating Effects STRICTLY BEHIND Video Cards!
                FestiveParticlesOverlay(theme: store.festiveTheme, isActive: shouldAnimateParticles)

                // Layer 4: Strictly Width-Locked Main Content Layer (Zero Horizontal Overflow on iOS & iPadOS 15+)
                if usePadSplit {
                    HStack(spacing: 0) {
                        if !isPadSidebarCollapsed {
                            iPadSidebar
                                .frame(width: 212, height: safeH)
                                .clipped()
                                .transition(.move(edge: .leading).combined(with: .opacity))
                            Divider()
                                .frame(width: 1, height: safeH)
                                .opacity(0.35)
                        }
                        mainContentColumn(availableWidth: contentWidth, usePadSplit: true)
                            .frame(width: contentWidth, height: safeH, alignment: .top)
                            .clipped()
                    }
                    .frame(width: safeW, height: safeH, alignment: .leading)
                    .clipped()
                } else {
                    mainContentColumn(availableWidth: safeW, usePadSplit: false)
                        .frame(width: safeW, height: safeH, alignment: .top)
                        .clipped()
                }

                // Floating iPhone Bottom Capsule Navigation Bar (remains visible when video is minimized to corner!)
                let showFloatingDock = !usePadSplit && !isCompactHeight && !isChromeHidden
                    && (store.activeVideo == nil || store.isPlayerMinimized)
                    && !store.isTimeLimitLocked

                if showFloatingDock {
                    VStack {
                        Spacer()
                        floatingBottomNavBar
                            .padding(.horizontal, 10)
                            .padding(.bottom, 8)
                    }
                    .frame(width: safeW, height: safeH)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(4)
                }

                if store.isTimeLimitLocked {
                    TimeLimitLockedView(store: store) {
                        activeSheet = .parentGate
                    }
                    .frame(width: safeW, height: safeH)
                    .transition(.opacity)
                    .zIndex(10)
                }

                if let video = store.activeVideo {
                    KidsPlayerOverlay(
                        video: video,
                        store: store,
                        containerSize: CGSize(width: safeW, height: safeH),
                        safeAreaInsets: geo.safeAreaInsets,
                        bottomDockVisible: showFloatingDock,
                        isPad: usePadSplit
                    )
                    .frame(width: safeW, height: safeH, alignment: .topLeading)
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
                    .frame(width: safeW, height: safeH)
                    .allowsHitTesting(false)
                    .zIndex(25)
                }
            }
            .frame(width: safeW, height: safeH, alignment: .topLeading)
        }
        .preferredColorScheme(store.themeMode.colorScheme)
        .onChange(of: store.searchQuery) { query in
            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && store.selectedTab != .home {
                withAnimation(.easeInOut(duration: 0.18)) {
                    store.selectedTab = .home
                    store.selectedChannelId = nil
                    store.selectedPlaylistId = nil
                }
            }
        }
        // Single unified modal presentation — 100% reliable on iOS 15 & iPadOS 15-27 (eliminates SwiftUI 3 sibling-modal failure!)
        .sheet(item: $activeSheet, onDismiss: {
            if pendingOpenParentDashboard {
                pendingOpenParentDashboard = false
                Task { @MainActor in
                    // Allow UIKit formSheet dismissal transition on iPadOS 15 to finish cleanly before presenting dashboard
                    try? await Task.sleep(nanoseconds: 160_000_000)
                    activeSheet = .parentDashboard
                }
            }
        }) { sheet in
            switch sheet {
            case .parentGate:
                ParentAuthGateSheet(store: store) {
                    pendingOpenParentDashboard = true
                    activeSheet = nil
                }
            case .parentDashboard:
                ParentDashboardSheet(store: store)
            case .childSwitcher:
                ChildProfileSwitcherSheet(store: store)
            case .themePicker:
                FestiveThemePickerSheet(store: store)
            }
        }
    }

    // MARK: - Scroll Immersion Handler (Smooth Hysteresis, Zero Flicker)

    private func handleScrollOffset(_ offset: CGFloat) {
        guard !showSearchBar else {
            if isChromeHidden {
                withAnimation(.easeOut(duration: 0.22)) { isChromeHidden = false }
            }
            scrollTracker.lastScrollY = offset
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
            scrollTracker.lastScrollY = 0
            return
        }
        if pullDownDistance > 0 { pullDownDistance = 0 }
        if pullRefreshArmed { pullRefreshArmed = false }
        let delta = offset - scrollTracker.lastScrollY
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
        scrollTracker.lastScrollY = offset
    }

    private func resetChromeForTabSwitch() {
        scrollTracker.lastScrollY = 0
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
                        .font(.system(.caption, design: .rounded).weight(.bold))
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                KidsTubeBrandMark(compact: false, narrow: true, theme: store.festiveTheme, colorScheme: colorScheme).equatable()
                Spacer(minLength: 0)
                Button {
                    HapticFeedback.selectionChanged()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        isPadSidebarCollapsed = true
                    }
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .background(Color(uiColor: .secondarySystemFill))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Thu gọn thanh bên" : "Collapse Sidebar")
            }
            .padding(.leading, 12)
            .padding(.trailing, 4)
            .padding(.top, 10)

            // Active Child Switcher Pill (44pt+ hit target)
            Button {
                HapticFeedback.selectionChanged()
                activeSheet = .childSwitcher
            } label: {
                HStack(spacing: 10) {
                    ChildAvatarBadge(child: store.activeChild, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.activeChild.nickname)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Image(systemName: "clock.fill")
                                .font(.system(size: 10))
                            Text("\(max(0, store.remainingSecondsToday / 60))p")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(readableAccent)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .padding(9)
                .frame(minHeight: 52)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(TactileControlButtonStyle())
            .padding(.horizontal, 12)
            .accessibilityLabel(store.language == .vi ? "Chọn hồ sơ: \(store.activeChild.nickname)" : "Switch Profile: \(store.activeChild.nickname)")

            // Navigation Items (44pt minHeight)
            VStack(spacing: 4) {
                ForEach(KidsTab.allCases) { tab in
                    let active = store.selectedTab == tab
                    Button {
                        HapticFeedback.selectionChanged()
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
                            Text(tab.title(lang: store.language))
                                .font(.system(.subheadline, design: .rounded).weight(active ? .bold : .semibold))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(active ? readableAccent.opacity(colorScheme == .dark ? 0.22 : 0.14) : Color.clear)
                        .foregroundStyle(active ? readableAccent : Color.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 8)

            // Quick Visual Theme + Parent Lock Row (44pt height, guaranteed tappable on iPadOS 15+)
            HStack(spacing: 8) {
                Button {
                    HapticFeedback.selectionChanged()
                    activeSheet = .themePicker
                } label: {
                    Image(systemName: store.festiveTheme.iconName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(
                            LinearGradient(
                                colors: store.festiveTheme.previewGradientColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Đổi chủ đề giao diện" : "Change Theme")

                Button {
                    HapticFeedback.selectionChanged()
                    activeSheet = .parentGate
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                        Text(store.language == .vi ? "Phụ huynh" : "Parents")
                            .font(.system(.footnote, design: .rounded).weight(.bold))
                            .lineLimit(1)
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
                    .frame(height: 44)
                    .background(readableAccent.opacity(colorScheme == .dark ? 0.20 : 0.12))
                    .foregroundStyle(readableAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Chế độ Phụ huynh" : "Parent Mode")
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
                .onPreferenceChange(KidsScrollOffsetKey.self) { val in
                    handleScrollOffset(val)
                }

                // Subtle floating reveal button when chrome is hidden in Full-Content Mode
                if isChromeHidden {
                    Button {
                        HapticFeedback.selectionChanged()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            isChromeHidden = false
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.primary)
                            .frame(width: 36, height: 36)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                            .shadow(color: Color.black.opacity(0.12), radius: 5, y: 2)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Hiện thanh công cụ" : "Show Navigation Bar")
                    .padding(.top, 4)
                    .padding(.trailing, 10)
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Minimal Icon-Forward Top Header

    private func compactTopHeader(availableWidth: CGFloat, usePadSplit: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: usePadSplit ? 6 : 2) {
                if usePadSplit && isPadSidebarCollapsed {
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            isPadSidebarCollapsed = false
                        }
                    } label: {
                        Image(systemName: "sidebar.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 36, height: 36)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Mở thanh bên" : "Show Sidebar")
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
                        KidsTubeBrandMark(compact: isCompactHeight || availableWidth < 340, narrow: availableWidth < 390, theme: store.festiveTheme, colorScheme: colorScheme).equatable()
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Bắp Bơ TV")
                }

                if usePadSplit {
                    // Clean native rounded-rect search field on iPad
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField(
                            store.language == .vi ? "Tìm video..." : "Search...",
                            text: $store.searchQuery
                        )
                        .font(.system(.subheadline, design: .rounded))
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)

                        if !store.searchQuery.isEmpty {
                            Button { store.searchQuery = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(store.language == .vi ? "Xóa tìm kiếm" : "Clear Search")
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: min(360, max(140, availableWidth - (isPadSidebarCollapsed ? 350 : 90))))
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Spacer(minLength: 4)

                    if isPadSidebarCollapsed {
                        Button {
                            HapticFeedback.selectionChanged()
                            activeSheet = .childSwitcher
                        } label: {
                            ChildAvatarBadge(child: store.activeChild, size: 34)
                                .overlay(Circle().stroke(readableAccent.opacity(0.65), lineWidth: 1.5))
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityLabel(store.language == .vi ? "Chọn hồ sơ: \(store.activeChild.nickname)" : "Switch Profile")
                    }
                } else {
                    Spacer(minLength: 4)

                    // Child Avatar Quick Switcher (44x44pt hit target)
                    Button {
                        activeSheet = .childSwitcher
                    } label: {
                        ChildAvatarBadge(child: store.activeChild, size: 34)
                            .overlay(Circle().stroke(readableAccent.opacity(0.65), lineWidth: 1.5))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Chọn hồ sơ: \(store.activeChild.nickname)" : "Switch Profile: \(store.activeChild.nickname)")

                    // Search Icon Button (44x44pt hit target)
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            showSearchBar.toggle()
                            if showSearchBar {
                                isSearchFieldFocused = true
                            } else {
                                isSearchFieldFocused = false
                                store.searchQuery = ""
                            }
                        }
                    } label: {
                        Image(systemName: showSearchBar ? "xmark" : "magnifyingglass")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(showSearchBar ? Color.white : Color.primary)
                            .frame(width: 36, height: 36)
                            .background(showSearchBar ? activeAccent : Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? (showSearchBar ? "Đóng tìm kiếm" : "Tìm kiếm video") : (showSearchBar ? "Close Search" : "Search Videos"))
                }

                // Theme Picker Icon Button (44x44pt hit target, keeps vibrant 8-theme identity)
                if !usePadSplit || isPadSidebarCollapsed {
                    Button {
                        activeSheet = .themePicker
                    } label: {
                        Image(systemName: store.festiveTheme.iconName)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(
                                LinearGradient(
                                    colors: store.festiveTheme.previewGradientColors,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .clipShape(Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Đổi chủ đề giao diện" : "Change Theme")
                }

                // Refresh Icon Button on iPad (iPhone uses native Pull-to-Refresh for a breathable 4-button header)
                if usePadSplit {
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
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }
                        }
                        .frame(width: 36, height: 36)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Làm mới danh sách video" : "Refresh Video Feed")
                }

                // Parent Lock Button (44x44pt hit target)
                if !usePadSplit || isPadSidebarCollapsed {
                    Button {
                        activeSheet = .parentGate
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(readableAccent)
                                .frame(width: 36, height: 36)
                                .background(readableAccent.opacity(colorScheme == .dark ? 0.20 : 0.12))
                                .clipShape(Circle())

                            if !store.pendingVideos.isEmpty {
                                Circle()
                                    .fill(activeAccent)
                                    .frame(width: 9, height: 9)
                                    .offset(x: 1, y: -1)
                            }
                        }
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityLabel(store.language == .vi ? "Chế độ Phụ huynh" : "Parent Mode")
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, isCompactHeight ? 2 : 4)
            .padding(.bottom, store.festiveTheme == .classic ? (isCompactHeight ? 2 : 4) : 2)

            if store.festiveTheme == .classic {
                Divider().opacity(0.45)
            } else {
                FestiveHeaderGarland(theme: store.festiveTheme, colorScheme: colorScheme).equatable()
            }
        }
        .background(.regularMaterial)
    }

    private var searchFieldRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(
                store.language == .vi ? "Tìm video..." : "Search videos...",
                text: $store.searchQuery
            )
            .font(.system(.subheadline, design: .rounded))
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
            .submitLabel(.search)
            .focused($isSearchFieldFocused)

            if !store.searchQuery.isEmpty {
                Button { store.searchQuery = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(store.language == .vi ? "Xóa tìm kiếm" : "Clear Search")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                            Text(tab.title(lang: store.language))
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(active ? activeAccent : Color(uiColor: .secondarySystemGroupedBackground))
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .accessibilityAddTraits(active ? .isSelected : [])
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

                // Clean Native Category Filter Bar (Rounded Rectangles, Zero Drop-Shadow Clutter)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(LearningCategory.allCases) { cat in
                            let selected = store.selectedCategory == cat
                            let pillColor = (cat == .all) ? activeAccent : cat.accentColor
                            Button {
                                HapticFeedback.selectionChanged()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                    store.selectedCategory = cat
                                    homeDisplayLimit = 48
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: cat.iconName)
                                        .font(.system(size: 13, weight: .semibold))
                                    Text(cat.title(lang: store.language))
                                        .font(.system(.subheadline, design: .rounded).weight(selected ? .bold : .semibold))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .frame(minHeight: 36)
                                .background(selected ? pillColor : Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(selected ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .padding(.top, 8)

                // Active Channel Filter Banner (Shown only when a channel was chosen from Channels tab — keeps Home feed uncluttered!)
                if let selChId = store.selectedChannelId,
                   let selCh = store.approvedChannelsForActiveChild.first(where: { $0.id == selChId }) {
                    HStack(spacing: 10) {
                        ChannelAvatarView(
                            name: selCh.name,
                            colorHex: selCh.avatarColorHex,
                            avatarURLString: selCh.avatarURL,
                            size: 30
                        )
                        VStack(alignment: .leading, spacing: 1) {
                            Text(selCh.name)
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(store.language == .vi ? "Đang lọc theo kênh" : "Filtering by channel")
                                .font(.system(.caption2, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Button {
                            HapticFeedback.selectionChanged()
                            withAnimation(.easeInOut(duration: 0.18)) {
                                store.selectedChannelId = nil
                                store.selectedPlaylistId = nil
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                                .background(Color(uiColor: .tertiarySystemFill))
                                .clipShape(Circle())
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityLabel(store.language == .vi ? "Bỏ lọc kênh \(selCh.name)" : "Clear channel filter")
                    }
                    .padding(.leading, 12)
                    .padding(.trailing, 4)
                    .padding(.vertical, 4)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 14)

                    // Direct Playlist Filter Strip when this channel has multiple playlists
                    if selCh.playlists.count >= 2 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Button {
                                    HapticFeedback.selectionChanged()
                                    store.selectedPlaylistId = nil
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "list.bullet.rectangle")
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(store.language == .vi ? "Tất cả Playlist" : "All Playlists")
                                            .font(.system(.caption, design: .rounded).weight(.bold))
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(store.selectedPlaylistId == nil ? activeAccent : Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(store.selectedPlaylistId == nil ? Color.white : Color.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                                .buttonStyle(TactileControlButtonStyle())

                                ForEach(selCh.playlists) { pl in
                                    let active = store.selectedPlaylistId == pl.id
                                    Button {
                                        HapticFeedback.selectionChanged()
                                        store.selectedPlaylistId = active ? nil : pl.id
                                    } label: {
                                        Text("\(pl.title) (\(pl.videoIDs.count))")
                                            .font(.system(.caption, design: .rounded).weight(.bold))
                                            .lineLimit(1)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(active ? Color.purple : Color(uiColor: .secondarySystemGroupedBackground))
                                            .foregroundStyle(active ? Color.white : Color.primary)
                                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    }
                                    .buttonStyle(TactileControlButtonStyle())
                                }
                            }
                            .padding(.horizontal, 14)
                        }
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
                                colorScheme: colorScheme,
                                onToggleFav: { store.toggleFavorite(vid) },
                                onTap: { store.playVideo(vid) }
                            )
                            .equatable()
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
            .frame(width: width, alignment: .leading)
        }
        .frame(width: width)
        .clipped()
        .coordinateSpace(name: "kidsScrollSpace")
        .modifier(KidsPullToRefreshModifier {
            homeDisplayLimit = 48
            await store.pullToRefreshFeedAsync()
        })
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
                            .shadow(color: store.festiveTheme == .classic ? Color.clear : Color.black.opacity(0.05), radius: 5, y: 2)
                        }
                        .buttonStyle(TactileVideoButtonStyle(cornerRadius: 20))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, usePadSplit ? 24 : 88)
            }
            .frame(width: width, alignment: .leading)
        }
        .frame(width: width)
        .clipped()
        .coordinateSpace(name: "kidsScrollSpace")
    }

    // MARK: - Tab 3: Visual Approved Channels Grid

    private func channelsDirectoryView(width: CGFloat, usePadSplit: Bool) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: width >= 720 ? 3 : 2)
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                ScrollOffsetAnchor()
                pullToRefreshHeader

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
                                .shadow(color: store.festiveTheme == .classic ? Color.clear : Color.black.opacity(0.05), radius: 5, y: 2)
                            }
                            .buttonStyle(TactileVideoButtonStyle(cornerRadius: 20))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, usePadSplit ? 24 : 88)
                }
            }
            .frame(width: width, alignment: .leading)
        }
        .frame(width: width)
        .clipped()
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
                    VStack(spacing: 12) {
                        Image(systemName: "heart.circle.fill")
                            .font(.system(size: 46))
                            .foregroundStyle(activeAccent.opacity(0.55))
                        Text(store.language == .vi ? "Chưa có video yêu thích" : "No favorites yet")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                        Text(store.language == .vi ? "Chạm biểu tượng trái tim trên bất kỳ video nào để lưu vào đây." : "Tap the heart icon on any video to save it here.")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                        Button {
                            selectBottomTab(.home, withHaptic: true)
                        } label: {
                            Text(store.language == .vi ? "Khám phá Trang chủ" : "Explore Home")
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                .padding(.horizontal, 18)
                                .frame(minHeight: 44)
                                .background(activeAccent)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 64)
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
                                colorScheme: colorScheme,
                                onToggleFav: { store.toggleFavorite(vid) },
                                onTap: { store.playVideo(vid) }
                            )
                            .equatable()
                        }
                    }
                    .padding(.horizontal, hasCornerArt ? 16 : 14)
                    .padding(.top, hasCornerArt ? 18 : 12)
                    .padding(.bottom, usePadSplit ? 24 : 88)
                }
            }
            .frame(width: width, alignment: .leading)
        }
        .frame(width: width)
        .clipped()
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
                    VStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 46))
                            .foregroundStyle(activeAccent.opacity(0.55))
                        Text(store.language == .vi ? "Chưa có lịch sử xem" : "No history yet")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                        Text(store.language == .vi ? "Các video bé đã xem sẽ xuất hiện ở đây để mở lại nhanh." : "Videos your child watches will appear here for quick replay.")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                        Button {
                            selectBottomTab(.home, withHaptic: true)
                        } label: {
                            Text(store.language == .vi ? "Khám phá Trang chủ" : "Explore Home")
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                .padding(.horizontal, 18)
                                .frame(minHeight: 44)
                                .background(activeAccent)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 64)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(entries) { entry in
                            if let vid = videoMap[entry.videoId] {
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
            .frame(width: width, alignment: .leading)
        }
        .frame(width: width)
        .clipped()
        .coordinateSpace(name: "kidsScrollSpace")
    }

    // MARK: - Modern Swipeable Floating Glass Bottom Bar (Tap + Swipe/Scrub + Haptics)

    private var floatingBottomNavBar: some View {
        let tabs = KidsTab.allCases
        let isDark = (colorScheme == .dark)
        let inactiveColor = isDark ? Color.white.opacity(0.78) : Color(uiColor: .secondaryLabel)

        return GeometryReader { barGeo in
            let horizontalInset: CGFloat = 6
            let innerWidth = max(1, barGeo.size.width - horizontalInset * 2)

            HStack(spacing: 2) {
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
                        VStack(spacing: 2) {
                            Image(systemName: tab.iconName)
                                .symbolRenderingMode(.monochrome)
                                .font(.system(size: active ? 18 : 17, weight: active ? .bold : .medium))
                                .scaleEffect(active && navIsDragging ? 1.06 : 1.0)
                            Text(tab.title(lang: store.language))
                                .font(.system(.caption2, design: .rounded).weight(active ? .bold : .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .padding(.horizontal, 2)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(
                            ZStack {
                                if active {
                                    Capsule()
                                        .fill(activeAccent)
                                        .matchedGeometryEffect(id: "floatingActiveTabPill", in: bottomNavNamespace)
                                }
                            }
                        )
                        .foregroundStyle(active ? Color.white : inactiveColor)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tab.title(lang: store.language))
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, horizontalInset)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Single clean glass layer — zero double-stacking or competing dual shadows
            .background(Capsule().fill(.ultraThinMaterial))
            .overlay(
                Capsule().stroke(
                    store.festiveTheme == .classic
                        ? Color.primary.opacity(isDark ? 0.16 : 0.10)
                        : activeAccent.opacity(isDark ? 0.42 : 0.30),
                    lineWidth: store.festiveTheme == .classic ? 0.7 : 1.1
                )
            )
            .clipShape(Capsule())
            .shadow(color: Color.black.opacity(isDark ? 0.32 : 0.10), radius: 10, y: 4)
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
        let hasActiveFilter = !store.searchQuery.isEmpty || store.selectedCategory != .all || store.selectedChannelId != nil || store.selectedPlaylistId != nil
        return VStack(spacing: 14) {
            Image(systemName: hasActiveFilter ? "magnifyingglass" : "play.tv.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(activeAccent.opacity(0.78))

            Text(
                hasActiveFilter
                    ? (store.language == .vi ? "Không tìm thấy video phù hợp" : "No matching videos found")
                    : (store.language == .vi ? "Chưa có video nào" : "No videos yet")
            )
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(.primary)

            Text(
                hasActiveFilter
                    ? (store.language == .vi ? "Thử xóa bộ lọc hiện tại hoặc tìm bằng từ khóa khác." : "Try clearing your active filters or using a different keyword.")
                    : (store.language == .vi ? "Phụ huynh có thể thêm kênh YouTube an toàn hoặc làm mới danh sách." : "Parents can add approved YouTube channels or refresh the feed.")
            )
            .font(.system(.subheadline, design: .rounded))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)

            HStack(spacing: 10) {
                if hasActiveFilter {
                    Button {
                        HapticFeedback.selectionChanged()
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.searchQuery = ""
                            store.selectedCategory = .all
                            store.selectedChannelId = nil
                            store.selectedPlaylistId = nil
                            showSearchBar = false
                        }
                    } label: {
                        Text(store.language == .vi ? "Xóa bộ lọc" : "Clear Filters")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(activeAccent)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(TactileControlButtonStyle())
                } else {
                    Button {
                        activeSheet = .parentGate
                    } label: {
                        Text(store.language == .vi ? "Mở Cài đặt Phụ huynh" : "Open Parent Mode")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(activeAccent)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(TactileControlButtonStyle())

                    Button {
                        HapticFeedback.impactLight()
                        Task { await store.pullToRefreshFeedAsync() }
                    } label: {
                        Text(store.language == .vi ? "Làm mới" : "Refresh")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .foregroundStyle(.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(TactileControlButtonStyle())
                }
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 56)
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
}

// MARK: - Modern Visual Components

struct ChildAvatarPreview: View {
    let symbol: String
    let colorHex: String
    let size: CGFloat

    var body: some View {
        let baseColor = ColorHex.color(from: colorHex)
        ZStack {
            if symbol.hasPrefix("photo:") {
                if let customImg = ChildPhotoStorage.loadAvatarPhoto(symbol: symbol) {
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
                } else {
                    // Graceful fallback when a local photo avatar is synced to another device
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [baseColor.opacity(0.86), baseColor],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "face.smiling.fill")
                        .font(.system(size: size * 0.48, weight: .bold))
                        .foregroundStyle(.white)
                }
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

private struct KidsVideoCard: View, Equatable {
    let video: ManagedVideo
    let channelColor: Color
    let channelAvatarURL: String?
    let theme: FestiveTheme
    let showFrameCharacters: Bool
    let isFavorite: Bool
    let language: AppLanguage
    let colorScheme: ColorScheme
    let onToggleFav: () -> Void
    let onTap: () -> Void

    static func == (lhs: KidsVideoCard, rhs: KidsVideoCard) -> Bool {
        lhs.video == rhs.video
            && lhs.channelAvatarURL == rhs.channelAvatarURL
            && lhs.theme == rhs.theme
            && lhs.showFrameCharacters == rhs.showFrameCharacters
            && lhs.isFavorite == rhs.isFavorite
            && lhs.language == rhs.language
            && lhs.colorScheme == rhs.colorScheme
    }
    private var themeAccent: Color { theme.accentColor }
    private var readableThemeAccent: Color { theme.readableAccentColor(for: colorScheme) }
    private var isClassic: Bool { theme == .classic }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 1. Primary Video Thumbnail Tap Area (Decoupled from Favorite Heart Button — zero gesture conflict!)
            Button(action: onTap) {
                Color(uiColor: .secondarySystemFill)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .overlay(SafeThumbnailView(urls: video.thumbnailCandidateURLs, maxPixelSize: 720))
                    .clipped()
                    .overlay(
                        HStack(spacing: 3) {
                            if video.isShortVideo {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 9, weight: .black))
                            }
                            Text(video.isShortVideo ? "SHORTS" : video.durationText)
                                .font(.system(.caption2, design: .rounded).weight(.bold))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(video.isShortVideo ? themeAccent : Color.black.opacity(0.78))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(8),
                        alignment: .bottomTrailing
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.primary.opacity(0.08), lineWidth: 0.6)
                    )
            }
            .buttonStyle(TactileVideoButtonStyle(cornerRadius: 14))
            .accessibilityLabel(video.title)

            // 2. Metadata Row: Title/Channel Tap Area + Sibling 44x44pt Favorite Button
            HStack(alignment: .center, spacing: 2) {
                Button(action: onTap) {
                    HStack(alignment: .top, spacing: 9) {
                        ZStack {
                            Circle()
                                .fill(channelColor)
                                .frame(width: 34, height: 34)
                                .overlay(
                                    Text(String(video.channelName.prefix(1)).uppercased())
                                        .font(.system(size: 13, weight: .black, design: .rounded))
                                        .foregroundStyle(.white)
                                )
                            if let urlStr = channelAvatarURL, let url = URL(string: urlStr) {
                                SafeThumbnailView(url: url, fallbackIcon: "person.fill", maxPixelSize: 200)
                                    .frame(width: 34, height: 34)
                                    .clipShape(Circle())
                            }
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(video.title)
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)

                            Text("\(video.channelName) • \(video.primaryCategory.title(lang: language))")
                                .font(.system(.caption, design: .rounded).weight(.medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                // Independent 44x44pt Favorite Button (Never nested inside outer Button!)
                Button {
                    HapticFeedback.selectionChanged()
                    onToggleFav()
                } label: {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(isFavorite ? readableThemeAccent : Color(uiColor: .secondaryLabel))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactileControlButtonStyle())
                .accessibilityLabel(
                    language == .vi
                        ? (isFavorite ? "Bỏ yêu thích \(video.title)" : "Thêm vào yêu thích \(video.title)")
                        : (isFavorite ? "Remove from Favorites" : "Add to Favorites")
                )
            }
            .padding(.horizontal, isClassic ? 2 : 2)
        }
        .padding(isClassic ? 0 : 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(isClassic ? Color.clear : Color(uiColor: .systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: isClassic ? 14 : 19, style: .continuous))
        .overlay(
            Group {
                if !isClassic {
                    FestiveVideoCardFrameOverlay(theme: theme, cornerRadius: 19, showCornerCharacters: showFrameCharacters, colorScheme: colorScheme).equatable()
                }
            }
        )
        .shadow(
            color: isClassic ? Color.clear : theme.accentColor.opacity(0.14),
            radius: isClassic ? 0 : 8,
            y: isClassic ? 0 : 3
        )
    }
}

// MARK: - Child Switcher & Time's Up Screen

private struct ChildProfileSwitcherSheet: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 14) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(store.children) { child in
                            let selected = child.id == store.activeChild.id
                            Button {
                                HapticFeedback.selectionChanged()
                                store.switchActiveChild(child.id)
                                dismiss()
                            } label: {
                                VStack(spacing: 10) {
                                    ChildAvatarBadge(child: child, size: 68)
                                        .shadow(color: ColorHex.color(from: child.avatarColorHex).opacity(0.28), radius: 6, y: 3)

                                    Text(child.nickname)
                                        .font(.system(.headline, design: .rounded).weight(.bold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)

                                    HStack(spacing: 4) {
                                        Image(systemName: "clock.fill")
                                            .font(.caption2)
                                        Text("\(child.dailyLimitMinutes)p")
                                            .font(.caption.weight(.bold))
                                    }
                                    .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 18)
                                .padding(.horizontal, 8)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .stroke(selected ? store.festiveTheme.accentColor : Color.clear, lineWidth: 2.5)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .buttonStyle(TactileVideoButtonStyle(cornerRadius: 20))
                            .accessibilityLabel(
                                store.language == .vi
                                    ? "Hồ sơ \(child.nickname), giới hạn \(child.dailyLimitMinutes) phút mỗi ngày"
                                    : "Profile \(child.nickname), \(child.dailyLimitMinutes) minutes daily limit"
                            )
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }

                    Text(
                        store.language == .vi
                            ? "Phụ huynh có thể đổi ảnh Chibi, ảnh từ Thư viện hoặc tên bé trong Chế độ Phụ huynh → Bé."
                            : "Parents can customize Chibi avatars, Photos, or names in Parent Mode → Kids."
                    )
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(store.language == .vi ? "Chọn bé" : "Profiles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.language == .vi ? "Đóng" : "Close") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Child Profile Editor Sheet (Parent-Protected: Photo Library + 3 Chibi Portraits + 12 Cute Icons + Age Band)

struct ChildProfileEditorSheet: View {
    @ObservedObject var store: KidsTubeStore
    let child: ChildProfile
    @Environment(\.dismiss) private var dismiss

    @State private var nickname: String = ""
    @State private var selectedSymbol: String = ""
    @State private var selectedHex: String = "FF6B35"
    @State private var selectedAgeBand: String = "6-8"
    @State private var showPhotoPicker = false
    @State private var pendingPickedImage: UIImage? = nil

    private var accent: Color { store.festiveTheme.accentColor }

    private let cuteColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(spacing: 12) {
                        Group {
                            if let stagedImg = pendingPickedImage {
                                Image(uiImage: stagedImg)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 96, height: 96)
                                    .clipShape(Circle())
                                    .overlay(
                                        Circle()
                                            .stroke(ColorHex.color(from: selectedHex).opacity(0.88), lineWidth: 5.0)
                                    )
                            } else {
                                ChildAvatarPreview(symbol: selectedSymbol, colorHex: selectedHex, size: 96)
                            }
                        }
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

                        TextField(store.language == .vi ? "Tên bé" : "Child Name", text: $nickname)
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .submitLabel(.done)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .frame(maxWidth: 260)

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
                                        .foregroundStyle(active ? Color.white : Color.primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(TactileControlButtonStyle())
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
                            systemImage: "person.2.crop.square.stack.fill"
                        )
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))

                        LazyVGrid(columns: cuteColumns, spacing: 10) {
                            ForEach(ChildProfile.chibiOptions) { opt in
                                let isChosen = (pendingPickedImage == nil) && (selectedSymbol == opt.symbolValue)
                                Button {
                                    HapticFeedback.selectionChanged()
                                    withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                                        pendingPickedImage = nil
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
                                            .foregroundStyle(isChosen ? accent : Color.primary)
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
                                let isChosen = (pendingPickedImage == nil) && (selectedSymbol == opt.symbolValue)
                                Button {
                                    HapticFeedback.selectionChanged()
                                    withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                                        pendingPickedImage = nil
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
                                            .foregroundStyle(isChosen ? accent : Color.primary)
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

                        LazyVGrid(columns: cuteColumns, spacing: 8) {
                            ForEach(ChildProfile.avatarColorSwatches, id: \.self) { hex in
                                let active = selectedHex.uppercased() == hex.uppercased()
                                Button {
                                    HapticFeedback.selectionChanged()
                                    selectedHex = hex
                                } label: {
                                    Circle()
                                        .fill(ColorHex.color(from: hex))
                                        .frame(width: 34, height: 34)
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
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .accessibilityLabel(store.language == .vi ? "Chọn màu viền #\(hex)" : "Select rim color #\(hex)")
                                .accessibilityAddTraits(active ? .isSelected : [])
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(store.language == .vi ? "Chỉnh sửa hồ sơ bé" : "Edit Child Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.language == .vi ? "Hủy" : "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        saveChanges()
                    } label: {
                        Text(store.language == .vi ? "Lưu" : "Save")
                            .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    }
                    .disabled(nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $showPhotoPicker) {
                ChildPhotoPicker { pickedImage in
                    HapticFeedback.selectionChanged()
                    pendingPickedImage = pickedImage
                }
            }
            .onAppear {
                nickname = child.nickname
                selectedSymbol = child.avatarSymbol
                selectedHex = child.avatarColorHex
                selectedAgeBand = child.ageBand
                pendingPickedImage = nil
            }
        }
        .navigationViewStyle(.stack)
    }

    private func saveChanges() {
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var finalSymbol = selectedSymbol
        if let stagedImg = pendingPickedImage,
           let savedSymbol = ChildPhotoStorage.saveAvatarPhoto(stagedImg, for: child.id) {
            finalSymbol = savedSymbol
        }
        var updated = child
        updated.nickname = trimmed
        updated.avatarSymbol = finalSymbol
        updated.avatarColorHex = selectedHex
        updated.ageBand = selectedAgeBand
        store.updateChild(updated)
        HapticFeedback.selectionChanged()
        store.showToast(
            store.language == .vi ? "Đã cập nhật hồ sơ \(trimmed)!" : "Updated \(trimmed)'s profile!",
            isError: false
        )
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
                HapticFeedback.selectionChanged()
                onOpenParentGate()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill")
                    Text(store.language == .vi ? "Mở khóa Phụ huynh" : "Parent Unlock")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                }
                .padding(.horizontal, 26)
                .frame(minHeight: 48)
                .background(store.festiveTheme.accentColor)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(TactileControlButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }
}
