import SwiftUI

// MARK: - Root Kids Mode Shell (Dedicated iPhone Bottom TabBar + Dedicated iPad Sidebar)

struct KidsTubeRootView: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @State private var showParentGate = false
    @State private var showParentDashboard = false
    @State private var showSearchBar = false
    @State private var showChildSwitcher = false

    private var isPadRegular: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .regular
    }

    private var isCompactHeight: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(uiColor: .systemGroupedBackground)
                    .ignoresSafeArea()

                if isPadRegular && geo.size.width >= 740 {
                    HStack(spacing: 0) {
                        iPadSidebar
                        Divider()
                        mainColumn(availableWidth: geo.size.width - 230)
                    }
                } else {
                    VStack(spacing: 0) {
                        mainColumn(availableWidth: geo.size.width)
                        if !isCompactHeight {
                            iPhoneBottomTabBar
                        }
                    }
                }

                if store.isTimeLimitLocked {
                    TimeLimitLockedView(store: store) {
                        showParentGate = true
                    }
                    .transition(.opacity)
                    .zIndex(8)
                }

                if let video = store.activeVideo {
                    KidsPlayerOverlay(video: video, store: store)
                        .transition(.opacity)
                        .zIndex(12)
                }

                if let toast = store.toastMessage {
                    VStack {
                        Spacer()
                        HStack(spacing: 8) {
                            Image(systemName: store.toastIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            Text(toast)
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .lineLimit(2)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .background(store.toastIsError ? BrandPalette.red : Color(uiColor: .label).opacity(0.92))
                        .foregroundStyle(store.toastIsError ? Color.white : Color(uiColor: .systemBackground))
                        .clipShape(Capsule())
                        .shadow(color: Color.black.opacity(0.18), radius: 8, y: 4)
                        .padding(.bottom, 22)
                    }
                    .zIndex(25)
                }
            }
        }
        .preferredColorScheme(store.themeMode.colorScheme)
        .sheet(isPresented: $showParentGate) {
            ParentAuthGateSheet(store: store) {
                showParentGate = false
                showParentDashboard = true
            }
        }
        .sheet(isPresented: $showParentDashboard) {
            ParentDashboardSheet(store: store)
        }
        .sheet(isPresented: $showChildSwitcher) {
            ChildProfileSwitcherSheet(store: store)
        }
    }

    // MARK: - Dedicated iPad Left Sidebar

    private var iPadSidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            KidsTubeBrandMark(compact: false)
                .padding(.horizontal, 16)
                .padding(.top, 14)

            Button {
                showChildSwitcher = true
            } label: {
                HStack(spacing: 10) {
                    ChildAvatarBadge(child: store.activeChild, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.activeChild.nickname)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(remainingTimeBadge)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .padding(10)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)

            VStack(spacing: 4) {
                ForEach(KidsTab.allCases) { tab in
                    let active = store.selectedTab == tab
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.selectedTab = tab
                            if tab == .home { store.selectedChannelId = nil }
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: tab.iconName)
                                .font(.system(size: 16, weight: .bold))
                                .frame(width: 24)
                            Text(tab.title(lang: store.language))
                                .font(.system(.subheadline, design: .rounded).weight(active ? .bold : .semibold))
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(active ? BrandPalette.red.opacity(0.13) : Color.clear)
                        .foregroundStyle(active ? BrandPalette.red : Color.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            Button {
                showParentGate = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill")
                    Text(store.language == .vi ? "Chế độ Phụ huynh" : "Parent Mode")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                    Spacer()
                    if !store.pendingVideos.isEmpty {
                        Text("\(store.pendingVideos.count)")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(BrandPalette.red)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(BrandPalette.red.opacity(0.12))
                .foregroundStyle(BrandPalette.red)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.bottom, 16)
        }
        .frame(width: 230)
        .background(Color(uiColor: .systemBackground))
    }

    // MARK: - Main Content Column

    private func mainColumn(availableWidth: CGFloat) -> some View {
        VStack(spacing: 0) {
            topHeader(showBrandAndChild: !(isPadRegular && availableWidth + 230 >= 740))

            if showSearchBar && !isPadRegular {
                searchFieldRow
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            switch store.selectedTab {
            case .home:
                homeFeed(width: availableWidth)
            case .categories:
                categoriesDirectoryView(width: availableWidth)
            case .channels:
                channelsDirectoryView(width: availableWidth)
            case .favorites:
                favoritesView(width: availableWidth)
            case .history:
                historyView(width: availableWidth)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Top Header

    private func topHeader(showBrandAndChild: Bool) -> some View {
        HStack(spacing: 10) {
            if showBrandAndChild {
                Button {
                    store.selectedTab = .home
                    store.selectedCategory = .all
                    store.selectedChannelId = nil
                    store.searchQuery = ""
                } label: {
                    KidsTubeBrandMark(compact: isCompactHeight)
                }
                .buttonStyle(.plain)
            }

            if isPadRegular {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(
                        store.language == .vi ? "Tìm trong thư viện đã duyệt..." : "Search approved library...",
                        text: $store.searchQuery
                    )
                    .font(.system(.subheadline, design: .rounded))
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)

                    if !store.searchQuery.isEmpty {
                        Button { store.searchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .frame(maxWidth: 420)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(Capsule())

                Spacer(minLength: 8)
            } else {
                Spacer(minLength: 4)

                Button {
                    showChildSwitcher = true
                } label: {
                    HStack(spacing: 6) {
                        ChildAvatarBadge(child: store.activeChild, size: 26)
                        if !isCompactHeight {
                            Text(store.activeChild.nickname)
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                    }
                    .padding(.leading, 4)
                    .padding(.trailing, isCompactHeight ? 4 : 10)
                    .padding(.vertical, 4)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        showSearchBar.toggle()
                        if !showSearchBar { store.searchQuery = "" }
                    }
                } label: {
                    Image(systemName: showSearchBar ? "xmark" : "magnifyingglass")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(showSearchBar ? .white : .primary)
                        .frame(width: 34, height: 34)
                        .background(showSearchBar ? BrandPalette.red : Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            Button {
                store.syncAllApprovedChannels(silent: false)
            } label: {
                Group {
                    if store.isSyncing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }
                .frame(width: 34, height: 34)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(Circle())
            }
            .buttonStyle(.plain)

            if showBrandAndChild {
                Button {
                    showParentGate = true
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(BrandPalette.red)
                            .frame(width: 34, height: 34)
                            .background(BrandPalette.red.opacity(0.13))
                            .clipShape(Circle())

                        if !store.pendingVideos.isEmpty {
                            Circle()
                                .fill(BrandPalette.red)
                                .frame(width: 9, height: 9)
                                .offset(x: 2, y: -2)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, isCompactHeight ? 7 : 10)
        .background(Color(uiColor: .systemBackground))
        .overlay(Divider().opacity(0.45), alignment: .bottom)
    }

    private var searchFieldRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(
                store.language == .vi ? "Tìm trong thư viện đã duyệt..." : "Search approved library...",
                text: $store.searchQuery
            )
            .font(.system(.subheadline, design: .rounded))
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)

            if !store.searchQuery.isEmpty {
                Button { store.searchQuery = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(Capsule())
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(uiColor: .systemBackground))
        .overlay(Divider().opacity(0.45), alignment: .bottom)
    }

    // MARK: - Tab 1: Home Feed

    private func homeFeed(width: CGFloat) -> some View {
        let cols = makeVideoGridColumns(for: width)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(LearningCategory.allCases) { cat in
                            let selected = store.selectedCategory == cat
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    store.selectedCategory = cat
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: cat.iconName)
                                        .font(.system(size: 12, weight: .bold))
                                    Text(cat.title(lang: store.language))
                                        .font(.system(.footnote, design: .rounded).weight(.bold))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(selected ? cat.accentColor : Color(uiColor: .systemBackground))
                                .foregroundStyle(selected ? .white : .primary)
                                .overlay(
                                    Capsule().stroke(selected ? Color.clear : Color(uiColor: .separator).opacity(0.25), lineWidth: 0.8)
                                )
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 12)

                if !store.approvedChannelsForActiveChild.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ChannelChipButton(
                                title: store.language == .vi ? "Tất cả kênh" : "All Channels",
                                initial: "★",
                                color: BrandPalette.red,
                                avatarURL: nil,
                                isSelected: store.selectedChannelId == nil
                            ) {
                                store.selectedChannelId = nil
                            }

                            ForEach(store.approvedChannelsForActiveChild) { ch in
                                ChannelChipButton(
                                    title: ch.name,
                                    initial: String(ch.name.prefix(1)).uppercased(),
                                    color: ColorHex.color(from: ch.avatarColorHex),
                                    avatarURL: ch.avatarURL,
                                    isSelected: store.selectedChannelId == ch.id
                                ) {
                                    store.selectedChannelId = (store.selectedChannelId == ch.id) ? nil : ch.id
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                if store.searchQuery.isEmpty && store.selectedCategory == .all && store.selectedChannelId == nil && !store.continueWatchingVideos.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.language == .vi ? "Tiếp tục xem" : "Continue Watching")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .padding(.horizontal, 16)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(store.continueWatchingVideos.prefix(6), id: \.video.id) { item in
                                    Button {
                                        store.playVideo(item.video)
                                    } label: {
                                        HStack(spacing: 10) {
                                            Color(uiColor: .secondarySystemFill)
                                                .frame(width: 112, height: 63)
                                                .overlay(SafeThumbnailView(url: item.video.thumbnailURL))
                                                .clipped()
                                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(item.video.title)
                                                    .font(.system(.caption, design: .rounded).weight(.bold))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(2)
                                                Text(store.language == .vi ? "Đang xem ở \(formatClock(item.position))" : "Resume at \(formatClock(item.position))")
                                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                                    .foregroundStyle(BrandPalette.red)
                                            }
                                            .frame(width: 145, alignment: .leading)
                                        }
                                        .padding(8)
                                        .background(Color(uiColor: .systemBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }

                let items = store.filteredKidsVideos
                if items.isEmpty {
                    emptySearchOrFeedView
                } else {
                    LazyVGrid(columns: cols, alignment: .center, spacing: 16) {
                        ForEach(items) { vid in
                            KidsVideoCard(
                                video: vid,
                                channelColor: store.channelColor(for: vid.channelId),
                                channelAvatarURL: store.channelAvatarURL(for: vid.channelId),
                                isFavorite: store.isFavorite(vid.id),
                                language: store.language,
                                onToggleFav: { store.toggleFavorite(vid) },
                                onTap: { store.playVideo(vid) }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: - Tab 2: 7 Learning Categories Directory

    private func categoriesDirectoryView(width: CGFloat) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 14), count: width >= 720 ? 3 : 2)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(store.language == .vi ? "Danh mục học tập" : "Learning Topics")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                LazyVGrid(columns: cols, spacing: 14) {
                    ForEach(LearningCategory.contentCategories) { cat in
                        let count = store.approvedVideosForActiveChild.filter { $0.categories.contains(cat) }.count
                        Button {
                            store.selectedCategory = cat
                            store.selectedChannelId = nil
                            store.selectedTab = .home
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    ZStack {
                                        Circle()
                                            .fill(cat.accentColor.opacity(0.16))
                                            .frame(width: 44, height: 44)
                                        Image(systemName: cat.iconName)
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundStyle(cat.accentColor)
                                    }
                                    Spacer()
                                    Text("\(count)")
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(cat.accentColor.opacity(0.14))
                                        .foregroundStyle(cat.accentColor)
                                        .clipShape(Capsule())
                                }

                                Text(cat.title(lang: store.language))
                                    .font(.system(.headline, design: .rounded).weight(.bold))
                                    .foregroundStyle(.primary)

                                Text(cat.subtopics(lang: store.language).prefix(3).joined(separator: " • "))
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
                            .background(Color(uiColor: .systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: Color.black.opacity(0.05), radius: 6, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
    }

    // MARK: - Tab 3: Approved Channels Directory

    private func channelsDirectoryView(width: CGFloat) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 14), count: width >= 720 ? 3 : 2)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(store.language == .vi ? "Kênh đã được phê duyệt" : "Approved Channels")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                if store.approvedChannelsForActiveChild.isEmpty {
                    emptySearchOrFeedView
                } else {
                    LazyVGrid(columns: cols, spacing: 14) {
                        ForEach(store.approvedChannelsForActiveChild) { ch in
                            let vidCount = store.approvedVideosForActiveChild.filter { $0.channelId == ch.id }.count
                            Button {
                                store.selectedChannelId = ch.id
                                store.selectedCategory = .all
                                store.selectedTab = .home
                            } label: {
                                VStack(spacing: 10) {
                                    ChannelAvatarView(
                                        name: ch.name,
                                        colorHex: ch.avatarColorHex,
                                        avatarURLString: ch.avatarURL,
                                        size: 58
                                    )

                                    Text(ch.name)
                                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)

                                    Text("\(ch.category.title(lang: store.language)) • \(vidCount) video")
                                        .font(.system(.caption, design: .rounded))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity)
                                .background(Color(uiColor: .systemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .shadow(color: Color.black.opacity(0.05), radius: 6, y: 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: - Tab 4: Favorites

    private func favoritesView(width: CGFloat) -> some View {
        let cols = makeVideoGridColumns(for: width)
        let items = store.favoriteVideosForActiveChild
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(store.language == .vi ? "Video yêu thích của \(store.activeChild.nickname)" : "\(store.activeChild.nickname)'s Favorites")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                if items.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "heart.circle")
                            .font(.system(size: 46))
                            .foregroundStyle(.secondary)
                        Text(store.language == .vi ? "Bé chưa thả tim video nào." : "No favorite videos yet.")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 70)
                } else {
                    LazyVGrid(columns: cols, spacing: 16) {
                        ForEach(items) { vid in
                            KidsVideoCard(
                                video: vid,
                                channelColor: store.channelColor(for: vid.channelId),
                                channelAvatarURL: store.channelAvatarURL(for: vid.channelId),
                                isFavorite: true,
                                language: store.language,
                                onToggleFav: { store.toggleFavorite(vid) },
                                onTap: { store.playVideo(vid) }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: - Tab 5: Watch History

    private func historyView(width: CGFloat) -> some View {
        let entries = store.historyForActiveChild
        let videoMap = Dictionary(uniqueKeysWithValues: store.approvedVideosForActiveChild.map { ($0.id, $0) })
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(store.language == .vi ? "Lịch sử đã xem" : "Watch History")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .padding(.horizontal, 16)
                    .padding(.top, 14)

                if entries.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 46))
                            .foregroundStyle(.secondary)
                        Text(store.language == .vi ? "Chưa có video nào trong lịch sử." : "No watch history yet.")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 70)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(entries) { entry in
                            if let vid = videoMap[entry.videoId] {
                                Button {
                                    store.playVideo(vid)
                                } label: {
                                    HStack(spacing: 12) {
                                        Color(uiColor: .secondarySystemFill)
                                            .frame(width: 136, height: 76)
                                            .overlay(SafeThumbnailView(url: vid.thumbnailURL))
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(vid.title)
                                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)

                                            Text(vid.channelName)
                                                .font(.system(.caption, design: .rounded))
                                                .foregroundStyle(.secondary)

                                            if entry.lastPositionSeconds >= 10 {
                                                Text(store.language == .vi ? "Xem tiếp từ \(formatClock(entry.lastPositionSeconds))" : "Resume at \(formatClock(entry.lastPositionSeconds))")
                                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                                    .foregroundStyle(BrandPalette.red)
                                            }
                                        }
                                        Spacer()
                                    }
                                    .padding(10)
                                    .background(Color(uiColor: .systemBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: - iPhone Bottom Tab Bar

    private var iPhoneBottomTabBar: some View {
        HStack(spacing: 4) {
            ForEach(KidsTab.allCases) { tab in
                let active = store.selectedTab == tab
                Button {
                    store.selectedTab = tab
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.iconName)
                            .font(.system(size: 20, weight: active ? .bold : .semibold))
                        Text(tab.title(lang: store.language))
                            .font(.system(size: 10, weight: active ? .bold : .medium, design: .rounded))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(active ? BrandPalette.red : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .background(Color(uiColor: .systemBackground))
        .overlay(Divider().opacity(0.5), alignment: .top)
    }

    private var emptySearchOrFeedView: some View {
        VStack(spacing: 12) {
            Image(systemName: store.searchQuery.isEmpty ? "play.tv.fill" : "magnifyingglass")
                .font(.system(size: 40))
                .foregroundStyle(BrandPalette.red.opacity(0.8))
            Text(
                store.searchQuery.isEmpty
                    ? (store.language == .vi ? "Chưa có video nào ở mục này." : "No approved videos here yet.")
                    : (store.language == .vi ? "Chưa tìm thấy video phù hợp. Bé hãy thử từ khóa khác nhé!" : "No matching videos found. Try another keyword!")
            )
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 56)
    }

    private var remainingTimeBadge: String {
        let mins = max(0, store.remainingSecondsToday / 60)
        return store.language == .vi ? "Còn \(mins) phút hôm nay" : "\(mins)m left today"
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
        return Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: count)
    }

    private func formatClock(_ totalSeconds: Int) -> String {
        let m = totalSeconds / 60
        let s = totalSeconds % 60
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Reusable Kids UI Components

struct KidsTubeBrandMark: View {
    let compact: Bool

    var body: some View {
        HStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(BrandPalette.red)
                    .frame(width: compact ? 32 : 36, height: compact ? 24 : 26)
                HStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(.white)
                        .frame(width: 3.5, height: compact ? 12 : 13)
                    Image(systemName: "play.fill")
                        .font(.system(size: compact ? 10 : 11, weight: .black))
                        .foregroundStyle(.white)
                }
            }

            if !compact {
                Text("KidsTube")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }
}

struct ChildAvatarBadge: View {
    let child: ChildProfile
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(ColorHex.color(from: child.avatarColorHex))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: child.avatarSymbol)
                    .font(.system(size: size * 0.48, weight: .bold))
                    .foregroundStyle(.white)
            )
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
                        SafeThumbnailView(url: url, fallbackIcon: "person.fill", maxPixelSize: 96)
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
            .padding(.trailing, 11)
            .padding(.vertical, 5)
            .background(isSelected ? color.opacity(0.14) : Color(uiColor: .systemBackground))
            .overlay(
                Capsule().stroke(isSelected ? color : Color(uiColor: .separator).opacity(0.25), lineWidth: isSelected ? 1.5 : 0.8)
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
    let isFavorite: Bool
    let language: AppLanguage
    let onToggleFav: () -> Void
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 9) {
                Color(uiColor: .secondarySystemFill)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .overlay(SafeThumbnailView(url: video.thumbnailURL))
                    .clipped()
                    .overlay(
                        Text(video.durationText)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.78))
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                            .padding(8),
                        alignment: .bottomTrailing
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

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
                            SafeThumbnailView(url: url, fallbackIcon: "person.fill", maxPixelSize: 120)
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
                            .frame(minHeight: 38, alignment: .topLeading)

                        HStack(spacing: 5) {
                            Text(video.channelName)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text("•")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(video.primaryCategory.title(lang: language))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(video.primaryCategory.accentColor.opacity(0.14))
                                .foregroundStyle(video.primaryCategory.accentColor)
                                .clipShape(Capsule())
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 0)

                    Button(action: onToggleFav) {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(isFavorite ? BrandPalette.red : .secondary)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 2)
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Color(uiColor: .systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Color.black.opacity(0.05), radius: 7, y: 3)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Child Switcher & Time's Up Screen

private struct ChildProfileSwitcherSheet: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                ForEach(store.children) { child in
                    Button {
                        store.switchActiveChild(child.id)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            ChildAvatarBadge(child: child, size: 42)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(child.nickname)
                                    .font(.system(.headline, design: .rounded))
                                    .foregroundStyle(.primary)
                                Text(store.language == .vi ? "Độ tuổi \(child.ageBand) • Giới hạn \(child.dailyLimitMinutes) phút/ngày" : "Age \(child.ageBand) • \(child.dailyLimitMinutes)m/day")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if child.id == store.activeChild.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(BrandPalette.red)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle(store.language == .vi ? "Chọn hồ sơ bé" : "Switch Child Profile")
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
                    .foregroundStyle(BrandPalette.red)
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
                    Text(store.language == .vi ? "Phụ huynh mở khóa" : "Parent Unlock")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(BrandPalette.red)
            .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }
}
