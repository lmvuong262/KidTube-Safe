import SwiftUI
import UIKit

// MARK: - Parent Authentication Gate (Hashed PIN + Face ID / Touch ID)

struct ParentAuthGateSheet: View {
    @ObservedObject var store: KidsTubeStore
    let onUnlock: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var pinInput = ""
    @State private var confirmPinInput = ""
    @State private var isCreatingPIN = !ParentalSecurityVault.hasPIN
    @State private var failedAttempts = 0
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(BrandPalette.red.opacity(0.14))
                            .frame(width: 74, height: 74)
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(BrandPalette.red)
                    }

                    Text(
                        isCreatingPIN
                            ? (store.language == .vi ? "Tạo mã PIN Phụ huynh" : "Create Parent PIN")
                            : (store.language == .vi ? "Xác thực Phụ huynh" : "Parent Verification")
                    )
                    .font(.system(.title2, design: .rounded).weight(.bold))

                    Text(
                        isCreatingPIN
                            ? (store.language == .vi ? "Đặt mã PIN 4–6 số để bảo vệ khu vực quản lý kênh." : "Set a 4–6 digit PIN to protect parental controls.")
                            : (store.language == .vi ? "Nhập mã PIN để mở bảng điều khiển KidsTube." : "Enter your PIN to open KidsTube parental controls.")
                    )
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                    SecureField(store.language == .vi ? "Nhập mã PIN (4–6 số)" : "Enter 4–6 digit PIN", text: $pinInput)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 220)
                        .multilineTextAlignment(.center)

                    if isCreatingPIN {
                        SecureField(store.language == .vi ? "Nhập lại mã PIN" : "Confirm PIN", text: $confirmPinInput)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 220)
                            .multilineTextAlignment(.center)
                    }

                    if let err = errorMessage {
                        Text(err)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandPalette.red)
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        handleSubmit()
                    } label: {
                        Text(
                            isCreatingPIN
                                ? (store.language == .vi ? "Lưu PIN & Mở khóa" : "Save PIN & Unlock")
                                : (store.language == .vi ? "Mở khóa" : "Unlock")
                        )
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .frame(maxWidth: 220)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BrandPalette.red)
                    .clipShape(Capsule())
                    .disabled(failedAttempts >= 5)

                    if !isCreatingPIN && store.biometricEnabled && ParentalSecurityVault.canUseBiometrics() {
                        Button {
                            Task {
                                let ok = await ParentalSecurityVault.authenticateBiometrics(
                                    reason: store.language == .vi ? "Mở Chế độ Phụ huynh KidsTube" : "Unlock KidsTube Parent Mode"
                                )
                                if ok { onUnlock() }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "faceid")
                                Text("\(store.language == .vi ? "Mở bằng" : "Use") \(ParentalSecurityVault.biometricLabel())")
                                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            }
                        }
                        .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(24)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.language == .vi ? "Đóng" : "Close") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func handleSubmit() {
        errorMessage = nil
        if isCreatingPIN {
            guard pinInput.count >= 4, pinInput.count <= 6, pinInput.allSatisfy({ $0.isNumber }) else {
                errorMessage = store.language == .vi ? "Mã PIN cần từ 4 đến 6 chữ số." : "PIN must be 4–6 digits."
                return
            }
            guard pinInput == confirmPinInput else {
                errorMessage = store.language == .vi ? "Hai lần nhập PIN chưa khớp." : "PIN confirmation does not match."
                return
            }
            if ParentalSecurityVault.savePIN(pinInput) {
                onUnlock()
            }
        } else {
            if ParentalSecurityVault.verifyPIN(pinInput) {
                onUnlock()
            } else {
                failedAttempts += 1
                pinInput = ""
                if failedAttempts >= 5 {
                    errorMessage = store.language == .vi ? "Nhập sai quá 5 lần. Đóng và thử lại sau." : "Too many failed attempts."
                } else {
                    errorMessage = store.language == .vi ? "Mã PIN chưa đúng (\(5 - failedAttempts) lần còn lại)." : "Wrong PIN (\(5 - failedAttempts) attempts left)."
                }
            }
        }
    }
}

// MARK: - Parent Dashboard Hub (Clean 4-Section Switcher)

enum ParentSectionTab: String, CaseIterable, Identifiable {
    case channels
    case videos
    case kidsTime
    case settings

    var id: String { rawValue }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .channels: return lang == .vi ? "Kênh YT" : "Channels"
        case .videos: return lang == .vi ? "Video" : "Videos"
        case .kidsTime: return lang == .vi ? "Bé & Giờ" : "Kids"
        case .settings: return lang == .vi ? "Cài đặt" : "Settings"
        }
    }
}

struct ParentDashboardSheet: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSection: ParentSectionTab = .channels

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Picker("", selection: $selectedSection) {
                    ForEach(ParentSectionTab.allCases) { tab in
                        Text(tab.title(lang: store.language)).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color(uiColor: .systemBackground))
                .overlay(Divider(), alignment: .bottom)

                switch selectedSection {
                case .channels:
                    ParentChannelsManagerView(store: store)
                case .videos:
                    ParentVideosManagerView(store: store)
                case .kidsTime:
                    ParentKidsTimeView(store: store)
                case .settings:
                    ParentSettingsView(store: store)
                }
            }
            .navigationTitle(store.language == .vi ? "Quản lý Phụ huynh" : "Parental Controls")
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
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.language == .vi ? "Xong" : "Done") {
                        store.saveToDisk()
                        dismiss()
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Tab 1: Real-Time YouTube Channel Search & Easy Add/Remove Manager

private struct ParentChannelsManagerView: View {
    @ObservedObject var store: KidsTubeStore

    @State private var liveQuery = ""
    @State private var liveResults: [YouTubeChannelSearchResult] = []
    @State private var isSearching = false
    @State private var searchError: String? = nil
    @State private var searchTask: Task<Void, Never>? = nil

    @State private var quickAddMode: ChannelModerationMode = .modeAAuto
    @State private var filterText = ""

    private var filteredMyChannels: [ManagedChannel] {
        let q = filterText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return store.channels }
        return store.channels.filter {
            $0.name.lowercased().contains(q) || $0.category.title(lang: .vi).lowercased().contains(q)
        }
    }

    var body: some View {
        List {
            // Section 1: Real-Time YouTube Channel Search
            Section {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(BrandPalette.red)
                    TextField(
                        store.language == .vi ? "Gõ tên kênh YouTube, @handle hoặc link..." : "Type YouTube channel name, @handle or URL...",
                        text: $liveQuery
                    )
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .submitLabel(.search)
                    .onSubmit {
                        triggerLiveSearch(immediate: true)
                    }
                    .onChange(of: liveQuery) { _ in
                        triggerLiveSearch(immediate: false)
                    }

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
                        .buttonStyle(.borderless)
                    }
                }

                Picker(store.language == .vi ? "Khi thêm kênh mới" : "When adding channel", selection: $quickAddMode) {
                    Text(store.language == .vi ? "Tự hiện video (A)" : "Auto-show (A)").tag(ChannelModerationMode.modeAAuto)
                    Text(store.language == .vi ? "Chờ duyệt (B)" : "Queue (B)").tag(ChannelModerationMode.modeBPending)
                    Text(store.language == .vi ? "Thủ công (C)" : "Manual (C)").tag(ChannelModerationMode.modeCManual)
                }
                .pickerStyle(.segmented)

                if let err = searchError {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(BrandPalette.red)
                }

                if !liveResults.isEmpty {
                    ForEach(liveResults) { result in
                        let added = store.isChannelAdded(result.id)
                        HStack(spacing: 12) {
                            ChannelAvatarView(
                                name: result.title,
                                colorHex: result.suggestedCategory.defaultColorHex,
                                avatarURLString: result.avatarURL,
                                size: 42
                            )

                            VStack(alignment: .leading, spacing: 3) {
                                Text(result.title)
                                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .lineLimit(1)

                                HStack(spacing: 6) {
                                    Text(result.suggestedCategory.title(lang: store.language))
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(result.suggestedCategory.accentColor.opacity(0.15))
                                        .foregroundStyle(result.suggestedCategory.accentColor)
                                        .clipShape(Capsule())

                                    Text(result.subscriberText)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }

                                if !result.descriptionSnippet.isEmpty {
                                    Text(result.descriptionSnippet)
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
                                Text(
                                    added
                                        ? (store.language == .vi ? "Đã thêm" : "Added")
                                        : (store.language == .vi ? "+ Thêm" : "+ Add")
                                )
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(added ? Color.green.opacity(0.15) : BrandPalette.red)
                                .foregroundStyle(added ? Color.green : Color.white)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 3)
                    }
                } else if !liveQuery.trimmingCharacters(in: .whitespaces).isEmpty && !isSearching && searchError == nil {
                    Text(store.language == .vi ? "Đang chờ kết quả hoặc thử gõ tên rõ hơn..." : "No channels found yet. Try another keyword...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text(store.language == .vi ? "Tìm kiếm kênh thời gian thực trên YouTube" : "Real-Time YouTube Channel Search")
            } footer: {
                Text(store.language == .vi ? "Tự động gợi ý chủ đề học tập và đồng bộ video mới ngay khi bạn bấm + Thêm." : "Auto-detects learning category and fetches latest videos upon adding.")
            }

            // Section 2: Easy Management of Current Approved/Locked Channels
            Section {
                if store.channels.count > 4 {
                    TextField(store.language == .vi ? "Lọc nhanh kênh đã thêm..." : "Filter my channels...", text: $filterText)
                        .textInputAutocapitalization(.never)
                }

                ForEach(filteredMyChannels) { ch in
                    let videoCount = store.videos.filter { $0.channelId == ch.id && $0.status == .approved }.count
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            ChannelAvatarView(
                                name: ch.name,
                                colorHex: ch.avatarColorHex,
                                avatarURLString: ch.avatarURL,
                                size: 40
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(ch.name)
                                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                                        .lineLimit(1)
                                    if ch.status == .locked {
                                        Text(store.language == .vi ? "Đang khóa" : "Locked")
                                            .font(.system(size: 10, weight: .bold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(BrandPalette.red.opacity(0.14))
                                            .foregroundStyle(BrandPalette.red)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text("\(ch.category.title(lang: store.language)) • \(videoCount) video • \(ch.moderationMode.shortTag(lang: store.language))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Button {
                                store.syncSingleChannel(ch)
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .foregroundStyle(BrandPalette.blue)
                            }
                            .buttonStyle(.borderless)

                            Button {
                                store.setChannelStatus(ch, status: ch.status == .locked ? .approved : .locked)
                            } label: {
                                Image(systemName: ch.status == .locked ? "lock.open.fill" : "lock.fill")
                                    .foregroundStyle(ch.status == .locked ? .green : .orange)
                            }
                            .buttonStyle(.borderless)

                            Button(role: .destructive) {
                                store.removeChannel(ch)
                            } label: {
                                Image(systemName: "trash.fill")
                                    .foregroundStyle(BrandPalette.red)
                            }
                            .buttonStyle(.borderless)
                        }

                        // Quick 1-tap Category & Moderation Mode Menus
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
                                HStack(spacing: 4) {
                                    Image(systemName: ch.category.iconName)
                                    Text(ch.category.title(lang: store.language))
                                    Image(systemName: "chevron.down").font(.caption2)
                                }
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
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
                                    Image(systemName: "chevron.down").font(.caption2)
                                }
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color(uiColor: .secondarySystemFill))
                                .foregroundStyle(.primary)
                                .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onDelete { offsets in
                    for idx in offsets {
                        store.removeChannel(filteredMyChannels[idx])
                    }
                }
            } header: {
                HStack {
                    Text(store.language == .vi ? "Kênh đã thêm (\(store.channels.count))" : "My Channels (\(store.channels.count))")
                    Spacer()
                    Text(store.lastSyncLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            // Section 3: Curated One-Tap Presets
            Section(store.language == .vi ? "Gợi ý kênh giáo dục chuẩn" : "Recommended Educational Channels") {
                ForEach(CuratedCatalog.presets) { preset in
                    let added = store.isChannelAdded(preset.channelId)
                    HStack(spacing: 10) {
                        ChannelAvatarView(
                            name: preset.name,
                            colorHex: preset.avatarHex,
                            avatarURLString: nil,
                            size: 36
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.name).font(.subheadline.weight(.semibold))
                            Text("\(preset.category.title(lang: store.language)) • \(preset.ageRange)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            if added {
                                store.removeChannel(byId: preset.channelId)
                            } else {
                                store.addChannelFromPreset(preset)
                            }
                        } label: {
                            Text(added ? (store.language == .vi ? "Gỡ" : "Remove") : (store.language == .vi ? "+ Thêm" : "+ Add"))
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(added ? Color(uiColor: .secondarySystemFill) : BrandPalette.red.opacity(0.14))
                                .foregroundStyle(added ? Color.secondary : BrandPalette.red)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .onAppear {
            quickAddMode = store.defaultModerationMode
        }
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
            if !immediate {
                try? await Task.sleep(nanoseconds: 450_000_000)
            }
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

// MARK: - Tab 2: Video Moderation & Auto-Category Manager

private struct ParentVideosManagerView: View {
    @ObservedObject var store: KidsTubeStore
    @State private var statusFilter: VideoApprovalStatus = .approved
    @State private var manualVideoInput = ""
    @State private var manualVideoTitle = ""
    @State private var manualVideoChannelId = ""

    private var filteredVideos: [ManagedVideo] {
        store.videos.filter { $0.status == statusFilter }
    }

    var body: some View {
        List {
            Section {
                Picker("", selection: $statusFilter) {
                    Text("\(store.language == .vi ? "Chờ duyệt" : "Pending") (\(store.pendingVideos.count))")
                        .tag(VideoApprovalStatus.pending)
                    Text(store.language == .vi ? "Đã duyệt" : "Approved")
                        .tag(VideoApprovalStatus.approved)
                    Text(store.language == .vi ? "Đã chặn" : "Blocked")
                        .tag(VideoApprovalStatus.blocked)
                }
                .pickerStyle(.segmented)

                HStack {
                    Button {
                        store.recategorizeAllVideos()
                    } label: {
                        Label(
                            store.language == .vi ? "Tự phân loại lại tất cả" : "Re-categorize All",
                            systemImage: "sparkles"
                        )
                        .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.borderless)

                    Spacer()

                    if !store.pendingVideos.isEmpty {
                        Button(store.language == .vi ? "Duyệt hết (\(store.pendingVideos.count))" : "Approve All") {
                            store.approveAllPendingVideos()
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandPalette.blue)
                        .buttonStyle(.borderless)
                    }
                }
            }

            Section(store.language == .vi ? "Danh sách video (\(filteredVideos.count))" : "Videos (\(filteredVideos.count))") {
                if filteredVideos.isEmpty {
                    Text(store.language == .vi ? "Không có video nào ở trạng thái này." : "No videos in this state.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(filteredVideos.prefix(40)) { vid in
                        HStack(spacing: 10) {
                            Color(uiColor: .secondarySystemFill)
                                .frame(width: 84, height: 48)
                                .overlay(SafeThumbnailView(url: vid.thumbnailURL))
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(vid.title)
                                    .font(.caption.weight(.bold))
                                    .lineLimit(2)

                                HStack(spacing: 5) {
                                    Text(vid.channelName)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)

                                    Menu {
                                        ForEach(LearningCategory.contentCategories) { cat in
                                            Button(cat.title(lang: store.language)) {
                                                store.updateVideoCategory(vid, category: cat)
                                            }
                                        }
                                    } label: {
                                        Text(vid.categories.map { $0.title(lang: store.language) }.joined(separator: ", "))
                                            .font(.system(size: 10, weight: .bold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(vid.primaryCategory.accentColor.opacity(0.14))
                                            .foregroundStyle(vid.primaryCategory.accentColor)
                                            .clipShape(Capsule())
                                            .lineLimit(1)
                                    }
                                }
                            }

                            Spacer(minLength: 4)

                            if vid.status != .approved {
                                Button {
                                    store.setVideoStatus(vid, status: .approved)
                                } label: {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(.green)
                                }
                                .buttonStyle(.borderless)
                            }

                            if vid.status != .blocked {
                                Button {
                                    store.setVideoStatus(vid, status: .blocked)
                                } label: {
                                    Image(systemName: "hand.raised.slash.fill")
                                        .font(.subheadline)
                                        .foregroundStyle(BrandPalette.red)
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            Section(store.language == .vi ? "Thêm thủ công 1 video (tự động phân loại)" : "Add Single Video (Auto-Categorized)") {
                TextField(store.language == .vi ? "Link hoặc ID video YouTube (11 ký tự)" : "YouTube video URL or ID", text: $manualVideoInput)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                TextField(store.language == .vi ? "Tiêu đề video" : "Video title", text: $manualVideoTitle)

                if !store.channels.isEmpty {
                    Picker(store.language == .vi ? "Thuộc kênh" : "Channel", selection: $manualVideoChannelId) {
                        ForEach(store.channels) { ch in
                            Text(ch.name).tag(ch.id)
                        }
                    }
                }

                Button(store.language == .vi ? "Duyệt & Tự phân loại" : "Approve & Auto-Categorize") {
                    let cid = manualVideoChannelId.isEmpty ? store.channels.first?.id : manualVideoChannelId
                    store.addManualVideo(urlOrId: manualVideoInput, title: manualVideoTitle, category: nil, channelId: cid)
                    manualVideoInput = ""
                    manualVideoTitle = ""
                }
                .disabled(store.channels.isEmpty || manualVideoInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .listStyle(.insetGrouped)
        .onAppear {
            if !store.pendingVideos.isEmpty {
                statusFilter = .pending
            }
            if manualVideoChannelId.isEmpty {
                manualVideoChannelId = store.channels.first?.id ?? ""
            }
        }
    }
}

// MARK: - Tab 3: Child Profiles & Screen Time Control

private struct ParentKidsTimeView: View {
    @ObservedObject var store: KidsTubeStore

    @State private var newChildName = ""
    @State private var newChildAge = "6-8"
    @State private var newChildLimit = 45
    @State private var newChildAvatarIdx = 0

    var body: some View {
        Form {
            Section(store.language == .vi ? "Tổng quan hôm nay (\(store.activeChild.nickname))" : "Today Overview (\(store.activeChild.nickname))") {
                HStack {
                    statTile(title: store.language == .vi ? "Đã xem" : "Watched", value: "\(store.activeChild.watchedSecondsToday / 60)p", color: BrandPalette.red)
                    statTile(title: store.language == .vi ? "Còn lại" : "Left", value: "\(store.remainingSecondsToday / 60)p", color: BrandPalette.blue)
                    statTile(title: store.language == .vi ? "Video duyệt" : "Approved", value: "\(store.approvedVideosForActiveChild.count)", color: .green)
                }
                .padding(.vertical, 4)

                if !store.categoryWatchStats.isEmpty {
                    ForEach(store.categoryWatchStats.prefix(4), id: \.category) { item in
                        HStack {
                            Text(item.category.title(lang: store.language))
                                .font(.caption.weight(.medium))
                            Spacer()
                            Text("\(item.minutes) \(store.language == .vi ? "phút" : "min")")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(item.category.accentColor)
                        }
                    }
                }
            }

            Section(store.language == .vi ? "Giới hạn thời gian (\(store.activeChild.nickname))" : "Screen Time (\(store.activeChild.nickname))") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach([15, 30, 45, 60, 90], id: \.self) { mins in
                            let selected = store.activeChild.dailyLimitMinutes == mins
                            Button {
                                var updated = store.activeChild
                                updated.dailyLimitMinutes = mins
                                store.updateChild(updated)
                            } label: {
                                Text("\(mins)p")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selected ? BrandPalette.red : Color(uiColor: .secondarySystemFill))
                                    .foregroundStyle(selected ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .padding(.vertical, 2)
                }

                Toggle(
                    store.language == .vi ? "Tạm dừng ứng dụng ngay" : "Pause App Now",
                    isOn: Binding(
                        get: { store.activeChild.isPaused },
                        set: { val in
                            var u = store.activeChild
                            u.isPaused = val
                            store.updateChild(u)
                        }
                    )
                )

                Toggle(
                    store.language == .vi ? "Khung giờ cho phép (\(store.activeChild.allowedStartHour):00 – \(store.activeChild.allowedEndHour):00)" : "Allowed Hours (\(store.activeChild.allowedStartHour):00 – \(store.activeChild.allowedEndHour):00)",
                    isOn: Binding(
                        get: { store.activeChild.enforceTimeWindow },
                        set: { val in
                            var u = store.activeChild
                            u.enforceTimeWindow = val
                            store.updateChild(u)
                        }
                    )
                )

                HStack {
                    Button(store.language == .vi ? "+15 phút hôm nay" : "+15m today") {
                        store.grantExtraMinutes(15, for: store.activeChild.id)
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                    Button(store.language == .vi ? "Đặt lại giờ hôm nay" : "Reset today") {
                        store.resetTodayWatchTime(for: store.activeChild.id)
                    }
                    .foregroundStyle(.secondary)
                    .buttonStyle(.borderless)
                }
            }

            Section(store.language == .vi ? "Hồ sơ các bé (\(store.children.count))" : "Child Profiles (\(store.children.count))") {
                ForEach(store.children) { child in
                    HStack {
                        ChildAvatarBadge(child: child, size: 30)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(child.nickname).font(.subheadline.weight(.semibold))
                            Text("\(child.ageBand) • \(child.dailyLimitMinutes)p/ngày")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if child.id == store.activeChild.id {
                            Text(store.language == .vi ? "Đang chọn" : "Active")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrandPalette.red)
                        } else {
                            Button(store.language == .vi ? "Chọn" : "Select") {
                                store.switchActiveChild(child.id)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
                .onDelete { offsets in
                    for idx in offsets {
                        store.deleteChild(store.children[idx])
                    }
                }

                TextField(store.language == .vi ? "Thêm biệt danh bé mới..." : "New child nickname...", text: $newChildName)
                Picker(store.language == .vi ? "Nhóm tuổi" : "Age Band", selection: $newChildAge) {
                    Text("3-5").tag("3-5")
                    Text("6-8").tag("6-8")
                    Text("9-12").tag("9-12")
                }
                .pickerStyle(.segmented)

                Button(store.language == .vi ? "+ Thêm hồ sơ bé" : "+ Add Child Profile") {
                    let opt = ChildProfile.avatarOptions[newChildAvatarIdx % ChildProfile.avatarOptions.count]
                    store.addChildProfile(
                        nickname: newChildName,
                        avatarSymbol: opt.symbol,
                        avatarHex: opt.hex,
                        ageBand: newChildAge,
                        dailyLimitMinutes: newChildLimit
                    )
                    newChildName = ""
                    newChildAvatarIdx += 1
                }
                .disabled(newChildName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func statTile(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.title2, design: .rounded).weight(.heavy))
                .foregroundStyle(color)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Tab 4: Auto-Refresh, Auto-Categorize, Sync & Security Settings

private struct ParentSettingsView: View {
    @ObservedObject var store: KidsTubeStore

    @State private var syncCodeInput = ""
    @State private var showChangePIN = false
    @State private var newPINText = ""

    var body: some View {
        Form {
            Section(store.language == .vi ? "Tự động làm mới & Phân loại video" : "Auto-Refresh & Auto-Categorize") {
                Toggle(
                    store.language == .vi ? "Tự động làm mới video" : "Auto-Refresh Videos",
                    isOn: $store.autoRefreshEnabled
                )
                .onChange(of: store.autoRefreshEnabled) { _ in store.saveToDisk() }

                if store.autoRefreshEnabled {
                    Picker(store.language == .vi ? "Chu kỳ làm mới" : "Refresh Interval", selection: $store.autoRefreshIntervalMinutes) {
                        Text(store.language == .vi ? "Mỗi 15 phút" : "Every 15m").tag(15)
                        Text(store.language == .vi ? "Mỗi 30 phút" : "Every 30m").tag(30)
                        Text(store.language == .vi ? "Mỗi 1 giờ" : "Every 1h").tag(60)
                        Text(store.language == .vi ? "Mỗi 3 giờ" : "Every 3h").tag(180)
                    }
                    .onChange(of: store.autoRefreshIntervalMinutes) { _ in store.saveToDisk() }
                }

                Toggle(
                    store.language == .vi ? "Tự động phân loại theo nội dung" : "Auto-Categorize Videos",
                    isOn: $store.autoCategorizeEnabled
                )
                .onChange(of: store.autoCategorizeEnabled) { _ in store.saveToDisk() }

                Picker(store.language == .vi ? "Chế độ mặc định khi thêm kênh" : "Default Channel Mode", selection: $store.defaultModerationMode) {
                    ForEach(ChannelModerationMode.allCases, id: \.self) { m in
                        Text(m.title(lang: store.language)).tag(m)
                    }
                }
                .onChange(of: store.defaultModerationMode) { _ in store.saveToDisk() }

                HStack {
                    Text(store.language == .vi ? "Cập nhật gần nhất" : "Last Sync")
                    Spacer()
                    Text(store.lastSyncLabel)
                        .foregroundStyle(.secondary)
                }

                Button(store.language == .vi ? "Làm mới & Tự phân loại ngay" : "Refresh & Categorize Now") {
                    store.syncAllApprovedChannels(silent: false)
                }
                .disabled(store.isSyncing)
            }

            Section(store.language == .vi ? "Đồng bộ iPhone ↔ iPad" : "Sync iPhone ↔ iPad") {
                Button(store.language == .vi ? "Sao chép mã đồng bộ gia đình" : "Copy Family Sync Code") {
                    if let code = store.exportFamilySyncCode() {
                        UIPasteboard.general.string = code
                        store.showToast(store.language == .vi ? "Đã copy mã đồng bộ! Dán vào máy kia." : "Sync code copied!", isError: false)
                    }
                }

                TextField(store.language == .vi ? "Dán mã đồng bộ từ máy kia..." : "Paste sync code...", text: $syncCodeInput)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)

                Button(store.language == .vi ? "Nhập & Đồng bộ ngay" : "Import & Sync") {
                    if store.importFamilySyncCode(syncCodeInput) {
                        syncCodeInput = ""
                    }
                }
                .disabled(syncCodeInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Section(store.language == .vi ? "Giao diện, Bảo mật & Dữ liệu" : "Appearance, Security & Data") {
                Picker(store.language == .vi ? "Chế độ sáng/tối" : "Theme", selection: $store.themeMode) {
                    ForEach(AppThemeMode.allCases, id: \.self) { m in
                        Text(m.title(lang: store.language)).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: store.themeMode) { _ in store.saveToDisk() }

                Picker(store.language == .vi ? "Ngôn ngữ" : "Language", selection: $store.language) {
                    Text("Tiếng Việt").tag(AppLanguage.vi)
                    Text("English").tag(AppLanguage.en)
                }
                .pickerStyle(.segmented)
                .onChange(of: store.language) { _ in store.saveToDisk() }

                if ParentalSecurityVault.canUseBiometrics() {
                    Toggle(
                        "\(store.language == .vi ? "Mở khóa bằng" : "Unlock with") \(ParentalSecurityVault.biometricLabel())",
                        isOn: $store.biometricEnabled
                    )
                    .onChange(of: store.biometricEnabled) { _ in store.saveToDisk() }
                }

                Button(store.language == .vi ? "Đổi mã PIN Phụ huynh" : "Change Parent PIN") {
                    showChangePIN.toggle()
                }
                if showChangePIN {
                    HStack {
                        SecureField(store.language == .vi ? "PIN mới (4–6 số)" : "New 4–6 digit PIN", text: $newPINText)
                            .keyboardType(.numberPad)
                        Button(store.language == .vi ? "Lưu" : "Save") {
                            if ParentalSecurityVault.savePIN(newPINText) {
                                newPINText = ""
                                showChangePIN = false
                                store.showToast(store.language == .vi ? "Đã cập nhật mã PIN." : "PIN updated.", isError: false)
                            } else {
                                store.showToast(store.language == .vi ? "PIN phải gồm 4–6 chữ số." : "PIN must be 4–6 digits.", isError: true)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(BrandPalette.red)
                    }
                }

                Button(store.language == .vi ? "Xóa lịch sử xem của \(store.activeChild.nickname)" : "Clear History") {
                    store.clearHistory(for: store.activeChild.id)
                }

                Button(store.language == .vi ? "Xả bộ nhớ đệm ảnh (giải phóng RAM)" : "Clear Thumbnail Cache") {
                    DownsampledImageCache.shared.clearCache()
                    store.showToast(store.language == .vi ? "Đã dọn bộ nhớ đệm ảnh." : "Thumbnail cache cleared.", isError: false)
                }
            }
        }
    }
}
