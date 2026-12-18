import SwiftUI
import UIKit

// MARK: - Parent Authentication Gate (Clean Visual PIN Keypad + Face ID / Touch ID)

struct ParentAuthGateSheet: View {
    @ObservedObject var store: KidsTubeStore
    let onUnlock: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var pinInput = ""
    @State private var confirmPinInput = ""
    @State private var isCreatingPIN = !ParentalSecurityVault.hasPIN
    @State private var lockoutSeconds = ParentalSecurityVault.remainingLockoutSeconds()
    @State private var errorMessage: String? = nil

    private let lockoutTicker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(store.festiveTheme.accentColor.opacity(0.14))
                            .frame(width: 76, height: 76)
                        Image(systemName: lockoutSeconds > 0 ? "lock.fill" : "lock.shield.fill")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(store.festiveTheme.accentColor)
                    }

                    Text(
                        isCreatingPIN
                            ? (store.language == .vi ? "Tạo mã PIN" : "Create PIN")
                            : (store.language == .vi ? "Chế độ Phụ huynh" : "Parent Mode")
                    )
                    .font(.system(.title2, design: .rounded).weight(.heavy))

                    SecureField("PIN (4–6)", text: $pinInput)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 210)
                        .multilineTextAlignment(.center)
                        .disabled(lockoutSeconds > 0)

                    if isCreatingPIN {
                        SecureField(store.language == .vi ? "Nhập lại PIN" : "Confirm PIN", text: $confirmPinInput)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 210)
                            .multilineTextAlignment(.center)
                    }

                    if lockoutSeconds > 0 {
                        let m = lockoutSeconds / 60
                        let s = lockoutSeconds % 60
                        Text(store.language == .vi ? String(format: "Tạm khóa %d:%02d", m, s) : String(format: "Locked %d:%02d", m, s))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrandPalette.red)
                    } else if let err = errorMessage {
                        Text(err)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrandPalette.red)
                    }

                    Button {
                        handleSubmit()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "lock.open.fill")
                            Text(isCreatingPIN ? (store.language == .vi ? "Lưu & Mở" : "Save") : (store.language == .vi ? "Mở khóa" : "Unlock"))
                                .font(.system(.headline, design: .rounded).weight(.bold))
                        }
                        .frame(maxWidth: 210)
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(store.festiveTheme.accentColor)
                    .clipShape(Capsule())
                    .disabled(lockoutSeconds > 0)

                    if !isCreatingPIN && store.biometricEnabled && ParentalSecurityVault.canUseBiometrics() {
                        Button {
                            Task {
                                let ok = await ParentalSecurityVault.authenticateBiometrics(
                                    reason: store.language == .vi ? "Mở Chế độ Phụ huynh Bắp Bơ TV" : "Unlock Parent Mode"
                                )
                                if ok { onUnlock() }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "faceid")
                                Text(ParentalSecurityVault.biometricLabel())
                                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(24)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .onReceive(lockoutTicker) { _ in
                if lockoutSeconds > 0 {
                    lockoutSeconds = ParentalSecurityVault.remainingLockoutSeconds()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func handleSubmit() {
        errorMessage = nil
        if isCreatingPIN {
            guard pinInput.count >= 4, pinInput.count <= 6, pinInput.allSatisfy({ $0.isNumber }) else {
                errorMessage = store.language == .vi ? "Cần 4–6 chữ số" : "4–6 digits required"
                return
            }
            guard pinInput == confirmPinInput else {
                errorMessage = store.language == .vi ? "PIN chưa khớp" : "PIN mismatch"
                return
            }
            if ParentalSecurityVault.savePIN(pinInput) { store.notifyParentalPINChanged(); onUnlock() }
        } else {
            switch ParentalSecurityVault.verifyPINWithLockout(pinInput) {
            case .success:
                onUnlock()
            case .invalid(let remaining):
                pinInput = ""
                errorMessage = store.language == .vi ? "Sai PIN (còn \(remaining) lần)" : "Wrong PIN (\(remaining) left)"
            case .locked(let seconds):
                pinInput = ""
                lockoutSeconds = seconds
                errorMessage = nil
            }
        }
    }
}

// MARK: - Modern Icon-First Parent Dashboard

enum ParentSectionTab: String, CaseIterable, Identifiable {
    case channels
    case videos
    case kidsTime
    case themesSettings

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .channels: return "play.rectangle.on.rectangle.fill"
        case .videos: return "film.fill"
        case .kidsTime: return "person.2.fill"
        case .themesSettings: return "paintpalette.fill"
        }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .channels: return lang == .vi ? "Kênh" : "Channels"
        case .videos: return lang == .vi ? "Video" : "Videos"
        case .kidsTime: return lang == .vi ? "Bé" : "Kids"
        case .themesSettings: return lang == .vi ? "Giao diện" : "Themes"
        }
    }
}

struct ParentDashboardSheet: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSection: ParentSectionTab = .channels

    private var accent: Color { store.festiveTheme.accentColor }

    private var parentSyncDotColor: Color {
        switch store.syncHealthState {
        case .synced: return .green
        case .syncing, .idle: return BrandPalette.blue
        case .warning: return .orange
        case .error: return BrandPalette.red
        case .disabled: return .secondary
        }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Visual 4-Icon Segmented Navigation Bar
                HStack(spacing: 8) {
                    ForEach(ParentSectionTab.allCases) { tab in
                        let active = selectedSection == tab
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                selectedSection = tab
                            }
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                VStack(spacing: 4) {
                                    Image(systemName: tab.iconName)
                                        .font(.system(size: 17, weight: .bold))
                                    Text(tab.title(lang: store.language))
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(active ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(active ? .white : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                if tab == .videos && !store.pendingVideos.isEmpty {
                                    Text("\(store.pendingVideos.count)")
                                        .font(.system(size: 10, weight: .black, design: .rounded))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(active ? Color.white : BrandPalette.red)
                                        .foregroundStyle(active ? accent : Color.white)
                                        .clipShape(Capsule())
                                        .offset(x: -5, y: 4)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(uiColor: .systemBackground))
                .overlay(Divider().opacity(0.4), alignment: .bottom)

                Group {
                    switch selectedSection {
                    case .channels:
                        ParentChannelsManagerView(store: store)
                    case .videos:
                        ParentVideosManagerView(store: store)
                    case .kidsTime:
                        ParentKidsTimeView(store: store)
                    case .themesSettings:
                        ParentThemesAndSettingsView(store: store)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .systemGroupedBackground))
            }
            .navigationTitle(store.language == .vi ? "Phụ huynh" : "Parents")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack(spacing: 10) {
                        Button {
                            store.syncAllApprovedChannels(silent: false)
                        } label: {
                            if store.isSyncing {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(accent)
                            }
                        }

                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                selectedSection = .themesSettings
                            }
                            store.triggerManualFamilySync()
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(parentSyncDotColor)
                                    .frame(width: 7, height: 7)
                                Image(systemName: store.syncHealthState.isSyncing ? "arrow.triangle.2.circlepath" : "icloud.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(parentSyncDotColor)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(parentSyncDotColor.opacity(0.12))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        store.flushSaveNow()
                        dismiss()
                    } label: {
                        Text(store.language == .vi ? "Xong" : "Done")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Tab 1: Modern Visual YouTube Channel Search & Manager

private struct ParentChannelsManagerView: View {
    @ObservedObject var store: KidsTubeStore

    @State private var liveQuery = ""
    @State private var liveResults: [YouTubeChannelSearchResult] = []
    @State private var isSearching = false
    @State private var searchError: String? = nil
    @State private var searchTask: Task<Void, Never>? = nil
    @State private var quickAddMode: ChannelModerationMode = .modeAAuto
    @State private var localFilter = ""
    @State private var showReorderSheet = false

    // Inline manual Video / Playlist add per channel
    @State private var expandedAddChannelId: String? = nil
    @State private var channelAddKind: Int = 1 // 0 = 1 Video, 1 = Playlist
    @State private var inlineInput = ""
    @State private var inlineTitle = ""
    @State private var isAddingInlinePlaylist = false

    private var accent: Color { store.festiveTheme.accentColor }

    private var filteredMyChannels: [ManagedChannel] {
        let q = localFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return store.channels }
        return store.channels.filter {
            $0.name.lowercased().contains(q)
                || $0.category.title(lang: .vi).lowercased().contains(q)
                || $0.category.title(lang: .en).lowercased().contains(q)
        }
    }

    private var hasNonDefaultChannels: Bool {
        store.channels.contains { $0.moderationMode != .modeAAuto }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // Card 1: Real-Time YouTube Search
                VStack(spacing: 10) {
                    HStack(spacing: 9) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(accent)

                        TextField(
                            store.language == .vi ? "Tìm kênh YouTube, @handle, link..." : "Search YouTube channels...",
                            text: $liveQuery
                        )
                        .font(.system(.subheadline, design: .rounded))
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .submitLabel(.search)
                        .onSubmit { triggerLiveSearch(immediate: true) }
                        .onChange(of: liveQuery) { _ in triggerLiveSearch(immediate: false) }

                        if isSearching {
                            ProgressView()
                        } else if !liveQuery.isEmpty {
                            Button {
                                liveQuery = ""
                                liveResults = []
                                searchError = nil
                                searchTask?.cancel()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(Capsule())

                    // Compact 3-Icon Mode Selector (Default = All Channel Videos)
                    HStack(spacing: 8) {
                        modeChip(.modeAAuto, icon: "play.square.stack.fill", label: store.language == .vi ? "Tất cả video" : "All Videos")
                        modeChip(.modeBPending, icon: "checkmark.shield.fill", label: store.language == .vi ? "Chờ duyệt" : "Queue")
                        modeChip(.modeCManual, icon: "hand.tap.fill", label: store.language == .vi ? "Thủ công" : "Manual")
                    }

                    if let err = searchError {
                        Text(err)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandPalette.red)
                    }

                    if !liveResults.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(liveResults) { result in
                                let added = store.isChannelAdded(result.id)
                                HStack(spacing: 10) {
                                    ChannelAvatarView(
                                        name: result.title,
                                        colorHex: result.suggestedCategory.defaultColorHex,
                                        avatarURLString: result.avatarURL,
                                        size: 40
                                    )

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(result.title)
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                                            .lineLimit(1)
                                        HStack(spacing: 6) {
                                            Image(systemName: result.suggestedCategory.iconName)
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(result.suggestedCategory.accentColor)
                                            Text(result.subscriberText)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }

                                    Spacer(minLength: 4)

                                    Button {
                                        if added {
                                            store.removeChannel(byId: result.id)
                                        } else {
                                            store.addChannelFromLiveSearch(result, moderationMode: quickAddMode)
                                        }
                                    } label: {
                                        Image(systemName: added ? "checkmark" : "plus")
                                            .font(.system(size: 14, weight: .black))
                                            .foregroundStyle(added ? Color.green : Color.white)
                                            .frame(width: 34, height: 34)
                                            .background(added ? Color.green.opacity(0.16) : accent)
                                            .clipShape(Circle())
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(9)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                    }
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Card 2: Recommended Curated Channels (Horizontal 1-Tap Carousel)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "star.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrandPalette.softYellow)
                        Text(store.language == .vi ? "Gợi ý nhanh" : "Curated")
                            .font(.system(.footnote, design: .rounded).weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(CuratedCatalog.presets) { preset in
                                let added = store.isChannelAdded(preset.channelId)
                                Button {
                                    if added {
                                        store.removeChannel(byId: preset.channelId)
                                    } else {
                                        store.addChannelFromPreset(preset)
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        ChannelAvatarView(name: preset.name, colorHex: preset.avatarHex, avatarURLString: nil, size: 30)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(preset.name)
                                                .font(.system(.caption, design: .rounded).weight(.bold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                            Text(preset.category.title(lang: store.language))
                                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                                .foregroundStyle(preset.category.accentColor)
                                        }
                                        Image(systemName: added ? "checkmark.circle.fill" : "plus.circle.fill")
                                            .font(.system(size: 18))
                                            .foregroundStyle(added ? .green : accent)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(Color(uiColor: .systemBackground))
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Card 3: My Added Channels List (with Per-Channel Playlist / Video Add & Default All-Videos Mode)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "play.rectangle.on.rectangle.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(accent)
                            Text("\(store.language == .vi ? "Kênh của bé" : "Channels") (\(store.channels.count))")
                                .font(.system(.footnote, design: .rounded).weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        HStack(spacing: 6) {
                            if store.channels.count > 1 {
                                Button {
                                    HapticFeedback.selectionChanged()
                                    showReorderSheet = true
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "arrow.up.arrow.down")
                                            .font(.system(size: 10, weight: .bold))
                                        Text(store.language == .vi ? "Sắp xếp" : "Reorder")
                                            .font(.caption2.weight(.bold))
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(BrandPalette.blue.opacity(0.14))
                                    .foregroundStyle(BrandPalette.blue)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }

                            if hasNonDefaultChannels {
                                Button {
                                    store.setAllChannelsToDefaultAutoMode()
                                } label: {
                                    Text(store.language == .vi ? "Mặc định" : "Default")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(accent.opacity(0.14))
                                        .foregroundStyle(accent)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 4)

                    if store.channels.count > 5 {
                        HStack(spacing: 6) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                                .foregroundStyle(.secondary)
                            TextField(store.language == .vi ? "Lọc kênh..." : "Filter...", text: $localFilter)
                                .font(.caption)
                                .textInputAutocapitalization(.never)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color(uiColor: .systemBackground))
                        .clipShape(Capsule())
                    }

                    ForEach(filteredMyChannels) { ch in
                        let videoCount = store.visibleVideoCount(for: ch)
                        let isExpandedAdd = expandedAddChannelId == ch.id

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                ChannelAvatarView(
                                    name: ch.name,
                                    colorHex: ch.avatarColorHex,
                                    avatarURLString: ch.avatarURL,
                                    size: 42
                                )

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(ch.name)
                                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                                        .lineLimit(1)
                                    HStack(spacing: 6) {
                                        Label("\(videoCount)", systemImage: ch.isRestrictedToPlaylists ? "text.badge.checkmark" : "play.rectangle.fill")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(ch.isRestrictedToPlaylists ? Color.purple : .secondary)
                                        if ch.isRestrictedToPlaylists {
                                            Text(store.language == .vi ? "Chỉ Playlist" : "Playlist Only")
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.purple.opacity(0.14))
                                                .foregroundStyle(.purple)
                                                .clipShape(Capsule())
                                        }
                                        if ch.status == .locked {
                                            Image(systemName: "lock.fill")
                                                .font(.caption2)
                                                .foregroundStyle(BrandPalette.red)
                                        }
                                    }
                                }

                                Spacer(minLength: 4)

                                // Compact Circular Action Buttons
                                HStack(spacing: 6) {
                                    iconCircleBtn(isExpandedAdd ? "xmark" : "plus.rectangle.on.folder.fill", tint: .purple) {
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                            if isExpandedAdd {
                                                expandedAddChannelId = nil
                                            } else {
                                                expandedAddChannelId = ch.id
                                                channelAddKind = 1
                                                inlineInput = ""
                                                inlineTitle = ""
                                            }
                                        }
                                    }
                                    iconCircleBtn("arrow.clockwise", tint: BrandPalette.blue) {
                                        store.syncSingleChannel(ch)
                                    }
                                    iconCircleBtn(
                                        ch.status == .locked ? "lock.open.fill" : "lock.fill",
                                        tint: ch.status == .locked ? .green : .orange
                                    ) {
                                        store.setChannelStatus(ch, status: ch.status == .locked ? .approved : .locked)
                                    }
                                    iconCircleBtn("trash.fill", tint: BrandPalette.red) {
                                        store.removeChannel(ch)
                                    }
                                }
                            }

                            // Category + Display Mode Menu Row
                            HStack(spacing: 8) {
                                Menu {
                                    ForEach(LearningCategory.contentCategories) { cat in
                                        Button {
                                            store.setChannelCategory(ch, category: cat)
                                        } label: {
                                            Label(cat.title(lang: store.language), systemImage: cat.iconName)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: ch.category.iconName)
                                        Text(ch.category.title(lang: store.language))
                                        Image(systemName: "chevron.down").font(.system(size: 9))
                                    }
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(ch.category.accentColor.opacity(0.14))
                                    .foregroundStyle(ch.category.accentColor)
                                    .clipShape(Capsule())
                                }

                                Menu {
                                    ForEach(ChannelModerationMode.allCases, id: \.self) { m in
                                        Button(m.title(lang: store.language)) {
                                            store.setChannelModerationMode(ch, mode: m)
                                        }
                                    }
                                    if !ch.playlists.isEmpty {
                                        Divider()
                                        Button {
                                            store.setChannelRestrictToPlaylists(ch, restricted: !ch.isRestrictedToPlaylists)
                                        } label: {
                                            Label(
                                                ch.isRestrictedToPlaylists
                                                    ? (store.language == .vi ? "Hiển thị tất cả video của kênh" : "Show all channel videos")
                                                    : (store.language == .vi ? "Chỉ xem video trong Playlist" : "Restrict to Playlists only"),
                                                systemImage: ch.isRestrictedToPlaylists ? "play.square.stack.fill" : "text.badge.checkmark"
                                            )
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(
                                            ch.isRestrictedToPlaylists
                                                ? (store.language == .vi ? "Playlist (\(ch.playlists.count))" : "Playlist (\(ch.playlists.count))")
                                                : ch.moderationMode.shortTag(lang: store.language)
                                        )
                                        Image(systemName: "chevron.down").font(.system(size: 9))
                                    }
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(ch.isRestrictedToPlaylists ? Color.purple.opacity(0.14) : Color(uiColor: .secondarySystemFill))
                                    .foregroundStyle(ch.isRestrictedToPlaylists ? .purple : .primary)
                                    .clipShape(Capsule())
                                }

                                Spacer()
                            }

                            // Active Playlists Chips attached to this channel
                            if !ch.playlists.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(ch.playlists) { pl in
                                            HStack(spacing: 5) {
                                                Image(systemName: "list.bullet.rectangle")
                                                    .font(.system(size: 10, weight: .bold))
                                                Text("\(pl.title) (\(pl.videoIDs.count))")
                                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                                    .lineLimit(1)
                                                Button {
                                                    store.removePlaylist(pl.id, from: ch)
                                                } label: {
                                                    Image(systemName: "xmark.circle.fill")
                                                        .font(.system(size: 12))
                                                        .foregroundStyle(.secondary)
                                                }
                                                .buttonStyle(.plain)
                                            }
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 5)
                                            .background(Color.purple.opacity(0.10))
                                            .foregroundStyle(.purple)
                                            .clipShape(Capsule())
                                        }
                                    }
                                }
                            }

                            // Inline Per-Channel Manual Video / Playlist Drawer
                            if isExpandedAdd {
                                VStack(spacing: 8) {
                                    HStack(spacing: 6) {
                                        inlineKindPill(title: store.language == .vi ? "Thêm 1 Video" : "1 Video", icon: "play.rectangle.fill", selected: channelAddKind == 0) {
                                            channelAddKind = 0
                                        }
                                        inlineKindPill(title: store.language == .vi ? "Thêm Playlist" : "Playlist", icon: "list.bullet.rectangle", selected: channelAddKind == 1) {
                                            channelAddKind = 1
                                        }
                                    }

                                    TextField(
                                        channelAddKind == 1
                                            ? (store.language == .vi ? "Dán link hoặc mã Playlist (PL...)" : "Paste Playlist URL or ID (PL...)")
                                            : (store.language == .vi ? "Dán link hoặc ID video (11 ký tự)" : "Paste Video URL or ID"),
                                        text: $inlineInput
                                    )
                                    .font(.caption)
                                    .textInputAutocapitalization(.never)
                                    .disableAutocorrection(true)
                                    .padding(9)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                    HStack(spacing: 8) {
                                        TextField(
                                            channelAddKind == 1
                                                ? (store.language == .vi ? "Tên Playlist (tùy chọn)" : "Playlist name (optional)")
                                                : (store.language == .vi ? "Tiêu đề (tùy chọn)" : "Title (optional)"),
                                            text: $inlineTitle
                                        )
                                        .font(.caption)
                                        .padding(9)
                                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                        Button {
                                            submitInlineAdd(for: ch)
                                        } label: {
                                            Group {
                                                if isAddingInlinePlaylist {
                                                    ProgressView().tint(.white)
                                                } else {
                                                    Image(systemName: "checkmark")
                                                        .font(.system(size: 13, weight: .black))
                                                        .foregroundStyle(.white)
                                                }
                                            }
                                            .frame(width: 34, height: 34)
                                            .background(channelAddKind == 1 ? Color.purple : accent)
                                            .clipShape(Circle())
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(isAddingInlinePlaylist || inlineInput.trimmingCharacters(in: .whitespaces).isEmpty)
                                    }

                                    if channelAddKind == 1 {
                                        HStack(spacing: 5) {
                                            Image(systemName: "info.circle.fill")
                                                .font(.caption2)
                                                .foregroundStyle(.purple)
                                            Text(store.language == .vi
                                                 ? "Khi thêm Playlist, bé mở kênh \(ch.name) sẽ chỉ xem được các video trong Playlist đó."
                                                 : "Adding a Playlist restricts \(ch.name) to videos inside that Playlist only.")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                                .padding(10)
                                .background(Color(uiColor: .secondarySystemGroupedBackground).opacity(0.55))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                        .padding(12)
                        .background(Color(uiColor: .systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
            .padding(14)
        }
        .onAppear { quickAddMode = .modeAAuto }
        .sheet(isPresented: $showReorderSheet) {
            ChannelReorderSheet(store: store)
        }
    }

    private func inlineKindPill(title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(selected ? Color.purple : Color(uiColor: .systemBackground))
            .foregroundStyle(selected ? .white : .primary)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func submitInlineAdd(for channel: ManagedChannel) {
        let input = inlineInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = inlineTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }

        if channelAddKind == 0 {
            store.addManualVideo(urlOrId: input, title: title, category: nil, channelId: channel.id)
            inlineInput = ""
            inlineTitle = ""
            expandedAddChannelId = nil
        } else {
            Task {
                isAddingInlinePlaylist = true
                let ok = await store.addManualPlaylist(urlOrId: input, customTitle: title, channelId: channel.id)
                await MainActor.run {
                    isAddingInlinePlaylist = false
                    if ok {
                        inlineInput = ""
                        inlineTitle = ""
                        expandedAddChannelId = nil
                    }
                }
            }
        }
    }

    private func modeChip(_ mode: ChannelModerationMode, icon: String, label: String) -> some View {
        let active = quickAddMode == mode
        return Button {
            quickAddMode = mode
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(active ? accent.opacity(0.16) : Color(uiColor: .secondarySystemGroupedBackground))
            .foregroundStyle(active ? accent : .secondary)
            .overlay(Capsule().stroke(active ? accent : Color.clear, lineWidth: 1.2))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func iconCircleBtn(_ icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.12))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func triggerLiveSearch(immediate: Bool) {
        searchTask?.cancel()
        let q = liveQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else {
            liveResults = []
            searchError = nil
            isSearching = false
            return
        }

        searchTask = Task {
            if !immediate { try? await Task.sleep(nanoseconds: 450_000_000) }
            guard !Task.isCancelled else { return }

            await MainActor.run {
                isSearching = true
                searchError = nil
            }
            do {
                let results = try await YouTubeSyncService.searchChannelsLive(query: q, limit: 15)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self.liveResults = results
                    self.isSearching = false
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self.searchError = error.localizedDescription
                    self.isSearching = false
                }
            }
        }
    }
}

// MARK: - Native Drag-and-Drop Channel Order Manager Sheet

private struct ChannelReorderSheet: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.dismiss) private var dismiss

    private var accent: Color { store.festiveTheme.accentColor }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Quick-Sort Bar + Hint
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        quickSortPill(title: "A → Z", icon: "textformat.abc") {
                            HapticFeedback.selectionChanged()
                            withAnimation { store.sortChannelsAlphabetically() }
                        }
                        quickSortPill(title: store.language == .vi ? "Chủ đề" : "Topic", icon: "square.grid.2x2") {
                            HapticFeedback.selectionChanged()
                            withAnimation { store.sortChannelsByCategory() }
                        }
                        quickSortPill(title: store.language == .vi ? "Nhiều video" : "Videos", icon: "play.rectangle.fill") {
                            HapticFeedback.selectionChanged()
                            withAnimation { store.sortChannelsByVideoCount() }
                        }
                    }

                    HStack(spacing: 5) {
                        Image(systemName: "line.3.horizontal")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(accent)
                        Text(
                            store.language == .vi
                                ? "Giữ & kéo biểu tượng 3 gạch hoặc bấm ↑ ↓ để đổi thứ tự hiển thị kênh cho bé."
                                : "Drag the handle or tap ↑ ↓ to reorder channels shown to kids."
                        )
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color(uiColor: .systemBackground))
                .overlay(Divider().opacity(0.4), alignment: .bottom)

                List {
                    ForEach(Array(store.channels.enumerated()), id: \.element.id) { index, ch in
                        HStack(spacing: 10) {
                            Text("\(index + 1)")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .foregroundStyle(index == 0 ? .white : .secondary)
                                .frame(width: 24, height: 24)
                                .background(index == 0 ? accent : Color(uiColor: .secondarySystemFill))
                                .clipShape(Circle())

                            ChannelAvatarView(
                                name: ch.name,
                                colorHex: ch.avatarColorHex,
                                avatarURLString: ch.avatarURL,
                                size: 38
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(ch.name)
                                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .lineLimit(1)
                                HStack(spacing: 6) {
                                    Text(ch.category.title(lang: store.language))
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(ch.category.accentColor)
                                    Text("• \(store.visibleVideoCount(for: ch))")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer(minLength: 4)

                            HStack(spacing: 4) {
                                Button {
                                    HapticFeedback.selectionChanged()
                                    withAnimation { store.moveChannel(ch, by: -1) }
                                } label: {
                                    Image(systemName: "chevron.up")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(index == 0 ? Color.secondary.opacity(0.35) : .primary)
                                        .frame(width: 28, height: 28)
                                        .background(Color(uiColor: .secondarySystemFill))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .disabled(index == 0)

                                Button {
                                    HapticFeedback.selectionChanged()
                                    withAnimation { store.moveChannel(ch, by: 1) }
                                } label: {
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(index == store.channels.count - 1 ? Color.secondary.opacity(0.35) : .primary)
                                        .frame(width: 28, height: 28)
                                        .background(Color(uiColor: .secondarySystemFill))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .disabled(index == store.channels.count - 1)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    .onMove { source, destination in
                        HapticFeedback.selectionChanged()
                        store.moveChannels(fromOffsets: source, toOffset: destination)
                    }
                }
                .listStyle(.insetGrouped)
                .environment(\.editMode, .constant(.active))
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(store.language == .vi ? "Sắp xếp thứ tự kênh" : "Reorder Channels")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        store.flushSaveNow()
                        dismiss()
                    } label: {
                        Text(store.language == .vi ? "Xong" : "Done")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func quickSortPill(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .foregroundStyle(.primary)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tab 2: Modern Visual Video & Shorts Moderation

private struct ParentVideosManagerView: View {
    @ObservedObject var store: KidsTubeStore
    @State private var statusFilter: VideoApprovalStatus = .approved
    @State private var filterChannelId: String? = nil
    @State private var showManualAdd = false
    @State private var manualAddType: Int = 1 // Default to Playlist option for quick adding
    @State private var manualVideoInput = ""
    @State private var manualVideoTitle = ""
    @State private var manualVideoChannelId = ""
    @State private var isAddingPlaylist = false

    private var accent: Color { store.festiveTheme.accentColor }

    private var selectedManualChannel: ManagedChannel? {
        store.channels.first(where: { $0.id == manualVideoChannelId }) ?? store.channels.first
    }

    private var filteredVideos: [ManagedVideo] {
        let selectedCh = filterChannelId.flatMap { cid in store.channels.first(where: { $0.id == cid }) }
        return store.videos.filter { vid in
            guard vid.status == statusFilter else { return false }
            if let ch = selectedCh {
                if ch.isRestrictedToPlaylists && statusFilter == .approved {
                    return store.videoMatchesChannelForKids(vid, channel: ch)
                }
                return vid.channelId == ch.id
            }
            return true
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                // Shorts Master Card (Visual Bolt Icon + Count + Switch)
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(accent.opacity(0.14))
                            .frame(width: 42, height: 42)
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Shorts")
                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                            Text("\(store.totalShortsCount)")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color(uiColor: .secondarySystemFill))
                                .clipShape(Capsule())
                        }
                        Text(store.allowShorts ? (store.language == .vi ? "Đang bật" : "Visible") : (store.language == .vi ? "Đang ẩn" : "Hidden"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(store.allowShorts ? .green : .secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { store.allowShorts },
                        set: { store.setAllowShorts($0) }
                    ))
                    .labelsHidden()
                    .tint(accent)
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Channel Filter Strip (inspect any channel's full video/playlist list)
                if !store.channels.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            Button {
                                filterChannelId = nil
                            } label: {
                                Text(store.language == .vi ? "Tất cả kênh" : "All Channels")
                                    .font(.system(.caption2, design: .rounded).weight(.bold))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(filterChannelId == nil ? accent : Color(uiColor: .systemBackground))
                                    .foregroundStyle(filterChannelId == nil ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            ForEach(store.channels) { ch in
                                let active = filterChannelId == ch.id
                                Button {
                                    filterChannelId = active ? nil : ch.id
                                    manualVideoChannelId = ch.id
                                } label: {
                                    HStack(spacing: 5) {
                                        Text(ch.name)
                                            .lineLimit(1)
                                        Text("(\(store.visibleVideoCount(for: ch)))")
                                            .opacity(0.8)
                                    }
                                    .font(.system(.caption2, design: .rounded).weight(.bold))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(active ? accent : Color(uiColor: .systemBackground))
                                    .foregroundStyle(active ? .white : .primary)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Filter Pills + Live Counts
                HStack(spacing: 8) {
                    let approvedCnt = store.videos.filter { $0.status == .approved }.count
                    let blockedCnt = store.videos.filter { $0.status == .blocked }.count
                    statusPill(.pending, label: "\(store.language == .vi ? "Chờ" : "Queue") (\(store.pendingVideos.count))")
                    statusPill(.approved, label: "\(store.language == .vi ? "Duyệt" : "OK") (\(approvedCnt))")
                    statusPill(.blocked, label: "\(store.language == .vi ? "Chặn" : "Block") (\(blockedCnt))")
                }

                HStack(spacing: 8) {
                    Button {
                        store.recategorizeAllVideos()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                            Text(store.language == .vi ? "Phân loại" : "Auto-Tag")
                        }
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(uiColor: .systemBackground))
                        .foregroundStyle(accent)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    if !store.pendingVideos.isEmpty {
                        Button {
                            store.approveAllPendingVideos()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.circle.fill")
                                Text(store.language == .vi ? "Duyệt hết" : "All")
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.green.opacity(0.15))
                            .foregroundStyle(.green)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            showManualAdd.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: showManualAdd ? "xmark" : "plus")
                            Text(store.language == .vi ? "Video / Playlist" : "Add")
                        }
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(accent)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                // Expandable Manual Add by Channel (1 Video OR Playlist Option)
                if showManualAdd {
                    VStack(spacing: 10) {
                        // Step 1: Select Channel
                        if !store.channels.isEmpty {
                            HStack(spacing: 8) {
                                Image(systemName: "play.rectangle.on.rectangle.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(accent)
                                Text(store.language == .vi ? "Kênh:" : "Channel:")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                Picker("", selection: $manualVideoChannelId) {
                                    ForEach(store.channels) { ch in
                                        Text(ch.name).tag(ch.id)
                                    }
                                }
                                .labelsHidden()
                                Spacer()
                            }
                        }

                        // Step 2: Choose Add Option (1 Video vs Playlist)
                        HStack(spacing: 8) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) { manualAddType = 0 }
                            } label: {
                                Label(store.language == .vi ? "1 Video" : "1 Video", systemImage: "play.rectangle.fill")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(manualAddType == 0 ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(manualAddType == 0 ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) { manualAddType = 1 }
                            } label: {
                                Label(store.language == .vi ? "Bằng Playlist" : "By Playlist", systemImage: "list.bullet.rectangle")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(manualAddType == 1 ? Color.purple : Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(manualAddType == 1 ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        TextField(
                            manualAddType == 1
                                ? (store.language == .vi ? "Link hoặc ID Playlist YouTube (list=PL...)" : "YouTube Playlist URL / ID")
                                : (store.language == .vi ? "Link / ID Video YouTube (11 ký tự)" : "YouTube Video URL / ID"),
                            text: $manualVideoInput
                        )
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .padding(10)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        TextField(
                            manualAddType == 1
                                ? (store.language == .vi ? "Tên Playlist (tùy chọn, tự lấy từ YouTube)" : "Playlist name (optional)")
                                : (store.language == .vi ? "Tiêu đề video (tùy chọn)" : "Title (optional)"),
                            text: $manualVideoTitle
                        )
                        .padding(10)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        if manualAddType == 1 {
                            HStack(spacing: 6) {
                                Image(systemName: "info.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.purple)
                                Text(
                                    store.language == .vi
                                        ? "Khi thêm Playlist, xem kênh này sẽ chỉ hiển thị các video thuộc Playlist đã thêm."
                                        : "Adding a Playlist restricts this channel to only show videos from the added Playlist(s)."
                                )
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        // Show active playlists on currently selected channel for quick management
                        if let selCh = selectedManualChannel, !selCh.playlists.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(selCh.playlists) { pl in
                                        HStack(spacing: 5) {
                                            Image(systemName: "list.bullet.rectangle")
                                                .font(.system(size: 10, weight: .bold))
                                            Text("\(pl.title) (\(pl.videoIDs.count))")
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .lineLimit(1)
                                            Button {
                                                store.removePlaylist(pl.id, from: selCh)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(.secondary)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(Color.purple.opacity(0.10))
                                        .foregroundStyle(.purple)
                                        .clipShape(Capsule())
                                    }
                                }
                            }
                        }

                        HStack {
                            Spacer()
                            Button {
                                let cid = manualVideoChannelId.isEmpty ? store.channels.first?.id : manualVideoChannelId
                                if manualAddType == 0 {
                                    store.addManualVideo(urlOrId: manualVideoInput, title: manualVideoTitle, category: nil, channelId: cid)
                                    manualVideoInput = ""
                                    manualVideoTitle = ""
                                    showManualAdd = false
                                } else {
                                    let rawInput = manualVideoInput
                                    let rawTitle = manualVideoTitle
                                    Task {
                                        isAddingPlaylist = true
                                        let ok = await store.addManualPlaylist(urlOrId: rawInput, customTitle: rawTitle, channelId: cid)
                                        await MainActor.run {
                                            isAddingPlaylist = false
                                            if ok {
                                                manualVideoInput = ""
                                                manualVideoTitle = ""
                                                showManualAdd = false
                                            }
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    if isAddingPlaylist {
                                        ProgressView().tint(.white)
                                    } else {
                                        Image(systemName: "checkmark")
                                    }
                                    Text(
                                        manualAddType == 1
                                            ? (store.language == .vi ? "Tải & Thêm Playlist" : "Fetch & Add Playlist")
                                            : (store.language == .vi ? "Thêm Video" : "Add Video")
                                    )
                                }
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background(manualAddType == 1 ? Color.purple : accent)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(isAddingPlaylist || store.channels.isEmpty || manualVideoInput.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    .padding(12)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                // Video List Cards
                if filteredVideos.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "film.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(.secondary.opacity(0.45))
                        Text(store.language == .vi ? "Trống" : "Empty")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 44)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredVideos) { vid in
                            HStack(spacing: 10) {
                                Color(uiColor: .secondarySystemFill)
                                    .frame(width: 92, height: 52)
                                    .overlay(SafeThumbnailView(urls: vid.thumbnailCandidateURLs, maxPixelSize: 480))
                                    .clipped()
                                    .overlay(
                                        Group {
                                            if vid.isShortVideo {
                                                Image(systemName: "bolt.fill")
                                                    .font(.system(size: 9, weight: .black))
                                                    .foregroundStyle(.white)
                                                    .padding(4)
                                                    .background(accent)
                                                    .clipShape(Circle())
                                                    .padding(4)
                                            }
                                        },
                                        alignment: .bottomTrailing
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(vid.title)
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                        .lineLimit(2)

                                    HStack(spacing: 6) {
                                        Text(vid.channelName)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)

                                        Menu {
                                            ForEach(LearningCategory.contentCategories) { cat in
                                                Button {
                                                    store.updateVideoCategory(vid, category: cat)
                                                } label: {
                                                    Label(cat.title(lang: store.language), systemImage: cat.iconName)
                                                }
                                            }
                                        } label: {
                                            HStack(spacing: 3) {
                                                Image(systemName: vid.primaryCategory.iconName)
                                                Text(vid.primaryCategory.title(lang: store.language))
                                            }
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(vid.primaryCategory.accentColor.opacity(0.14))
                                            .foregroundStyle(vid.primaryCategory.accentColor)
                                            .clipShape(Capsule())
                                        }
                                    }
                                }

                                Spacer(minLength: 4)

                                HStack(spacing: 6) {
                                    if vid.status != .approved {
                                        Button {
                                            store.setVideoStatus(vid, status: .approved)
                                        } label: {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 13, weight: .black))
                                                .foregroundStyle(.green)
                                                .frame(width: 30, height: 30)
                                                .background(Color.green.opacity(0.14))
                                                .clipShape(Circle())
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    if vid.status != .blocked {
                                        Button {
                                            store.setVideoStatus(vid, status: .blocked)
                                        } label: {
                                            Image(systemName: "hand.raised.slash.fill")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(BrandPalette.red)
                                                .frame(width: 30, height: 30)
                                                .background(BrandPalette.red.opacity(0.12))
                                                .clipShape(Circle())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .padding(9)
                            .background(Color(uiColor: .systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
            }
            .padding(14)
        }
        .onAppear {
            if !store.pendingVideos.isEmpty { statusFilter = .pending }
            if manualVideoChannelId.isEmpty { manualVideoChannelId = store.channels.first?.id ?? "" }
        }
    }

    private func statusPill(_ status: VideoApprovalStatus, label: String) -> some View {
        let active = statusFilter == status
        return Button {
            statusFilter = status
        } label: {
            Text(label)
                .font(.system(.caption, design: .rounded).weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(active ? accent : Color(uiColor: .systemBackground))
                .foregroundStyle(active ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tab 3: Modern Visual Kids Profiles & Screen Time Dashboard

private struct ParentKidsTimeView: View {
    @ObservedObject var store: KidsTubeStore

    @State private var showAddChild = false
    @State private var newChildName = ""
    @State private var newChildAge = "6-8"
    @State private var newChildAvatarIdx = 0

    private var accent: Color { store.festiveTheme.accentColor }

    private var usedRatio: Double {
        let limit = Double(max(5, store.activeChild.dailyLimitMinutes) * 60)
        return min(1.0, Double(store.activeChild.watchedSecondsToday) / limit)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                // Visual Child Selector Strip
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.children) { child in
                            let selected = child.id == store.activeChild.id
                            Button {
                                store.switchActiveChild(child.id)
                            } label: {
                                VStack(spacing: 6) {
                                    ChildAvatarBadge(child: child, size: 46)
                                        .overlay(Circle().stroke(selected ? accent : Color.clear, lineWidth: 2.5))
                                    Text(child.nickname)
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                        .foregroundStyle(selected ? accent : .primary)
                                        .lineLimit(1)
                                }
                                .frame(width: 78)
                                .padding(.vertical, 10)
                                .background(Color(uiColor: .systemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                showAddChild.toggle()
                            }
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .fill(accent.opacity(0.14))
                                        .frame(width: 46, height: 46)
                                    Image(systemName: showAddChild ? "xmark" : "plus")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(accent)
                                }
                                Text(store.language == .vi ? "Thêm bé" : "Add")
                                    .font(.system(.caption, design: .rounded).weight(.bold))
                                    .foregroundStyle(accent)
                            }
                            .frame(width: 78)
                            .padding(.vertical, 10)
                            .background(Color(uiColor: .systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Inline Add Child Card
                if showAddChild {
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            ForEach(Array(ChildProfile.avatarOptions.enumerated()), id: \.offset) { idx, opt in
                                Button {
                                    newChildAvatarIdx = idx
                                } label: {
                                    Circle()
                                        .fill(ColorHex.color(from: opt.hex))
                                        .frame(width: 36, height: 36)
                                        .overlay(
                                            Image(systemName: opt.symbol)
                                                .font(.system(size: 16, weight: .bold))
                                                .foregroundStyle(.white)
                                        )
                                        .overlay(Circle().stroke(newChildAvatarIdx == idx ? Color.primary : Color.clear, lineWidth: 2))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        TextField(store.language == .vi ? "Biệt danh của bé..." : "Child nickname...", text: $newChildName)
                            .padding(10)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        HStack(spacing: 8) {
                            ForEach(["3-5", "6-8", "9-12"], id: \.self) { band in
                                Button {
                                    newChildAge = band
                                } label: {
                                    Text(band)
                                        .font(.caption.weight(.bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 7)
                                        .background(newChildAge == band ? accent : Color(uiColor: .secondarySystemFill))
                                        .foregroundStyle(newChildAge == band ? .white : .primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                let opt = ChildProfile.avatarOptions[newChildAvatarIdx % ChildProfile.avatarOptions.count]
                                store.addChildProfile(
                                    nickname: newChildName,
                                    avatarSymbol: opt.symbol,
                                    avatarHex: opt.hex,
                                    ageBand: newChildAge,
                                    dailyLimitMinutes: 45
                                )
                                newChildName = ""
                                showAddChild = false
                            } label: {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .black))
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 32)
                                    .background(accent)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(newChildName.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    .padding(12)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                // Visual 3-Stat Card + Progress Bar
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        visualStatTile(icon: "clock.fill", value: "\(store.activeChild.watchedSecondsToday / 60)p", label: store.language == .vi ? "Đã xem" : "Used", color: accent)
                        visualStatTile(icon: "hourglass", value: "\(store.remainingSecondsToday / 60)p", label: store.language == .vi ? "Còn lại" : "Left", color: BrandPalette.blue)
                        visualStatTile(icon: "play.rectangle.fill", value: "\(store.approvedVideosForActiveChild.count)", label: "Video", color: .green)
                    }

                    // Visual Screen Time Progress Bar
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color(uiColor: .secondarySystemFill))
                            Capsule()
                                .fill(usedRatio > 0.85 ? BrandPalette.red : accent)
                                .frame(width: max(8, proxy.size.width * CGFloat(usedRatio)))
                        }
                    }
                    .frame(height: 10)
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Visual Time Controls Card
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        ForEach([15, 30, 45, 60, 90], id: \.self) { mins in
                            let selected = store.activeChild.dailyLimitMinutes == mins
                            Button {
                                var u = store.activeChild
                                u.dailyLimitMinutes = mins
                                store.updateChild(u)
                            } label: {
                                Text("\(mins)p")
                                    .font(.system(.caption, design: .rounded).weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(selected ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(selected ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 8) {
                        Button {
                            store.grantExtraMinutes(15, for: store.activeChild.id)
                        } label: {
                            Label("+15p", systemImage: "plus.circle.fill")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color.green.opacity(0.14))
                                .foregroundStyle(.green)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.resetTodayWatchTime(for: store.activeChild.id)
                        } label: {
                            Label(store.language == .vi ? "Đặt lại" : "Reset", systemImage: "arrow.counterclockwise")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        if store.children.count > 1 {
                            Button {
                                store.deleteChild(store.activeChild)
                            } label: {
                                Image(systemName: "trash.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(BrandPalette.red)
                                    .frame(width: 38, height: 34)
                                    .background(BrandPalette.red.opacity(0.12))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Divider()

                    Toggle(isOn: Binding(
                        get: { store.activeChild.isPaused },
                        set: { val in
                            var u = store.activeChild
                            u.isPaused = val
                            store.updateChild(u)
                        }
                    )) {
                        Label(store.language == .vi ? "Tạm dừng ngay" : "Pause Now", systemImage: "pause.circle.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .tint(BrandPalette.red)

                    Toggle(isOn: Binding(
                        get: { store.activeChild.enforceTimeWindow },
                        set: { val in
                            var u = store.activeChild
                            u.enforceTimeWindow = val
                            store.updateChild(u)
                        }
                    )) {
                        Label("\(store.activeChild.allowedStartHour):00 – \(store.activeChild.allowedEndHour):00", systemImage: "clock.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .tint(accent)
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Top Topics Visual Chips
                if !store.categoryWatchStats.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "chart.bar.fill")
                                .font(.caption)
                                .foregroundStyle(accent)
                            Text(store.language == .vi ? "Quan tâm nhiều" : "Top Topics")
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        HStack(spacing: 8) {
                            ForEach(store.categoryWatchStats.prefix(3), id: \.category) { item in
                                HStack(spacing: 5) {
                                    Image(systemName: item.category.iconName)
                                        .foregroundStyle(item.category.accentColor)
                                    Text("\(item.minutes)p")
                                        .font(.system(.caption, design: .rounded).weight(.bold))
                                }
                                .font(.caption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(item.category.accentColor.opacity(0.12))
                                .clipShape(Capsule())
                            }
                            Spacer()
                        }
                    }
                    .padding(12)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .padding(14)
        }
    }

    private func visualStatTile(icon: String, value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(color)
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.heavy))
            Text(label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.09))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Tab 4: Visual Festive Themes Gallery & Compact Settings

private struct ParentThemesAndSettingsView: View {
    @ObservedObject var store: KidsTubeStore

    @State private var familyKeyInput = ""
    @State private var deviceLabelInput = ""
    @State private var cloudURLInput = ""
    @State private var cloudKeyInput = ""
    @State private var showCloudConfig = false
    @State private var showSyncHistory = false
    @State private var cloudTestMessage: String? = nil
    @State private var cloudTestOK = false
    @State private var isTestingCloud = false

    @State private var syncCodeInput = ""
    @State private var showSyncImport = false
    @State private var showChangePIN = false
    @State private var newPINText = ""
    @State private var uiClockTick = Date()

    private let relativeClockTimer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()
    private static let logTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    private var accent: Color { store.festiveTheme.accentColor }

    private var isCloudActiveNow: Bool {
        store.syncConfig.autoSyncEnabled && store.syncConfig.isCloudConfigured
    }

    private var statusBadgeInfo: (icon: String, text: String, color: Color) {
        switch store.syncHealthState {
        case .disabled:
            return ("pause.circle.fill", store.language == .vi ? "Đồng bộ đang tắt" : "Auto-Sync Off", .secondary)
        case .idle:
            return ("wifi", store.language == .vi ? "Đang chờ thiết bị cùng Wi-Fi..." : "Waiting for Wi-Fi peers...", BrandPalette.blue)
        case .syncing:
            return ("arrow.triangle.2.circlepath", store.language == .vi ? "Đang đồng bộ mọi dữ liệu..." : "Syncing changes...", BrandPalette.blue)
        case .synced(let src):
            return ("checkmark.circle.fill", "\(store.language == .vi ? "Đã đồng bộ" : "Synced") • \(src)", .green)
        case .warning(let msg):
            return ("exclamationmark.triangle.fill", msg, .orange)
        case .error(let msg):
            return ("xmark.octagon.fill", msg, BrandPalette.red)
        }
    }

    private var liveLastSyncedText: String {
        _ = uiClockTick
        return store.syncLastSyncedLabel
    }

    private let themeColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                // Card 1: Automatic Multi-Device Sync & Live Sync Status
                VStack(alignment: .leading, spacing: 12) {
                    // Header + Live Status Badge + Master Toggle
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(statusBadgeInfo.color.opacity(0.15))
                                .frame(width: 42, height: 42)
                            if store.syncHealthState.isSyncing {
                                ProgressView()
                                    .tint(statusBadgeInfo.color)
                            } else {
                                Image(systemName: statusBadgeInfo.icon)
                                    .font(.system(size: 19, weight: .bold))
                                    .foregroundStyle(statusBadgeInfo.color)
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(store.language == .vi ? "Đồng bộ tự động" : "Auto-Sync")
                                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                Text("v#\(store.settingsRevision)")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color(uiColor: .secondarySystemFill))
                                    .clipShape(Capsule())
                            }

                            Text(statusBadgeInfo.text)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(statusBadgeInfo.color)
                                .lineLimit(2)
                        }

                        Spacer(minLength: 4)

                        Toggle("", isOn: Binding(
                            get: { store.syncConfig.autoSyncEnabled },
                            set: { val in
                                var cfg = store.syncConfig
                                cfg.autoSyncEnabled = val
                                store.updateSyncConfig(cfg)
                            }
                        ))
                        .labelsHidden()
                        .tint(accent)
                    }

                    // 3-Column Live Status Telemetry Strip
                    HStack(spacing: 8) {
                        syncMiniStat(
                            icon: "wifi",
                            title: "Wi-Fi",
                            value: store.syncConnectedWiFiPeers.isEmpty
                                ? (store.language == .vi ? "0 máy" : "0")
                                : "\(store.syncConnectedWiFiPeers.count) \(store.language == .vi ? "máy" : "peers")",
                            color: store.syncConnectedWiFiPeers.isEmpty ? .secondary : .green
                        )
                        syncMiniStat(
                            icon: "icloud.fill",
                            title: "Cloud",
                            value: isCloudActiveNow
                                ? (store.language == .vi ? "Đang bật" : "Active")
                                : (store.language == .vi ? "Chưa bật" : "Off"),
                            color: isCloudActiveNow ? BrandPalette.blue : .secondary
                        )
                        syncMiniStat(
                            icon: "clock.fill",
                            title: store.language == .vi ? "Gần nhất" : "Last",
                            value: liveLastSyncedText,
                            color: accent
                        )
                    }

                    // Connected Peer Names / Last Remote Device Info
                    if !store.syncConnectedWiFiPeers.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "wifi")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.green)
                            Text("\(store.language == .vi ? "Đang kết nối:" : "Connected:") \(store.syncConnectedWiFiPeers.joined(separator: ", "))")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    } else if !store.syncLastRemoteDeviceName.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text("\(store.language == .vi ? "Nhận mới nhất từ:" : "Latest from:") \(store.syncLastRemoteDeviceName)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    if store.syncConfig.autoSyncEnabled {
                        Divider()

                        // Family Sync Key + Device Name Row
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: "key.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(accent)
                                TextField(store.language == .vi ? "Mã Gia Đình (VD: BAPBO-HOME)" : "Family Code", text: $familyKeyInput)
                                    .font(.system(.caption, design: .monospaced).weight(.bold))
                                    .textInputAutocapitalization(.characters)
                                    .disableAutocorrection(true)

                                Button {
                                    saveFamilyIdentity()
                                } label: {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .black))
                                        .foregroundStyle(.white)
                                        .frame(width: 28, height: 28)
                                        .background(accent)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            HStack(spacing: 8) {
                                Image(systemName: UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                TextField(store.language == .vi ? "Tên máy này (VD: iPad Bắp Bơ)" : "Device name", text: $deviceLabelInput)
                                    .font(.system(.caption, design: .rounded).weight(.semibold))
                                    .onSubmit { saveFamilyIdentity() }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        // 3 Quick Sync Actions: Sync Now | Invite Device | Pair Code
                        HStack(spacing: 8) {
                            Button {
                                HapticFeedback.selectionChanged()
                                saveFamilyIdentity(silent: true)
                                store.triggerManualFamilySync()
                            } label: {
                                Label(store.language == .vi ? "Đồng bộ" : "Sync", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(accent)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Button {
                                saveFamilyIdentity(silent: true)
                                if let code = store.exportSmartSyncCode() {
                                    UIPasteboard.general.string = code
                                    store.showToast(
                                        store.language == .vi
                                            ? "Đã copy mã ghép nối! Dán sang máy khác để tự đồng bộ."
                                            : "Pairing code copied!",
                                        isError: false
                                    )
                                }
                            } label: {
                                Label(store.language == .vi ? "Mời máy" : "Invite", systemImage: "qrcode")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(BrandPalette.blue.opacity(0.14))
                                    .foregroundStyle(BrandPalette.blue)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    showSyncImport.toggle()
                                }
                            } label: {
                                Label(store.language == .vi ? "Dán mã" : "Pair", systemImage: "arrow.down.doc.fill")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(.primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        if showSyncImport {
                            HStack(spacing: 8) {
                                TextField(store.language == .vi ? "Dán mã ghép nối từ máy kia..." : "Paste pairing code...", text: $syncCodeInput)
                                    .font(.caption)
                                    .textInputAutocapitalization(.never)
                                    .disableAutocorrection(true)
                                    .padding(9)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                Button {
                                    if store.importFamilySyncCode(syncCodeInput) {
                                        syncCodeInput = ""
                                        showSyncImport = false
                                        loadSyncFieldsFromStore()
                                    }
                                } label: {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .black))
                                        .foregroundStyle(.white)
                                        .frame(width: 34, height: 34)
                                        .background(accent)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .disabled(syncCodeInput.trimmingCharacters(in: .whitespaces).isEmpty)
                            }
                        }

                        // Expandable Cloud Sync Setup (4G / 5G / Different Wi-Fi)
                        Button {
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                                showCloudConfig.toggle()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "icloud.and.arrow.up.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(BrandPalette.blue)
                                Text(store.language == .vi ? "Đồng bộ từ xa qua Cloud (4G/5G)" : "Remote Cloud Sync (Supabase)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: showCloudConfig ? "chevron.up" : "chevron.down")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.top, 2)
                        }
                        .buttonStyle(.plain)

                        if showCloudConfig {
                            VStack(spacing: 8) {
                                Toggle(isOn: Binding(
                                    get: { store.syncConfig.cloudSyncEnabled },
                                    set: { val in
                                        var cfg = store.syncConfig
                                        cfg.cloudSyncEnabled = val
                                        cfg.supabaseURL = cloudURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                        cfg.supabaseAnonKey = cloudKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                        store.updateSyncConfig(cfg)
                                    }
                                )) {
                                    Text(store.language == .vi ? "Bật đồng bộ Cloud (AES-256)" : "Enable E2E Cloud Sync")
                                        .font(.caption.weight(.bold))
                                }
                                .tint(BrandPalette.blue)

                                TextField("Supabase URL (https://xxx.supabase.co)", text: $cloudURLInput)
                                    .font(.caption2)
                                    .textInputAutocapitalization(.never)
                                    .disableAutocorrection(true)
                                    .padding(9)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                SecureField("Supabase Anon Key", text: $cloudKeyInput)
                                    .font(.caption2)
                                    .textInputAutocapitalization(.never)
                                    .disableAutocorrection(true)
                                    .padding(9)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                HStack(spacing: 8) {
                                    Button {
                                        saveCloudSettingsAndTest()
                                    } label: {
                                        HStack(spacing: 5) {
                                            if isTestingCloud {
                                                ProgressView().scaleEffect(0.8)
                                            } else {
                                                Image(systemName: "checkmark.icloud.fill")
                                            }
                                            Text(store.language == .vi ? "Lưu & Kiểm tra" : "Save & Test")
                                        }
                                        .font(.caption.weight(.bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(BrandPalette.blue)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(isTestingCloud)

                                    Button {
                                        UIPasteboard.general.string = FamilySyncCoordinator.supabaseSetupSQL
                                        store.showToast(store.language == .vi ? "Đã copy lệnh SQL tạo bảng Supabase!" : "Copied Supabase SQL!", isError: false)
                                    } label: {
                                        Label("Copy SQL", systemImage: "doc.on.doc")
                                            .font(.caption.weight(.bold))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                                            .foregroundStyle(.primary)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }

                                if let msg = cloudTestMessage {
                                    Text(msg)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(cloudTestOK ? .green : BrandPalette.red)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding(10)
                            .background(Color(uiColor: .secondarySystemGroupedBackground).opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        // Expandable Live Sync Activity Log
                        if !store.syncRecentLogs.isEmpty {
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    showSyncHistory.toggle()
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.secondary)
                                    Text("\(store.language == .vi ? "Nhật ký đồng bộ" : "Sync Log") (\(store.syncRecentLogs.count))")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Image(systemName: showSyncHistory ? "chevron.up" : "chevron.down")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)

                            if showSyncHistory {
                                VStack(alignment: .leading, spacing: 5) {
                                    ForEach(store.syncRecentLogs) { item in
                                        HStack(alignment: .top, spacing: 6) {
                                            Text(Self.logTimeFormatter.string(from: item.timestamp))
                                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                            Text(item.message)
                                                .font(.caption2.weight(.medium))
                                                .foregroundStyle(item.isError ? BrandPalette.red : .primary)
                                                .lineLimit(2)
                                        }
                                    }
                                }
                                .padding(9)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(uiColor: .secondarySystemGroupedBackground).opacity(0.6))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Card 2: Festive Theme Gallery
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label(store.language == .vi ? "Chủ đề lễ hội" : "Festive Themes", systemImage: "paintpalette.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { store.themeEffectsEnabled },
                            set: { v in
                                store.themeEffectsEnabled = v
                                store.saveToDisk()
                            }
                        ))
                        .labelsHidden()
                        .tint(accent)
                    }

                    LazyVGrid(columns: themeColumns, spacing: 10) {
                        ForEach(FestiveTheme.allCases) { theme in
                            let selected = store.festiveTheme == theme
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                    store.setFestiveTheme(theme)
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    VStack(spacing: 7) {
                                        KidsTubeBrandMark(compact: true, theme: theme)
                                        Text(theme.title(lang: store.language))
                                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(
                                        LinearGradient(
                                            colors: theme.previewGradientColors,
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .stroke(selected ? Color.primary : Color.clear, lineWidth: 2.2)
                                    )

                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(.white)
                                            .padding(5)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Light / Dark / Auto + Language Row
                    HStack(spacing: 8) {
                        ForEach(AppThemeMode.allCases, id: \.self) { mode in
                            let active = store.themeMode == mode
                            Button {
                                store.themeMode = mode
                                store.saveToDisk()
                            } label: {
                                Image(systemName: mode.iconName)
                                    .font(.system(size: 14, weight: .bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(active ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(active ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            store.language = (store.language == .vi) ? .en : .vi
                            store.saveToDisk()
                        } label: {
                            Text(store.language == .vi ? "VI" : "EN")
                                .font(.system(.caption, design: .rounded).weight(.black))
                                .frame(width: 48)
                                .padding(.vertical, 8)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Card 3: Smart Automation (Auto-Refresh, Auto-Categorize & Shorts)
                VStack(spacing: 12) {
                    Toggle(isOn: Binding(
                        get: { store.autoRefreshEnabled },
                        set: { val in
                            store.autoRefreshEnabled = val
                            store.saveToDisk()
                        }
                    )) {
                        Label(store.language == .vi ? "Tự làm mới video" : "Auto-Refresh", systemImage: "arrow.clockwise.circle.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .tint(accent)

                    if store.autoRefreshEnabled {
                        HStack(spacing: 8) {
                            ForEach([15, 30, 60, 180], id: \.self) { mins in
                                let active = store.autoRefreshIntervalMinutes == mins
                                Button {
                                    store.autoRefreshIntervalMinutes = mins
                                    store.saveToDisk()
                                } label: {
                                    Text(mins < 60 ? "\(mins)p" : "\(mins / 60)h")
                                        .font(.caption.weight(.bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 7)
                                        .background(active ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                        .foregroundStyle(active ? .white : .primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Divider()

                    Toggle(isOn: Binding(
                        get: { store.autoCategorizeEnabled },
                        set: { val in
                            store.autoCategorizeEnabled = val
                            store.saveToDisk()
                        }
                    )) {
                        Label(store.language == .vi ? "Tự phân loại" : "Auto-Categorize", systemImage: "sparkles")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .tint(accent)

                    Divider()

                    Toggle(isOn: Binding(
                        get: { store.allowShorts },
                        set: { store.setAllowShorts($0) }
                    )) {
                        Label("YouTube Shorts", systemImage: "bolt.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .tint(accent)
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Card 4: Security & Maintenance
                VStack(spacing: 12) {
                    if ParentalSecurityVault.canUseBiometrics() {
                        Toggle(isOn: Binding(
                            get: { store.biometricEnabled },
                            set: { val in
                                store.biometricEnabled = val
                                store.saveToDisk()
                            }
                        )) {
                            Label(ParentalSecurityVault.biometricLabel(), systemImage: "faceid")
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        }
                        .tint(accent)
                        Divider()
                    }

                    HStack(spacing: 8) {
                        Button {
                            withAnimation { showChangePIN.toggle() }
                        } label: {
                            Label("PIN", systemImage: "key.fill")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.clearHistory(for: store.activeChild.id)
                        } label: {
                            Label(store.language == .vi ? "Lịch sử" : "History", systemImage: "trash")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            DownsampledImageCache.shared.clearCache()
                            store.showToast(store.language == .vi ? "Đã xả RAM ảnh." : "Cache cleared.", isError: false)
                        } label: {
                            Label("RAM", systemImage: "memorychip")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if showChangePIN {
                        HStack(spacing: 8) {
                            SecureField(store.language == .vi ? "PIN mới (4–6 số)" : "New PIN", text: $newPINText)
                                .keyboardType(.numberPad)
                                .padding(9)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            Button {
                                if ParentalSecurityVault.savePIN(newPINText) {
                                    newPINText = ""
                                    showChangePIN = false
                                    store.notifyParentalPINChanged()
                                    store.showToast(store.language == .vi ? "Đã đổi & đồng bộ PIN." : "PIN saved & synced.", isError: false)
                                } else {
                                    store.showToast(store.language == .vi ? "Cần 4–6 số." : "4–6 digits.", isError: true)
                                }
                            } label: {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .black))
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(accent)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .padding(14)
        }
        .onAppear {
            loadSyncFieldsFromStore()
        }
        .onReceive(relativeClockTimer) { now in
            uiClockTick = now
        }
    }

    private func syncMiniStat(icon: String, title: String, value: String, color: Color) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(.secondary)

            Text(value)
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func loadSyncFieldsFromStore() {
        familyKeyInput = store.syncConfig.familySyncKey
        deviceLabelInput = store.syncConfig.deviceLabel
        cloudURLInput = store.syncConfig.supabaseURL
        cloudKeyInput = store.syncConfig.supabaseAnonKey
    }

    private func saveFamilyIdentity(silent: Bool = false) {
        let cleanKey = familyKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard cleanKey.count >= 4 else {
            if !silent {
                store.showToast(store.language == .vi ? "Mã Gia Đình cần tối thiểu 4 ký tự." : "Family code needs at least 4 chars.", isError: true)
            }
            return
        }
        let cleanLabel = deviceLabelInput.trimmingCharacters(in: .whitespacesAndNewlines)
        var cfg = store.syncConfig
        cfg.familySyncKey = cleanKey
        if !cleanLabel.isEmpty {
            cfg.deviceLabel = cleanLabel
        }
        familyKeyInput = cleanKey
        store.updateSyncConfig(cfg)
        if !silent {
            store.showToast(store.language == .vi ? "Đã lưu Mã Gia Đình: \(cleanKey)" : "Saved Family Code: \(cleanKey)", isError: false)
        }
    }

    private func saveCloudSettingsAndTest() {
        var cfg = store.syncConfig
        let cleanKey = familyKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleanKey.count >= 4 { cfg.familySyncKey = cleanKey }
        let cleanLabel = deviceLabelInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanLabel.isEmpty { cfg.deviceLabel = cleanLabel }
        cfg.supabaseURL = cloudURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.supabaseAnonKey = cloudKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.cloudSyncEnabled = !cfg.supabaseURL.isEmpty && !cfg.supabaseAnonKey.isEmpty
        store.updateSyncConfig(cfg)

        Task {
            isTestingCloud = true
            let result = await store.familySync.testCloudConnection()
            await MainActor.run {
                isTestingCloud = false
                cloudTestOK = result.ok
                cloudTestMessage = result.message
                if result.ok {
                    store.triggerManualFamilySync()
                }
            }
        }
    }
}
