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
            if ParentalSecurityVault.savePIN(pinInput) { onUnlock() }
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

                    // Compact 3-Icon Mode Selector
                    HStack(spacing: 8) {
                        modeChip(.modeAAuto, icon: "bolt.fill", label: store.language == .vi ? "Tự duyệt" : "Auto")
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

                // Card 3: My Added Channels List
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
                        Text(store.lastSyncLabel)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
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
                        let videoCount = store.videos.filter { $0.channelId == ch.id && $0.status == .approved }.count
                        VStack(spacing: 10) {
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
                                        Label("\(videoCount)", systemImage: "play.rectangle.fill")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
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
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(ch.moderationMode.shortTag(lang: store.language))
                                        Image(systemName: "chevron.down").font(.system(size: 9))
                                    }
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color(uiColor: .secondarySystemFill))
                                    .foregroundStyle(.primary)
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
            }
            .padding(14)
        }
        .onAppear { quickAddMode = store.defaultModerationMode }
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

// MARK: - Tab 2: Modern Visual Video & Shorts Moderation

private struct ParentVideosManagerView: View {
    @ObservedObject var store: KidsTubeStore
    @State private var statusFilter: VideoApprovalStatus = .approved
    @State private var showManualAdd = false
    @State private var manualVideoInput = ""
    @State private var manualVideoTitle = ""
    @State private var manualVideoChannelId = ""

    private var accent: Color { store.festiveTheme.accentColor }

    private var filteredVideos: [ManagedVideo] {
        store.videos.filter { $0.status == statusFilter }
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

                // Filter Pills + Quick Visual Action Icons
                HStack(spacing: 8) {
                    statusPill(.pending, label: "\(store.language == .vi ? "Chờ" : "Queue") (\(store.pendingVideos.count))")
                    statusPill(.approved, label: store.language == .vi ? "Duyệt" : "OK")
                    statusPill(.blocked, label: store.language == .vi ? "Chặn" : "Block")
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
                            Text("Video")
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

                // Expandable Compact Manual Video Card
                if showManualAdd {
                    VStack(spacing: 10) {
                        TextField(store.language == .vi ? "Link / ID YouTube (11 ký tự)" : "YouTube URL / ID", text: $manualVideoInput)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .padding(10)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        TextField(store.language == .vi ? "Tiêu đề (tùy chọn)" : "Title (optional)", text: $manualVideoTitle)
                            .padding(10)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        HStack {
                            if !store.channels.isEmpty {
                                Picker("", selection: $manualVideoChannelId) {
                                    ForEach(store.channels) { ch in
                                        Text(ch.name).tag(ch.id)
                                    }
                                }
                                .labelsHidden()
                            }
                            Spacer()
                            Button {
                                let cid = manualVideoChannelId.isEmpty ? store.channels.first?.id : manualVideoChannelId
                                store.addManualVideo(urlOrId: manualVideoInput, title: manualVideoTitle, category: nil, channelId: cid)
                                manualVideoInput = ""
                                manualVideoTitle = ""
                                showManualAdd = false
                            } label: {
                                Label(store.language == .vi ? "Thêm" : "Add", systemImage: "checkmark")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(accent)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(store.channels.isEmpty || manualVideoInput.trimmingCharacters(in: .whitespaces).isEmpty)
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
                        ForEach(filteredVideos.prefix(45)) { vid in
                            HStack(spacing: 10) {
                                Color(uiColor: .secondarySystemFill)
                                    .frame(width: 92, height: 52)
                                    .overlay(SafeThumbnailView(url: vid.thumbnailURL))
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

    @State private var syncCodeInput = ""
    @State private var showSyncImport = false
    @State private var showChangePIN = false
    @State private var newPINText = ""

    private var accent: Color { store.festiveTheme.accentColor }

    private let themeColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                // Card 1: Festive Theme Gallery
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

                // Card 2: Smart Automation (Auto-Refresh & Auto-Categorize)
                VStack(spacing: 12) {
                    Toggle(isOn: $store.autoRefreshEnabled) {
                        Label(store.language == .vi ? "Tự làm mới video" : "Auto-Refresh", systemImage: "arrow.clockwise.circle.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .tint(accent)
                    .onChange(of: store.autoRefreshEnabled) { _ in store.saveToDisk() }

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

                    Toggle(isOn: $store.autoCategorizeEnabled) {
                        Label(store.language == .vi ? "Tự phân loại" : "Auto-Categorize", systemImage: "sparkles")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .tint(accent)
                    .onChange(of: store.autoCategorizeEnabled) { _ in store.saveToDisk() }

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

                // Card 3: Sync iPhone <-> iPad & Security Actions
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Button {
                            if let code = store.exportFamilySyncCode() {
                                UIPasteboard.general.string = code
                                store.showToast(store.language == .vi ? "Đã copy mã đồng bộ!" : "Sync code copied!", isError: false)
                            }
                        } label: {
                            Label(store.language == .vi ? "Copy mã" : "Copy", systemImage: "doc.on.doc.fill")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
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
                            Label(store.language == .vi ? "Dán mã" : "Import", systemImage: "arrow.down.doc.fill")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if showSyncImport {
                        HStack(spacing: 8) {
                            TextField(store.language == .vi ? "Dán mã đồng bộ..." : "Paste sync code...", text: $syncCodeInput)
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

                    if ParentalSecurityVault.canUseBiometrics() {
                        Divider()
                        Toggle(isOn: $store.biometricEnabled) {
                            Label(ParentalSecurityVault.biometricLabel(), systemImage: "faceid")
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        }
                        .tint(accent)
                        .onChange(of: store.biometricEnabled) { _ in store.saveToDisk() }
                    }

                    Divider()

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
                                    store.showToast(store.language == .vi ? "Đã đổi PIN." : "PIN saved.", isError: false)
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
    }
}
