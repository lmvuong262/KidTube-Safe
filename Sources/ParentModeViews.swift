import SwiftUI
import UIKit

// MARK: - Parent Authentication Gate (Hashed PIN + Face ID / Touch ID + First-Time Setup)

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
                            ? (store.language == .vi ? "Đặt mã PIN 4–6 số để bảo vệ khu vực kiểm soát nội dung." : "Set a 4–6 digit PIN to protect parental controls.")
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

// MARK: - Complete Parent Mode Dashboard

struct ParentDashboardSheet: View {
    @ObservedObject var store: KidsTubeStore
    @Environment(\.dismiss) private var dismiss

    @State private var customChannelInput = ""
    @State private var customChannelName = ""
    @State private var customChannelCategory: LearningCategory = .english
    @State private var isResolvingChannel = false

    @State private var manualVideoInput = ""
    @State private var manualVideoTitle = ""
    @State private var manualVideoCategory: LearningCategory = .english
    @State private var manualVideoChannelId = ""

    @State private var newChildName = ""
    @State private var newChildAge = "6-8"
    @State private var newChildLimit = 45
    @State private var newChildAvatarIdx = 0

    @State private var syncCodeInput = ""
    @State private var showChangePIN = false
    @State private var newPINText = ""

    var body: some View {
        NavigationView {
            Form {
                Group {
                    // 1. Overview Stats
                    Section(store.language == .vi ? "Tổng quan hôm nay (\(store.activeChild.nickname))" : "Today Overview (\(store.activeChild.nickname))") {
                        HStack {
                            statTile(
                                title: store.language == .vi ? "Đã xem" : "Watched",
                                value: "\(store.activeChild.watchedSecondsToday / 60)p",
                                color: BrandPalette.red
                            )
                            statTile(
                                title: store.language == .vi ? "Kênh duyệt" : "Channels",
                                value: "\(store.approvedChannelsForActiveChild.count)",
                                color: BrandPalette.blue
                            )
                            statTile(
                                title: store.language == .vi ? "Chờ duyệt" : "Pending",
                                value: "\(store.pendingVideos.count)",
                                color: Color.orange
                            )
                        }
                        .padding(.vertical, 4)

                        if !store.categoryWatchStats.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(store.language == .vi ? "Chủ đề bé quan tâm" : "Top Topics")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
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
                    }

                    // 2. Pending Videos Moderation Queue (Mode B Default)
                    if !store.pendingVideos.isEmpty {
                        Section(store.language == .vi ? "Video mới chờ duyệt (\(store.pendingVideos.count))" : "Pending Video Approval (\(store.pendingVideos.count))") {
                            Button(store.language == .vi ? "Duyệt tất cả \(store.pendingVideos.count) video" : "Approve All (\(store.pendingVideos.count))") {
                                store.approveAllPendingVideos()
                            }
                            .foregroundStyle(BrandPalette.blue)

                            ForEach(store.pendingVideos.prefix(20)) { vid in
                                HStack(spacing: 10) {
                                    Color(uiColor: .secondarySystemFill)
                                        .frame(width: 76, height: 43)
                                        .overlay(SafeThumbnailView(url: vid.thumbnailURL))
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(vid.title)
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(2)
                                        Text(vid.channelName)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Button {
                                        store.setVideoStatus(vid, status: .approved)
                                    } label: {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.green)
                                    }
                                    .buttonStyle(.borderless)

                                    Button {
                                        store.setVideoStatus(vid, status: .blocked)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(BrandPalette.red)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }

                    // 3. Screen Time Control for Active Child
                    Section(store.language == .vi ? "Kiểm soát thời gian (\(store.activeChild.nickname))" : "Screen Time (\(store.activeChild.nickname))") {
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
                                set: { newVal in
                                    var updated = store.activeChild
                                    updated.isPaused = newVal
                                    store.updateChild(updated)
                                }
                            )
                        )

                        Toggle(
                            store.language == .vi ? "Giới hạn khung giờ (\(store.activeChild.allowedStartHour):00 – \(store.activeChild.allowedEndHour):00)" : "Allowed Hours (\(store.activeChild.allowedStartHour):00 – \(store.activeChild.allowedEndHour):00)",
                            isOn: Binding(
                                get: { store.activeChild.enforceTimeWindow },
                                set: { newVal in
                                    var updated = store.activeChild
                                    updated.enforceTimeWindow = newVal
                                    store.updateChild(updated)
                                }
                            )
                        )

                        HStack {
                            Button(store.language == .vi ? "+15 phút hôm nay" : "+15 min today") {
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

                    // 4. Add YouTube Channel (Name / URL / @handle / UC...)
                    Section(store.language == .vi ? "Thêm kênh YouTube cho bé" : "Add YouTube Channel") {
                        Picker(store.language == .vi ? "Chế độ kiểm duyệt mặc định" : "Default Moderation", selection: $store.defaultModerationMode) {
                            ForEach(ChannelModerationMode.allCases, id: \.self) { m in
                                Text(m.title(lang: store.language)).tag(m)
                            }
                        }
                        .onChange(of: store.defaultModerationMode) { _ in store.saveToDisk() }

                        TextField(
                            store.language == .vi ? "Tên kênh, @handle, link hoặc mã UC..." : "Channel name, @handle, URL or UC...",
                            text: $customChannelInput
                        )
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)

                        TextField(store.language == .vi ? "Tên hiển thị (tùy chọn)" : "Display name (optional)", text: $customChannelName)

                        Picker(store.language == .vi ? "Danh mục học tập" : "Category", selection: $customChannelCategory) {
                            ForEach(LearningCategory.contentCategories) { cat in
                                Text(cat.title(lang: store.language)).tag(cat)
                            }
                        }

                        Button {
                            resolveAndAddChannel()
                        } label: {
                            if isResolvingChannel {
                                ProgressView()
                            } else {
                                Text(store.language == .vi ? "Tìm trên YouTube & Duyệt kênh" : "Find on YouTube & Approve")
                            }
                        }
                        .disabled(isResolvingChannel || customChannelInput.trimmingCharacters(in: .whitespaces).isEmpty)
                    }

                    // 5. Curated Educational Channels
                    Section(store.language == .vi ? "Kênh giáo dục gợi ý sẵn" : "Curated Educational Channels") {
                        ForEach(CuratedCatalog.presets) { preset in
                            let exists = store.channels.contains { $0.id == preset.channelId }
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name).font(.subheadline.weight(.semibold))
                                    Text("\(preset.category.title(lang: store.language)) • \(preset.ageRange)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    store.addChannelFromPreset(preset)
                                } label: {
                                    Text(exists ? (store.language == .vi ? "Quét mới" : "Sync") : (store.language == .vi ? "+ Duyệt" : "+ Approve"))
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(BrandPalette.red.opacity(0.14))
                                        .foregroundStyle(BrandPalette.red)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }

                Group {
                    // 6. Manage Approved & Locked Channels
                    Section(store.language == .vi ? "Quản lý kênh (\(store.channels.count))" : "Manage Channels (\(store.channels.count))") {
                        ForEach(store.channels) { ch in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ch.name).font(.subheadline.weight(.bold))
                                    Text("\(ch.status.title(lang: store.language)) • \(ch.moderationMode.shortTag(lang: store.language))")
                                        .font(.caption)
                                        .foregroundStyle(ch.status == .locked ? BrandPalette.red : .secondary)
                                }
                                Spacer()
                                Button {
                                    store.syncSingleChannel(ch)
                                } label: {
                                    Image(systemName: "arrow.clockwise")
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
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }

                    // 7. Add Single Manual Video
                    Section(store.language == .vi ? "Thêm thủ công 1 video" : "Add Single Video Manually") {
                        TextField(store.language == .vi ? "Link hoặc ID video YouTube (11 ký tự)" : "YouTube video URL or ID", text: $manualVideoInput)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                        TextField(store.language == .vi ? "Tên video" : "Video title", text: $manualVideoTitle)

                        Picker(store.language == .vi ? "Danh mục" : "Category", selection: $manualVideoCategory) {
                            ForEach(LearningCategory.contentCategories) { cat in
                                Text(cat.title(lang: store.language)).tag(cat)
                            }
                        }

                        if !store.channels.isEmpty {
                            Picker(store.language == .vi ? "Thuộc kênh" : "Channel", selection: $manualVideoChannelId) {
                                ForEach(store.channels) { ch in
                                    Text(ch.name).tag(ch.id)
                                }
                            }
                        }

                        Button(store.language == .vi ? "Duyệt & Thêm video" : "Approve & Add Video") {
                            let cid = manualVideoChannelId.isEmpty ? store.channels.first?.id : manualVideoChannelId
                            store.addManualVideo(urlOrId: manualVideoInput, title: manualVideoTitle, category: manualVideoCategory, channelId: cid)
                            manualVideoInput = ""
                            manualVideoTitle = ""
                        }
                        .disabled(store.channels.isEmpty || manualVideoInput.trimmingCharacters(in: .whitespaces).isEmpty)
                    }

                    // 8. Multi-Child Profile Manager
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

                    // 9. Quick Sync iPhone <-> iPad
                    Section(store.language == .vi ? "Đồng bộ iPhone ↔ iPad" : "Sync iPhone ↔ iPad") {
                        Button(store.language == .vi ? "Sao chép mã đồng bộ gia đình" : "Copy Family Sync Code") {
                            if let code = store.exportFamilySyncCode() {
                                UIPasteboard.general.string = code
                                store.showToast(store.language == .vi ? "Đã copy mã đồng bộ! Dán vào máy kia." : "Sync code copied!", isError: false)
                            }
                        }

                        TextField(store.language == .vi ? "Dán mã đồng bộ từ máy kia..." : "Paste sync code from other device...", text: $syncCodeInput)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)

                        Button(store.language == .vi ? "Nhập & Đồng bộ ngay" : "Import & Sync Now") {
                            if store.importFamilySyncCode(syncCodeInput) {
                                syncCodeInput = ""
                            }
                        }
                        .disabled(syncCodeInput.trimmingCharacters(in: .whitespaces).isEmpty)
                    }

                    // 10. Appearance, Security & Data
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

                        Button(store.language == .vi ? "Xóa lịch sử xem của \(store.activeChild.nickname)" : "Clear \(store.activeChild.nickname)'s History") {
                            store.clearHistory(for: store.activeChild.id)
                        }

                        Button(store.language == .vi ? "Xả bộ nhớ đệm ảnh (giải phóng RAM)" : "Clear Thumbnail Cache") {
                            DownsampledImageCache.shared.clearCache()
                            store.showToast(store.language == .vi ? "Đã dọn bộ nhớ đệm ảnh." : "Thumbnail cache cleared.", isError: false)
                        }
                    }
                }
            }
            .navigationTitle(store.language == .vi ? "Bảng điều khiển Phụ huynh" : "Parental Dashboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.language == .vi ? "Xong" : "Done") {
                        store.saveToDisk()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if manualVideoChannelId.isEmpty {
                    manualVideoChannelId = store.channels.first?.id ?? ""
                }
            }
        }
        .navigationViewStyle(.stack)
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

    private func resolveAndAddChannel() {
        let raw = customChannelInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }

        Task {
            isResolvingChannel = true
            defer { isResolvingChannel = false }
            do {
                let channelId = try await YouTubeSyncService.resolveChannelID(from: raw)
                let typed = customChannelName.trimmingCharacters(in: .whitespacesAndNewlines)
                let fallback = raw.hasPrefix("http") || raw.hasPrefix("UC") ? channelId : raw.replacingOccurrences(of: "@", with: "")
                store.addChannel(
                    channelId: channelId,
                    name: typed.isEmpty ? fallback : typed,
                    handleOrUrl: raw,
                    category: customChannelCategory
                )
                customChannelInput = ""
                customChannelName = ""
            } catch {
                store.showToast(error.localizedDescription, isError: true)
            }
        }
    }
}
