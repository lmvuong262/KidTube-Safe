import SwiftUI
import UIKit

// MARK: - Parent Authentication Gate (Clean Visual PIN Keypad + Face ID / Touch ID)

struct ParentAuthGateSheet: View {
    @ObservedObject var store: KidsTubeStore
    let onUnlock: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var pinInput = ""
    @State private var confirmPinInput = ""
    @State private var isConfirmingNewPIN = false
    @State private var isCreatingPIN = !ParentalSecurityVault.hasPIN
    @State private var lockoutSeconds = ParentalSecurityVault.remainingLockoutSeconds()
    @State private var errorMessage: String? = nil

    private var accent: Color { store.festiveTheme.accentColor }

    private var activeDigits: String {
        (isCreatingPIN && isConfirmingNewPIN) ? confirmPinInput : pinInput
    }

    private var canUseBio: Bool {
        !isCreatingPIN && store.biometricEnabled && ParentalSecurityVault.canUseBiometrics()
    }

    private var headerTitle: String {
        if isCreatingPIN {
            if isConfirmingNewPIN {
                return store.language == .vi ? "Xác nhận mã PIN" : "Confirm PIN"
            }
            return store.language == .vi ? "Tạo mã PIN Phụ huynh" : "Create Parent PIN"
        }
        return store.language == .vi ? "Chế độ Phụ huynh" : "Parent Mode"
    }

    private var headerSubtitle: String {
        if isCreatingPIN {
            if isConfirmingNewPIN {
                return store.language == .vi ? "Nhập lại đúng mã PIN vừa tạo" : "Re-enter your new PIN to confirm"
            }
            return store.language == .vi ? "Chọn từ 4 đến 6 chữ số để khóa cài đặt" : "Choose 4 to 6 digits to lock settings"
        }
        return store.language == .vi ? "Nhập mã PIN (4–6 chữ số)" : "Enter your 4–6 digit PIN"
    }

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    VStack(spacing: 6) {
                        Image(systemName: lockoutSeconds > 0 ? "lock.fill" : "lock.shield.fill")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(lockoutSeconds > 0 ? BrandPalette.red : accent)
                            .padding(.top, 6)

                        Text(headerTitle)
                            .font(.system(.title3, design: .rounded).weight(.bold))

                        Text(headerSubtitle)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    // Visual PIN Dots (4–6 digits)
                    HStack(spacing: 12) {
                        let totalDots = isCreatingPIN ? 6 : max(4, min(6, activeDigits.count))
                        ForEach(0..<totalDots, id: \.self) { idx in
                            let filled = idx < activeDigits.count
                            Circle()
                                .fill(filled ? accent : Color.clear)
                                .frame(width: 14, height: 14)
                                .overlay(
                                    Circle()
                                        .stroke(filled ? accent : Color(uiColor: .tertiaryLabel), lineWidth: 1.6)
                                )
                                .scaleEffect(filled ? 1.12 : 1.0)
                                .animation(.spring(response: 0.18, dampingFraction: 0.72), value: activeDigits.count)
                        }
                    }
                    .frame(height: 24)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(store.language == .vi ? "Đã nhập \(activeDigits.count) chữ số PIN" : "\(activeDigits.count) PIN digits entered")

                    if lockoutSeconds > 0 {
                        let m = lockoutSeconds / 60
                        let s = lockoutSeconds % 60
                        Text(store.language == .vi ? String(format: "Tạm khóa %d:%02d", m, s) : String(format: "Locked %d:%02d", m, s))
                            .font(.system(.footnote, design: .rounded).weight(.bold))
                            .foregroundStyle(BrandPalette.red)
                    } else if let err = errorMessage {
                        Text(err)
                            .font(.system(.footnote, design: .rounded).weight(.semibold))
                            .foregroundStyle(BrandPalette.red)
                    } else {
                        Color.clear.frame(height: 16)
                    }

                    // Native 3x4 Circular PIN Keypad
                    VStack(spacing: 10) {
                        ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { row in
                            HStack(spacing: 22) {
                                ForEach(row, id: \.self) { digit in
                                    pinKeypadButton(label: "\(digit)") {
                                        appendDigit("\(digit)")
                                    }
                                }
                            }
                        }

                        HStack(spacing: 22) {
                            // Bottom-left: Biometrics or Back (when confirming new PIN)
                            if isCreatingPIN && isConfirmingNewPIN {
                                Button {
                                    HapticFeedback.selectionChanged()
                                    confirmPinInput = ""
                                    isConfirmingNewPIN = false
                                    errorMessage = nil
                                } label: {
                                    Image(systemName: "arrow.uturn.backward")
                                        .font(.system(size: 20, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .frame(width: 60, height: 60)
                                        .contentShape(Circle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .accessibilityLabel(store.language == .vi ? "Nhập lại bước trước" : "Go Back")
                            } else if canUseBio {
                                Button {
                                    triggerBiometricUnlock()
                                } label: {
                                    Image(systemName: "faceid")
                                        .font(.system(size: 24, weight: .medium))
                                        .foregroundStyle(accent)
                                        .frame(width: 60, height: 60)
                                        .background(accent.opacity(0.10))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .accessibilityLabel(ParentalSecurityVault.biometricLabel())
                            } else {
                                Color.clear.frame(width: 60, height: 60)
                            }

                            pinKeypadButton(label: "0") {
                                appendDigit("0")
                            }

                            // Bottom-right: Delete
                            Button {
                                deleteLastDigit()
                            } label: {
                                Image(systemName: "delete.left.fill")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(activeDigits.isEmpty ? Color(uiColor: .tertiaryLabel) : Color.primary)
                                    .frame(width: 60, height: 60)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .disabled(activeDigits.isEmpty || lockoutSeconds > 0)
                            .accessibilityLabel(store.language == .vi ? "Xóa một số" : "Delete Digit")
                        }
                    }
                    .disabled(lockoutSeconds > 0)
                    .opacity(lockoutSeconds > 0 ? 0.45 : 1.0)

                    // Primary Submit Button (Active as soon as 4..6 digits are entered)
                    Button {
                        handleSubmit()
                    } label: {
                        Text(
                            isCreatingPIN
                                ? (isConfirmingNewPIN
                                   ? (store.language == .vi ? "Lưu & Mở" : "Save & Unlock")
                                   : (store.language == .vi ? "Tiếp tục" : "Continue"))
                                : (store.language == .vi ? "Mở khóa" : "Unlock")
                        )
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .frame(maxWidth: 256)
                        .frame(height: 48)
                        .background(activeDigits.count >= 4 && lockoutSeconds == 0 ? accent : Color(uiColor: .tertiarySystemFill))
                        .foregroundStyle(activeDigits.count >= 4 && lockoutSeconds == 0 ? Color.white : Color(uiColor: .secondaryLabel))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(TactileControlButtonStyle())
                    .disabled(activeDigits.count < 4 || lockoutSeconds > 0)

                    if canUseBio && lockoutSeconds > 0 {
                        Button {
                            triggerBiometricUnlock()
                        } label: {
                            Label(
                                store.language == .vi
                                    ? "Quên PIN? Mở bằng \(ParentalSecurityVault.biometricLabel())"
                                    : "Forgot PIN? Use \(ParentalSecurityVault.biometricLabel())",
                                systemImage: "faceid"
                            )
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(TactileControlButtonStyle())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .task(id: lockoutSeconds > 0) {
                while lockoutSeconds > 0 && !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    guard !Task.isCancelled else { break }
                    lockoutSeconds = ParentalSecurityVault.remainingLockoutSeconds()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.language == .vi ? "Đóng" : "Close") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
        .onAppear {
            pinInput = ""
            confirmPinInput = ""
            isConfirmingNewPIN = false
            errorMessage = nil
            isCreatingPIN = !ParentalSecurityVault.hasPIN
            lockoutSeconds = ParentalSecurityVault.remainingLockoutSeconds()
        }
    }

    private func pinKeypadButton(label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(.title2, design: .rounded).weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: 60, height: 60)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(Circle())
        }
        .buttonStyle(TactileControlButtonStyle())
        .accessibilityLabel(label)
    }

    private func appendDigit(_ digit: String) {
        guard lockoutSeconds == 0 else { return }
        HapticFeedback.selectionChanged()
        errorMessage = nil
        if isCreatingPIN && isConfirmingNewPIN {
            guard confirmPinInput.count < 6 else { return }
            confirmPinInput.append(digit)
        } else {
            guard pinInput.count < 6 else { return }
            pinInput.append(digit)
        }
    }

    private func deleteLastDigit() {
        HapticFeedback.selectionChanged()
        if isCreatingPIN && isConfirmingNewPIN {
            if !confirmPinInput.isEmpty { confirmPinInput.removeLast() }
        } else {
            if !pinInput.isEmpty { pinInput.removeLast() }
        }
    }

    private func triggerBiometricUnlock() {
        Task {
            let ok = await ParentalSecurityVault.authenticateBiometrics(
                reason: store.language == .vi ? "Mở Chế độ Phụ huynh Bắp Bơ TV" : "Unlock Parent Mode"
            )
            if ok {
                await MainActor.run {
                    onUnlock()
                }
            }
        }
    }

    private func handleSubmit() {
        errorMessage = nil
        if isCreatingPIN {
            if !isConfirmingNewPIN {
                guard pinInput.count >= 4, pinInput.count <= 6, pinInput.allSatisfy({ $0.isNumber }) else {
                    errorMessage = store.language == .vi ? "Cần 4–6 chữ số" : "4–6 digits required"
                    return
                }
                HapticFeedback.selectionChanged()
                confirmPinInput = ""
                isConfirmingNewPIN = true
                return
            }
            guard pinInput == confirmPinInput else {
                confirmPinInput = ""
                errorMessage = store.language == .vi ? "Mã PIN xác nhận chưa khớp" : "PIN confirmation mismatch"
                return
            }
            if ParentalSecurityVault.savePIN(pinInput) {
                store.notifyParentalPINChanged()
                onUnlock()
            }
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
        case .themesSettings: return "slider.horizontal.3"
        }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .channels: return lang == .vi ? "Kênh" : "Channels"
        case .videos: return lang == .vi ? "Video" : "Videos"
        case .kidsTime: return lang == .vi ? "Bé" : "Kids"
        case .themesSettings: return lang == .vi ? "Cài đặt" : "Settings"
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
                // Native iOS Segmented Control (Clean, Familiar & Space-Efficient)
                Picker("", selection: $selectedSection) {
                    ForEach(ParentSectionTab.allCases) { tab in
                        let labelText: String = {
                            if tab == .videos && !store.pendingVideos.isEmpty {
                                return "\(tab.title(lang: store.language)) (\(store.pendingVideos.count))"
                            }
                            return tab.title(lang: store.language)
                        }()
                        Text(labelText).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(uiColor: .systemBackground))
                .overlay(Divider().opacity(0.45), alignment: .bottom)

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
                                ThemedLoadingIndicator(theme: store.festiveTheme, size: 22)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(accent)
                            }
                        }
                        .accessibilityLabel(store.language == .vi ? "Đồng bộ tất cả kênh" : "Sync All Channels")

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
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityLabel(store.language == .vi ? "Trạng thái đồng bộ gia đình" : "Family Sync Status")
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

private enum ParentChannelSheet: Identifiable {
    case reorder
    case playlistPicker(ManagedChannel)

    var id: String {
        switch self {
        case .reorder: return "reorder_channels"
        case .playlistPicker(let ch): return "playlist_\(ch.id)"
        }
    }
}

private struct ParentChannelsManagerView: View {
    @ObservedObject var store: KidsTubeStore

    @State private var liveQuery = ""
    @State private var liveResults: [YouTubeChannelSearchResult] = []
    @State private var isSearching = false
    @State private var searchError: String? = nil
    @State private var searchTask: Task<Void, Never>? = nil
    @State private var quickAddMode: ChannelModerationMode = .modeAAuto
    @State private var localFilter = ""
    @State private var showCuratedStrip = true
    @State private var activeChannelSheet: ParentChannelSheet? = nil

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
                // Section 1: Real-Time YouTube Channel Search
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
                            ThemedLoadingIndicator(theme: store.festiveTheme, size: 20)
                        } else if !liveQuery.isEmpty {
                            Button {
                                liveQuery = ""
                                liveResults = []
                                searchError = nil
                                searchTask?.cancel()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 36, height: 36)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(store.language == .vi ? "Xóa tìm kiếm kênh" : "Clear Channel Search")
                        }
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    // Compact 3-Mode Selector for Newly Added Channels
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
                                            .frame(width: 36, height: 36)
                                            .background(added ? Color.green.opacity(0.16) : accent)
                                            .clipShape(Circle())
                                            .frame(width: 44, height: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(TactileControlButtonStyle())
                                    .accessibilityLabel(added ? (store.language == .vi ? "Xóa kênh \(result.title)" : "Remove \(result.title)") : (store.language == .vi ? "Thêm kênh \(result.title)" : "Add \(result.title)"))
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

                // Section 2: Collapsible Curated Channels Strip
                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            showCuratedStrip.toggle()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "star.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrandPalette.softYellow)
                            Text(store.language == .vi ? "Gợi ý nhanh" : "Curated")
                                .font(.system(.footnote, design: .rounded).weight(.bold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Image(systemName: showCuratedStrip ? "chevron.up" : "chevron.down")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 4)
                    }
                    .buttonStyle(.plain)

                    if showCuratedStrip {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 9) {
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
                                            ChannelAvatarView(name: preset.name, colorHex: preset.avatarHex, avatarURLString: nil, size: 28)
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
                                                .font(.system(size: 17))
                                                .foregroundStyle(added ? .green : accent)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color(uiColor: .systemBackground))
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                // Section 3: Subscribed Channels Management
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "play.rectangle.on.rectangle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(accent)
                        Text("\(store.language == .vi ? "Kênh của bé" : "Channels") (\(store.channels.count))")
                            .font(.system(.footnote, design: .rounded).weight(.bold))
                            .foregroundStyle(.secondary)

                        Spacer()

                        if let firstCh = store.channels.first {
                            Button {
                                HapticFeedback.selectionChanged()
                                activeChannelSheet = .playlistPicker(firstCh)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "list.bullet.rectangle")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(store.language == .vi ? "Duyệt Playlist" : "Playlists")
                                        .font(.caption2.weight(.bold))
                                }
                                .padding(.horizontal, 10)
                                .frame(minHeight: 34)
                                .background(Color.purple.opacity(0.14))
                                .foregroundStyle(.purple)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                        }

                        if store.channels.count > 1 {
                            Button {
                                HapticFeedback.selectionChanged()
                                activeChannelSheet = .reorder
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.up.arrow.down")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(store.language == .vi ? "Sắp xếp" : "Order")
                                        .font(.caption2.weight(.bold))
                                }
                                .padding(.horizontal, 10)
                                .frame(minHeight: 34)
                                .background(BrandPalette.blue.opacity(0.14))
                                .foregroundStyle(BrandPalette.blue)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                        }

                        if hasNonDefaultChannels {
                            Button {
                                store.setAllChannelsToDefaultAutoMode()
                            } label: {
                                Text(store.language == .vi ? "Mặc định" : "Default")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .frame(minHeight: 34)
                                    .background(accent.opacity(0.14))
                                    .foregroundStyle(accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                        }
                    }
                    .padding(.horizontal, 4)

                    if store.channels.count > 5 {
                        HStack(spacing: 6) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                                .foregroundStyle(.secondary)
                            TextField(store.language == .vi ? "Lọc kênh đã đăng ký..." : "Filter channels...", text: $localFilter)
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

                        VStack(alignment: .leading, spacing: 9) {
                            // Row 1: Identity + Prominent Playlist Browser Button + Refresh + Safe Overflow Menu
                            HStack(spacing: 10) {
                                ChannelAvatarView(
                                    name: ch.name,
                                    colorHex: ch.avatarColorHex,
                                    avatarURLString: ch.avatarURL,
                                    size: 42
                                )

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 5) {
                                        Text(ch.name)
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                                            .lineLimit(1)
                                        if ch.status == .locked {
                                            Image(systemName: "lock.fill")
                                                .font(.caption2)
                                                .foregroundStyle(BrandPalette.red)
                                        }
                                    }

                                    HStack(spacing: 6) {
                                        Label("\(videoCount)", systemImage: ch.isRestrictedToPlaylists ? "list.bullet.rectangle" : "play.rectangle.fill")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(ch.isRestrictedToPlaylists ? Color.purple : Color.secondary)

                                        if ch.isRestrictedToPlaylists {
                                            Text(store.language == .vi ? "Chỉ Playlist" : "Playlist Only")
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.purple.opacity(0.14))
                                                .foregroundStyle(.purple)
                                                .clipShape(Capsule())
                                        }
                                    }
                                }

                                Spacer(minLength: 4)

                                // Prominent Playlist Picker Pill
                                Button {
                                    HapticFeedback.selectionChanged()
                                    activeChannelSheet = .playlistPicker(ch)
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "list.bullet.rectangle")
                                            .font(.system(size: 11, weight: .bold))
                                        Text(ch.playlists.isEmpty ? "Playlist" : "\(ch.playlists.count)")
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(Color.purple.opacity(0.14))
                                    .foregroundStyle(.purple)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                iconCircleBtn("arrow.clockwise", tint: BrandPalette.blue, accessibilityLabel: store.language == .vi ? "Đồng bộ kênh \(ch.name)" : "Sync channel \(ch.name)") {
                                    store.syncSingleChannel(ch)
                                }

                                // Overflow Menu prevents accidental Lock/Delete taps
                                Menu {
                                    Button {
                                        activeChannelSheet = .playlistPicker(ch)
                                    } label: {
                                        Label(store.language == .vi ? "Duyệt & Chọn Playlist" : "Browse Playlists", systemImage: "list.bullet.rectangle")
                                    }
                                    Button {
                                        store.setChannelStatus(ch, status: ch.status == .locked ? .approved : .locked)
                                    } label: {
                                        Label(
                                            ch.status == .locked
                                                ? (store.language == .vi ? "Mở khóa kênh" : "Unlock Channel")
                                                : (store.language == .vi ? "Tạm khóa kênh" : "Lock Channel"),
                                            systemImage: ch.status == .locked ? "lock.open.fill" : "lock.fill"
                                        )
                                    }
                                    Divider()
                                    Button(role: .destructive) {
                                        store.removeChannel(ch)
                                    } label: {
                                        Label(store.language == .vi ? "Xóa kênh" : "Remove Channel", systemImage: "trash.fill")
                                    }
                                } label: {
                                    Image(systemName: "ellipsis")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 34, height: 34)
                                        .background(Color(uiColor: .secondarySystemFill))
                                        .clipShape(Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel(store.language == .vi ? "Tùy chọn kênh \(ch.name)" : "Channel Options")
                            }

                            // Row 2: Category Picker + Display Mode Menu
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
                                                ? (store.language == .vi ? "Chỉ Playlist (\(ch.playlists.count))" : "Playlists (\(ch.playlists.count))")
                                                : ch.moderationMode.shortTag(lang: store.language)
                                        )
                                        Image(systemName: "chevron.down").font(.system(size: 9))
                                    }
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(ch.isRestrictedToPlaylists ? Color.purple.opacity(0.14) : Color(uiColor: .secondarySystemFill))
                                    .foregroundStyle(ch.isRestrictedToPlaylists ? Color.purple : Color.primary)
                                    .clipShape(Capsule())
                                }

                                Spacer()
                            }

                            // Active Playlist Chips (removable directly)
                            if !ch.playlists.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(ch.playlists) { pl in
                                            HStack(spacing: 5) {
                                                Image(systemName: "list.bullet.rectangle")
                                                    .font(.system(size: 9, weight: .bold))
                                                Text("\(pl.title) (\(pl.videoIDs.count))")
                                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                                    .lineLimit(1)
                                                Button {
                                                    store.removePlaylist(pl.id, from: ch)
                                                } label: {
                                                    Image(systemName: "xmark.circle.fill")
                                                        .font(.system(size: 13))
                                                        .foregroundStyle(.secondary)
                                                        .frame(minWidth: 28, minHeight: 28)
                                                        .contentShape(Rectangle())
                                                }
                                                .buttonStyle(TactileControlButtonStyle())
                                                .accessibilityLabel(store.language == .vi ? "Gỡ playlist \(pl.title)" : "Remove playlist \(pl.title)")
                                            }
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 4)
                                            .background(Color.purple.opacity(0.10))
                                            .foregroundStyle(.purple)
                                            .clipShape(Capsule())
                                        }
                                    }
                                }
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
        .onAppear {
            quickAddMode = .modeAAuto
            if store.channels.count >= 4 {
                showCuratedStrip = false
            }
        }
        .onDisappear {
            searchTask?.cancel()
        }
        .sheet(item: $activeChannelSheet) { sheet in
            switch sheet {
            case .reorder:
                ChannelReorderSheet(store: store)
            case .playlistPicker(let targetCh):
                ChannelPlaylistPickerSheet(store: store, initialChannel: targetCh)
            }
        }
    }

    private func modeChip(_ mode: ChannelModerationMode, icon: String, label: String) -> some View {
        let active = quickAddMode == mode
        return Button {
            HapticFeedback.selectionChanged()
            quickAddMode = mode
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(label)
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(active ? accent.opacity(0.16) : Color(uiColor: .secondarySystemGroupedBackground))
            .foregroundStyle(active ? accent : Color.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileControlButtonStyle())
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func iconCircleBtn(_ icon: String, tint: Color, accessibilityLabel: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.12))
                .clipShape(Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactileControlButtonStyle())
        .accessibilityLabel(accessibilityLabel)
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

// MARK: - Unified Subscribed-Channel Playlist Browser Sheet (Switch Channels + Tap to Check/Uncheck Playlists)

private struct ChannelPlaylistPickerSheet: View {
    @ObservedObject var store: KidsTubeStore
    let initialChannel: ManagedChannel
    @Environment(\.dismiss) private var dismiss

    @State private var activeChannelId: String = ""
    @State private var activeMode: Int = 0 // 0 = Browse Channel Playlists, 1 = Manual Link
    @State private var playlistsByChannel: [String: [YouTubeChannelPlaylistSummary]] = [:]
    @State private var isLoadingPlaylists = false
    @State private var playlistLoadTask: Task<Void, Never>? = nil
    @State private var loadError: String? = nil
    @State private var filterText = ""
    @State private var checkedIDs = Set<String>()
    @State private var isSavingSelection = false

    // Manual link tab state
    @State private var manualKind: Int = 1 // 0 = 1 Video, 1 = Playlist
    @State private var manualInput = ""
    @State private var manualTitle = ""
    @State private var isAddingManual = false

    private var accent: Color { store.festiveTheme.accentColor }

    private var liveChannel: ManagedChannel {
        store.channels.first(where: { $0.id == activeChannelId }) ?? initialChannel
    }

    private var channelPlaylists: [YouTubeChannelPlaylistSummary] {
        playlistsByChannel[liveChannel.id] ?? []
    }

    private var savedPlaylistIDSet: Set<String> {
        Set(liveChannel.playlists.map { $0.id })
    }

    private var filteredChannelPlaylists: [YouTubeChannelPlaylistSummary] {
        let q = filterText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return channelPlaylists }
        return channelPlaylists.filter { $0.title.lowercased().contains(q) }
    }

    private var newlyCheckedSummaries: [YouTubeChannelPlaylistSummary] {
        channelPlaylists.filter { checkedIDs.contains($0.id) && !savedPlaylistIDSet.contains($0.id) }
    }

    private var uncheckedSavedIDs: Set<String> {
        let visibleIDs = Set(channelPlaylists.map { $0.id })
        return savedPlaylistIDSet.intersection(visibleIDs).subtracting(checkedIDs)
    }

    private var hasPendingChanges: Bool {
        !newlyCheckedSummaries.isEmpty || !uncheckedSavedIDs.isEmpty
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Top Bar: Subscribed Channels Switcher + Mode Tabs
                VStack(spacing: 10) {
                    if store.channels.count > 1 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(store.channels) { ch in
                                    let isCurrent = ch.id == liveChannel.id
                                    Button {
                                        guard !isCurrent else { return }
                                        HapticFeedback.selectionChanged()
                                        switchToChannel(ch)
                                    } label: {
                                        HStack(spacing: 6) {
                                            ChannelAvatarView(
                                                name: ch.name,
                                                colorHex: ch.avatarColorHex,
                                                avatarURLString: ch.avatarURL,
                                                size: 24
                                            )
                                            Text(ch.name)
                                                .font(.system(.caption2, design: .rounded).weight(.bold))
                                                .lineLimit(1)
                                            if !ch.playlists.isEmpty {
                                                Text("\(ch.playlists.count)")
                                                    .font(.system(size: 9, weight: .black, design: .rounded))
                                                    .padding(.horizontal, 5)
                                                    .padding(.vertical, 1)
                                                    .background(isCurrent ? Color.white.opacity(0.26) : Color.purple.opacity(0.16))
                                                    .clipShape(Capsule())
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(isCurrent ? Color.purple : Color(uiColor: .secondarySystemGroupedBackground))
                                        .foregroundStyle(isCurrent ? Color.white : Color.primary)
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        ChannelAvatarView(
                            name: liveChannel.name,
                            colorHex: liveChannel.avatarColorHex,
                            avatarURLString: liveChannel.avatarURL,
                            size: 36
                        )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(liveChannel.name)
                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                .lineLimit(1)
                            Text(
                                liveChannel.isRestrictedToPlaylists
                                    ? (store.language == .vi ? "Chỉ xem Playlist (\(liveChannel.playlists.count)) • \(store.visibleVideoCount(for: liveChannel)) video" : "Playlists (\(liveChannel.playlists.count)) • \(store.visibleVideoCount(for: liveChannel)) videos")
                                    : (store.language == .vi ? "Đang hiện tất cả video • \(store.visibleVideoCount(for: liveChannel)) video" : "All channel videos • \(store.visibleVideoCount(for: liveChannel))")
                            )
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(liveChannel.isRestrictedToPlaylists ? Color.purple : Color.secondary)
                        }

                        Spacer(minLength: 4)

                        if activeMode == 0 {
                            Button {
                                triggerPlaylistLoad(forceRefresh: true)
                            } label: {
                                Group {
                                    if isLoadingPlaylists {
                                        ThemedLoadingIndicator(theme: store.festiveTheme, size: 20)
                                    } else {
                                        Image(systemName: "arrow.clockwise")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(.purple)
                                    }
                                }
                                .frame(width: 34, height: 34)
                                .background(Color.purple.opacity(0.12))
                                .clipShape(Circle())
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .disabled(isLoadingPlaylists)
                            .accessibilityLabel(store.language == .vi ? "Tải lại danh sách Playlist" : "Refresh Playlists")
                        }
                    }

                    // 2-Segment Mode Switcher
                    HStack(spacing: 8) {
                        modePill(
                            title: store.language == .vi ? "Duyệt Playlist kênh" : "Channel Playlists",
                            icon: "list.bullet.rectangle",
                            selected: activeMode == 0
                        ) {
                            withAnimation(.easeInOut(duration: 0.16)) { activeMode = 0 }
                        }
                        modePill(
                            title: store.language == .vi ? "Dán link thủ công" : "Paste Link",
                            icon: "link",
                            selected: activeMode == 1
                        ) {
                            withAnimation(.easeInOut(duration: 0.16)) { activeMode = 1 }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(uiColor: .systemBackground))
                .overlay(Divider().opacity(0.35), alignment: .bottom)

                if activeMode == 0 {
                    browseChannelPlaylistsBody
                } else {
                    manualLinkBody
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(store.language == .vi ? "Duyệt Playlist theo kênh" : "Channel Playlists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text(store.language == .vi ? "Xong" : "Done")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
        .onAppear {
            if activeChannelId.isEmpty {
                activeChannelId = initialChannel.id
                checkedIDs = Set(liveChannel.playlists.map { $0.id })
            }
        }
        .task {
            if activeChannelId.isEmpty {
                activeChannelId = initialChannel.id
                checkedIDs = Set(liveChannel.playlists.map { $0.id })
            }
            await loadChannelPlaylists(forceRefresh: false)
        }
        .onDisappear {
            playlistLoadTask?.cancel()
        }
    }

    private var browseChannelPlaylistsBody: some View {
        VStack(spacing: 0) {
            if !channelPlaylists.isEmpty {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField(store.language == .vi ? "Tìm playlist..." : "Filter playlists...", text: $filterText)
                            .font(.caption)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                        if !filterText.isEmpty {
                            Button { filterText = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 36, height: 36)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(store.language == .vi ? "Xóa lọc playlist" : "Clear Playlist Filter")
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(Capsule())

                    let allVisibleChecked = !filteredChannelPlaylists.isEmpty && filteredChannelPlaylists.allSatisfy { checkedIDs.contains($0.id) }
                    Button {
                        HapticFeedback.selectionChanged()
                        if allVisibleChecked {
                            for pl in filteredChannelPlaylists { checkedIDs.remove(pl.id) }
                        } else {
                            for pl in filteredChannelPlaylists { checkedIDs.insert(pl.id) }
                        }
                    } label: {
                        Text(
                            allVisibleChecked
                                ? (store.language == .vi ? "Bỏ hết" : "Clear")
                                : (store.language == .vi ? "Chọn hết" : "All")
                        )
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.purple.opacity(0.14))
                        .foregroundStyle(.purple)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 6)
            }

            if isLoadingPlaylists && channelPlaylists.isEmpty {
                VStack(spacing: 12) {
                    ThemedLoadingIndicator(theme: store.festiveTheme, size: 34)
                    Text(store.language == .vi ? "Đang quét danh sách Playlist của \(liveChannel.name)..." : "Loading channel playlists...")
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else if let err = loadError, channelPlaylists.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(.orange)
                    Text(err)
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 10) {
                        Button {
                            triggerPlaylistLoad(forceRefresh: true)
                        } label: {
                            Label(store.language == .vi ? "Thử lại" : "Retry", systemImage: "arrow.clockwise")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 16)
                                .frame(minHeight: 42)
                                .background(Color.purple)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())

                        Button {
                            withAnimation { activeMode = 1 }
                        } label: {
                            Label(store.language == .vi ? "Dán link" : "Paste Link", systemImage: "link")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 16)
                                .frame(minHeight: 42)
                                .background(Color(uiColor: .systemBackground))
                                .foregroundStyle(.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else if filteredChannelPlaylists.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "list.bullet.rectangle")
                        .font(.system(size: 38))
                        .foregroundStyle(.purple.opacity(0.5))
                    Text(
                        channelPlaylists.isEmpty
                            ? (store.language == .vi ? "Kênh \(liveChannel.name) chưa có Playlist công khai trên YouTube." : "No public playlists found.")
                            : (store.language == .vi ? "Không tìm thấy Playlist khớp từ khóa." : "No matching playlists.")
                    )
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                    if channelPlaylists.isEmpty {
                        Button {
                            withAnimation { activeMode = 1 }
                        } label: {
                            Label(store.language == .vi ? "Dán link Playlist / Video thủ công" : "Paste Playlist / Video URL", systemImage: "link")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 18)
                                .frame(minHeight: 42)
                                .background(Color.purple)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 9) {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(.purple)
                            Text(
                                store.language == .vi
                                    ? "Bấm để chọn hoặc bỏ chọn Playlist — bấm Lưu lựa chọn để áp dụng ngay cho kênh \(liveChannel.name)."
                                    : "Tap playlists to check or uncheck, then tap Save to apply."
                            )
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 2)

                        ForEach(filteredChannelPlaylists) { pl in
                            let isChecked = checkedIDs.contains(pl.id)
                            let isSaved = savedPlaylistIDSet.contains(pl.id)

                            Button {
                                HapticFeedback.selectionChanged()
                                if isChecked {
                                    checkedIDs.remove(pl.id)
                                } else {
                                    checkedIDs.insert(pl.id)
                                }
                            } label: {
                                HStack(spacing: 11) {
                                    Color(uiColor: .secondarySystemFill)
                                        .frame(width: 96, height: 54)
                                        .overlay(
                                            SafeThumbnailView(
                                                url: pl.thumbnailURL,
                                                fallbackIcon: "list.bullet.rectangle",
                                                maxPixelSize: 360
                                            )
                                        )
                                        .clipped()
                                        .overlay(
                                            Group {
                                                if !pl.videoCountText.isEmpty {
                                                    HStack(spacing: 3) {
                                                        Image(systemName: "list.bullet.rectangle")
                                                            .font(.system(size: 8, weight: .bold))
                                                        Text(pl.videoCountText)
                                                            .font(.system(size: 9, weight: .bold, design: .rounded))
                                                    }
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(Color.black.opacity(0.76))
                                                    .foregroundStyle(.white)
                                                    .clipShape(Capsule())
                                                    .padding(4)
                                                }
                                            },
                                            alignment: .bottomTrailing
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(pl.title)
                                            .font(.system(.caption, design: .rounded).weight(.bold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        if isSaved && isChecked {
                                            Text(store.language == .vi ? "Đang bật trên kênh" : "Active on channel")
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .foregroundStyle(.green)
                                        } else if isSaved && !isChecked {
                                            Text(store.language == .vi ? "Sẽ gỡ khi lưu" : "Will remove on save")
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .foregroundStyle(BrandPalette.red)
                                        } else if isChecked {
                                            Text(store.language == .vi ? "Sẽ thêm khi lưu" : "Will add on save")
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                                .foregroundStyle(.purple)
                                        } else if !pl.videoCountText.isEmpty {
                                            Text(pl.videoCountText)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }

                                    Spacer(minLength: 4)

                                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 22, weight: .semibold))
                                        .foregroundStyle(isChecked ? (isSaved ? Color.green : Color.purple) : Color.secondary.opacity(0.45))
                                }
                                .padding(9)
                                .background(Color(uiColor: .systemBackground))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(isChecked ? (isSaved ? Color.green.opacity(0.7) : Color.purple) : Color.clear, lineWidth: 1.6)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 6)
                    .padding(.bottom, hasPendingChanges ? 84 : 20)
                }
            }

            if hasPendingChanges {
                VStack(spacing: 0) {
                    Divider()
                    Button {
                        saveCheckedSelection()
                    } label: {
                        HStack(spacing: 8) {
                            if isSavingSelection {
                                ThemedLoadingIndicator(theme: store.festiveTheme, size: 18)
                                Text(store.language == .vi ? "Đang tải & cập nhật Playlist..." : "Updating playlists...")
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                Text(saveButtonTitle)
                            }
                        }
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.purple)
                        .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(isSavingSelection)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .systemBackground))
                }
            }
        }
    }

    private var saveButtonTitle: String {
        let addCnt = newlyCheckedSummaries.count
        let remCnt = uncheckedSavedIDs.count
        if store.language == .vi {
            if addCnt > 0 && remCnt > 0 {
                return "Lưu lựa chọn (+\(addCnt), -\(remCnt) Playlist)"
            } else if addCnt > 0 {
                return "Thêm \(addCnt) Playlist đã chọn"
            } else {
                return "Gỡ \(remCnt) Playlist đã bỏ chọn"
            }
        } else {
            if addCnt > 0 && remCnt > 0 {
                return "Save Changes (+\(addCnt), -\(remCnt))"
            } else if addCnt > 0 {
                return "Add \(addCnt) Selected Playlist(s)"
            } else {
                return "Remove \(remCnt) Playlist(s)"
            }
        }
    }

    private var manualLinkBody: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        modePill(
                            title: store.language == .vi ? "Dán Playlist" : "Playlist URL",
                            icon: "list.bullet.rectangle",
                            selected: manualKind == 1
                        ) { manualKind = 1 }
                        modePill(
                            title: store.language == .vi ? "Dán 1 Video" : "1 Video URL",
                            icon: "play.rectangle.fill",
                            selected: manualKind == 0
                        ) { manualKind = 0 }
                    }

                    TextField(
                        manualKind == 1
                            ? (store.language == .vi ? "Link hoặc ID Playlist YouTube (list=PL...)" : "Playlist URL or ID (PL...)")
                            : (store.language == .vi ? "Link hoặc ID Video YouTube (11 ký tự)" : "Video URL or ID"),
                        text: $manualInput
                    )
                    .font(.subheadline)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .padding(11)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    TextField(
                        manualKind == 1
                            ? (store.language == .vi ? "Tên Playlist (tùy chọn)" : "Playlist title (optional)")
                            : (store.language == .vi ? "Tiêu đề Video (tùy chọn)" : "Video title (optional)"),
                        text: $manualTitle
                    )
                    .font(.subheadline)
                    .padding(11)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Button {
                        submitManualLink()
                    } label: {
                        HStack(spacing: 6) {
                            if isAddingManual {
                                ThemedLoadingIndicator(theme: store.festiveTheme, size: 18)
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                            }
                            Text(
                                manualKind == 1
                                    ? (store.language == .vi ? "Tải & Thêm Playlist" : "Fetch & Add Playlist")
                                    : (store.language == .vi ? "Thêm Video vào kênh" : "Add Video")
                            )
                        }
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(manualKind == 1 ? Color.purple : accent)
                        .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(isAddingManual || manualInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(14)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .padding(14)
        }
    }

    private func modePill(title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(selected ? Color.purple : Color(uiColor: .secondarySystemGroupedBackground))
            .foregroundStyle(selected ? Color.white : Color.primary)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileControlButtonStyle())
    }

    private func switchToChannel(_ ch: ManagedChannel) {
        activeChannelId = ch.id
        filterText = ""
        loadError = nil
        checkedIDs = Set(ch.playlists.map { $0.id })
        triggerPlaylistLoad(forceRefresh: false)
    }

    private func triggerPlaylistLoad(forceRefresh: Bool) {
        playlistLoadTask?.cancel()
        playlistLoadTask = Task {
            await loadChannelPlaylists(forceRefresh: forceRefresh)
        }
    }

    private func loadChannelPlaylists(forceRefresh: Bool) async {
        let target = liveChannel
        if !forceRefresh, let cached = playlistsByChannel[target.id], !cached.isEmpty {
            isLoadingPlaylists = false
            return
        }
        isLoadingPlaylists = true
        loadError = nil
        do {
            let list = try await YouTubeSyncService.fetchChannelPlaylists(for: target, limit: 60)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self.playlistsByChannel[target.id] = list
                guard self.activeChannelId == target.id else { return }
                self.checkedIDs = Set(self.liveChannel.playlists.map { $0.id })
                self.isLoadingPlaylists = false
            }
        } catch {
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard self.activeChannelId == target.id else { return }
                self.loadError = error.localizedDescription
                self.isLoadingPlaylists = false
            }
        }
    }

    private func saveCheckedSelection() {
        let addList = newlyCheckedSummaries
        let remSet = uncheckedSavedIDs
        let chId = liveChannel.id
        Task {
            isSavingSelection = true
            _ = await store.applyPlaylistSelection(addSummaries: addList, removeIDs: remSet, for: chId)
            await MainActor.run {
                isSavingSelection = false
                checkedIDs = Set(liveChannel.playlists.map { $0.id })
            }
        }
    }

    private func submitManualLink() {
        let input = manualInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = manualTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }

        if manualKind == 0 {
            store.addManualVideo(urlOrId: input, title: title, category: nil, channelId: liveChannel.id)
            manualInput = ""
            manualTitle = ""
        } else {
            Task {
                isAddingManual = true
                let ok = await store.addManualPlaylist(urlOrId: input, customTitle: title, channelId: liveChannel.id)
                await MainActor.run {
                    isAddingManual = false
                    if ok {
                        manualInput = ""
                        manualTitle = ""
                        checkedIDs = Set(liveChannel.playlists.map { $0.id })
                        withAnimation { activeMode = 0 }
                    }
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
                                .foregroundStyle(index == 0 ? Color.white : Color.secondary)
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
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(index == 0 ? Color.secondary.opacity(0.35) : Color.primary)
                                        .frame(width: 32, height: 32)
                                        .background(Color(uiColor: .secondarySystemFill))
                                        .clipShape(Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .disabled(index == 0)
                                .accessibilityLabel(store.language == .vi ? "Đưa lên trên" : "Move Up")

                                Button {
                                    HapticFeedback.selectionChanged()
                                    withAnimation { store.moveChannel(ch, by: 1) }
                                } label: {
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(index == store.channels.count - 1 ? Color.secondary.opacity(0.35) : Color.primary)
                                        .frame(width: 32, height: 32)
                                        .background(Color(uiColor: .secondarySystemFill))
                                        .clipShape(Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .disabled(index == store.channels.count - 1)
                                .accessibilityLabel(store.language == .vi ? "Đưa xuống dưới" : "Move Down")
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
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(title)
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .foregroundStyle(.primary)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileControlButtonStyle())
    }
}

// MARK: - Tab 2: Modern Visual Video & Shorts Moderation (Paginated for 60fps Smoothness)

private struct ParentVideosManagerView: View {
    @ObservedObject var store: KidsTubeStore
    @State private var statusFilter: VideoApprovalStatus = .approved
    @State private var filterChannelId: String? = nil
    @State private var videoSearchQuery: String = ""
    @State private var displayLimit: Int = 45
    @State private var showManualAdd = false
    @State private var manualAddType: Int = 1 // 0 = 1 Video, 1 = Playlist
    @State private var manualVideoInput = ""
    @State private var manualVideoTitle = ""
    @State private var manualVideoChannelId = ""
    @State private var isAddingPlaylist = false
    @State private var videoTabPickerChannel: ManagedChannel? = nil

    private var accent: Color { store.festiveTheme.accentColor }

    private var selectedManualChannel: ManagedChannel? {
        store.channels.first(where: { $0.id == manualVideoChannelId }) ?? store.channels.first
    }

    private var filteredVideos: [ManagedVideo] {
        let selectedCh = filterChannelId.flatMap { cid in store.channels.first(where: { $0.id == cid }) }
        let q = videoSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.videos.filter { vid in
            guard vid.status == statusFilter else { return false }
            if let ch = selectedCh {
                if ch.isRestrictedToPlaylists && statusFilter == .approved {
                    if !store.videoMatchesChannelForKids(vid, channel: ch) { return false }
                } else if vid.channelId != ch.id {
                    return false
                }
            }
            if !q.isEmpty {
                return vid.title.lowercased().contains(q) || vid.channelName.lowercased().contains(q)
            }
            return true
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                // 0. Quick Video Search Bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.secondary)
                    TextField(
                        store.language == .vi ? "Tìm nhanh video theo tiêu đề hoặc kênh..." : "Search videos by title or channel...",
                        text: $videoSearchQuery
                    )
                    .font(.system(.subheadline, design: .rounded))
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .onChange(of: videoSearchQuery) { _ in
                        displayLimit = 45
                    }
                    if !videoSearchQuery.isEmpty {
                        Button { videoSearchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(width: 36, height: 36)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityLabel(store.language == .vi ? "Xóa tìm kiếm video" : "Clear Video Search")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                // 1. Horizontal Channel Filter Strip
                if !store.channels.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            Button {
                                filterChannelId = nil
                                displayLimit = 45
                            } label: {
                                Text(store.language == .vi ? "Tất cả kênh" : "All Channels")
                                    .font(.system(.caption2, design: .rounded).weight(.bold))
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 34)
                                    .background(filterChannelId == nil ? accent : Color(uiColor: .systemBackground))
                                    .foregroundStyle(filterChannelId == nil ? Color.white : Color.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())

                            ForEach(store.channels) { ch in
                                let active = filterChannelId == ch.id
                                Button {
                                    filterChannelId = active ? nil : ch.id
                                    manualVideoChannelId = ch.id
                                    displayLimit = 45
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(ch.name).lineLimit(1)
                                        Text("(\(store.visibleVideoCount(for: ch)))").opacity(0.8)
                                    }
                                    .font(.system(.caption2, design: .rounded).weight(.bold))
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 34)
                                    .background(active ? accent : Color(uiColor: .systemBackground))
                                    .foregroundStyle(active ? Color.white : Color.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                            }
                        }
                    }
                }

                // 2. Status Filter Pills
                HStack(spacing: 8) {
                    let approvedCnt = store.approvedStatusCount
                    let blockedCnt = store.blockedStatusCount
                    statusPill(.pending, label: "\(store.language == .vi ? "Chờ" : "Queue") (\(store.pendingVideos.count))")
                    statusPill(.approved, label: "\(store.language == .vi ? "Duyệt" : "OK") (\(approvedCnt))")
                    statusPill(.blocked, label: "\(store.language == .vi ? "Chặn" : "Block") (\(blockedCnt))")
                }

                // 3. Compact Action Toolbar (Shorts Pill + Auto-Tag + Approve All + Add)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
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
                            .padding(.horizontal, 13)
                            .frame(minHeight: 38)
                            .background(accent)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())

                        Button {
                            HapticFeedback.selectionChanged()
                            store.setAllowShorts(!store.allowShorts)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "bolt.fill")
                                Text("Shorts: \(store.allowShorts ? (store.language == .vi ? "Bật" : "On") : (store.language == .vi ? "Ẩn" : "Off"))")
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 13)
                            .frame(minHeight: 38)
                            .background(store.allowShorts ? Color.green.opacity(0.16) : Color(uiColor: .systemBackground))
                            .foregroundStyle(store.allowShorts ? Color.green : Color.secondary)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())

                        Button {
                            store.recategorizeAllVideos()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "tag.fill")
                                Text(store.language == .vi ? "Phân loại" : "Auto-Tag")
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 13)
                            .frame(minHeight: 38)
                            .background(Color(uiColor: .systemBackground))
                            .foregroundStyle(accent)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())

                        if !store.pendingVideos.isEmpty {
                            Button {
                                store.approveAllPendingVideos()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text(store.language == .vi ? "Duyệt hết" : "All")
                                }
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 13)
                                .frame(minHeight: 38)
                                .background(Color.green.opacity(0.15))
                                .foregroundStyle(.green)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                        }
                    }
                }

                // 4. Expandable Manual Video / Playlist Card
                if showManualAdd {
                    VStack(spacing: 10) {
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

                        HStack(spacing: 8) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) { manualAddType = 1 }
                            } label: {
                                Label(store.language == .vi ? "Bằng Playlist" : "By Playlist", systemImage: "list.bullet.rectangle")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(manualAddType == 1 ? Color.purple : Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(manualAddType == 1 ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) { manualAddType = 0 }
                            } label: {
                                Label(store.language == .vi ? "1 Video" : "1 Video", systemImage: "play.rectangle.fill")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(manualAddType == 0 ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(manualAddType == 0 ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }

                        if manualAddType == 1, let selCh = selectedManualChannel {
                            Button {
                                HapticFeedback.selectionChanged()
                                videoTabPickerChannel = selCh
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "rectangle.stack.fill")
                                        .font(.caption.weight(.bold))
                                    Text(
                                        store.language == .vi
                                            ? "Duyệt & chọn trực tiếp Playlist của \(selCh.name)"
                                            : "Browse Playlists in \(selCh.name)"
                                    )
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.bold))
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(Color.purple.opacity(0.14))
                                .foregroundStyle(.purple)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }

                        TextField(
                            manualAddType == 1
                                ? (store.language == .vi ? "Hoặc dán link / ID Playlist (list=PL...)" : "Or paste Playlist URL / ID")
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
                                ? (store.language == .vi ? "Tên Playlist (tùy chọn)" : "Playlist name (optional)")
                                : (store.language == .vi ? "Tiêu đề video (tùy chọn)" : "Title (optional)"),
                            text: $manualVideoTitle
                        )
                        .padding(10)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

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
                                        ThemedLoadingIndicator(theme: store.festiveTheme, size: 18)
                                    } else {
                                        Image(systemName: "checkmark")
                                    }
                                    Text(
                                        manualAddType == 1
                                            ? (store.language == .vi ? "Tải & Thêm Playlist" : "Fetch & Add")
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

                // 5. Paginated Video List Cards (Smooth 60fps on Large Libraries)
                let allFiltered = filteredVideos
                if allFiltered.isEmpty {
                    let hasFilter = !videoSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || filterChannelId != nil
                    VStack(spacing: 12) {
                        Image(systemName: hasFilter ? "magnifyingglass" : "film.stack")
                            .font(.system(size: 36, weight: .semibold))
                            .foregroundStyle(accent.opacity(0.70))
                        Text(
                            hasFilter
                                ? (store.language == .vi ? "Không tìm thấy video phù hợp" : "No matching videos")
                                : (statusFilter == .pending
                                   ? (store.language == .vi ? "Không có video chờ duyệt" : "No pending videos")
                                   : (statusFilter == .blocked
                                      ? (store.language == .vi ? "Chưa chặn video nào" : "No blocked videos")
                                      : (store.language == .vi ? "Chưa có video đã duyệt" : "No approved videos yet")))
                        )
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.secondary)

                        if hasFilter {
                            Button {
                                HapticFeedback.selectionChanged()
                                videoSearchQuery = ""
                                filterChannelId = nil
                                displayLimit = 45
                            } label: {
                                Text(store.language == .vi ? "Xóa bộ lọc" : "Clear Filters")
                                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 44)
                                    .background(accent)
                                    .foregroundStyle(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(allFiltered.prefix(displayLimit)) { vid in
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
                                                    .padding(4)
                                                    .background(accent)
                                                    .foregroundStyle(.white)
                                                    .clipShape(Circle())
                                                    .padding(4)
                                            }
                                        },
                                        alignment: .topTrailing
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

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
                                            Image(systemName: vid.primaryCategory.iconName)
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(vid.primaryCategory.accentColor)
                                                .padding(4)
                                                .background(vid.primaryCategory.accentColor.opacity(0.14))
                                                .clipShape(Circle())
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
                                                .foregroundStyle(.white)
                                                .frame(width: 34, height: 34)
                                                .background(Color.green)
                                                .clipShape(Circle())
                                                .frame(width: 44, height: 44)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(TactileControlButtonStyle())
                                        .accessibilityLabel(store.language == .vi ? "Duyệt video" : "Approve Video")
                                    }
                                    if vid.status != .blocked {
                                        Button {
                                            store.setVideoStatus(vid, status: .blocked)
                                        } label: {
                                            Image(systemName: "hand.raised.fill")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(BrandPalette.red)
                                                .frame(width: 34, height: 34)
                                                .background(BrandPalette.red.opacity(0.12))
                                                .clipShape(Circle())
                                                .frame(width: 44, height: 44)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(TactileControlButtonStyle())
                                        .accessibilityLabel(store.language == .vi ? "Chặn video" : "Block Video")
                                    }
                                }
                            }
                            .padding(9)
                            .background(Color(uiColor: .systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }

                        if allFiltered.count > displayLimit {
                            Button {
                                withAnimation { displayLimit += 50 }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "chevron.down.circle.fill")
                                    Text(
                                        store.language == .vi
                                            ? "Xem thêm (\(allFiltered.count - displayLimit) video còn lại)"
                                            : "Load More (\(allFiltered.count - displayLimit) remaining)"
                                    )
                                }
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color(uiColor: .systemBackground))
                                .foregroundStyle(accent)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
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
        .sheet(item: $videoTabPickerChannel) { ch in
            ChannelPlaylistPickerSheet(store: store, initialChannel: ch)
        }
    }

    private func statusPill(_ status: VideoApprovalStatus, label: String) -> some View {
        let active = statusFilter == status
        return Button {
            statusFilter = status
            displayLimit = 45
        } label: {
            Text(label)
                .font(.system(.caption, design: .rounded).weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(active ? accent : Color(uiColor: .systemBackground))
                .foregroundStyle(active ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
    @State private var editingChildProfile: ChildProfile? = nil

    private var accent: Color { store.festiveTheme.accentColor }

    private var usedRatio: Double {
        let limit = Double(max(5, store.activeChild.dailyLimitMinutes) * 60)
        return min(1.0, Double(store.activeChild.watchedSecondsToday) / limit)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                // 1. Visual Child Selector Strip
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
                                        .foregroundStyle(selected ? accent : Color.primary)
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

                if showAddChild {
                    VStack(spacing: 10) {
                        TextField(store.language == .vi ? "Tên bé (VD: Bé Bắp)" : "Child nickname", text: $newChildName)
                            .padding(10)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(Array(ChildProfile.avatarOptions.enumerated()), id: \.offset) { idx, opt in
                                    Button {
                                        HapticFeedback.selectionChanged()
                                        newChildAvatarIdx = idx
                                    } label: {
                                        ChildAvatarPreview(symbol: opt.symbol, colorHex: opt.hex, size: 42)
                                            .overlay(
                                                Circle()
                                                    .stroke(newChildAvatarIdx == idx ? accent : Color.clear, lineWidth: 2.6)
                                                    .padding(-2)
                                            )
                                    }
                                    .buttonStyle(TactileControlButtonStyle())
                                }
                            }
                            .padding(.vertical, 3)
                            .padding(.horizontal, 2)
                        }

                        HStack(spacing: 8) {
                            ForEach(["3-5", "6-8", "9-12"], id: \.self) { band in
                                Button {
                                    newChildAge = band
                                } label: {
                                    Text(band)
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 36)
                                        .background(newChildAge == band ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                        .foregroundStyle(newChildAge == band ? Color.white : Color.primary)
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                            }

                            Spacer()

                            Button {
                                let opt = ChildProfile.avatarOptions[newChildAvatarIdx % ChildProfile.avatarOptions.count]
                                store.addChildProfile(nickname: newChildName, avatarSymbol: opt.symbol, avatarHex: opt.hex, ageBand: newChildAge, dailyLimitMinutes: 45)
                                newChildName = ""
                                showAddChild = false
                            } label: {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .black))
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(accent)
                                    .clipShape(Circle())
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .disabled(newChildName.trimmingCharacters(in: .whitespaces).isEmpty)
                            .accessibilityLabel(store.language == .vi ? "Tạo hồ sơ bé" : "Create Child Profile")
                        }
                    }
                    .padding(12)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                // 2. Screen Time Stats & Limit Controls
                VStack(spacing: 14) {
                    // Active Child Profile Row + Edit Avatar/Name Button
                    HStack(spacing: 10) {
                        ChildAvatarBadge(child: store.activeChild, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.activeChild.nickname)
                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                            Text(store.language == .vi ? "Nhóm tuổi: \(store.activeChild.ageBand)" : "Age: \(store.activeChild.ageBand)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            HapticFeedback.selectionChanged()
                            editingChildProfile = store.activeChild
                        } label: {
                            Label(store.language == .vi ? "Đổi ảnh / tên" : "Edit Profile", systemImage: "pencil")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .frame(minHeight: 36)
                                .background(accent.opacity(0.14))
                                .foregroundStyle(accent)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                    }

                    HStack(spacing: 10) {
                        visualStatTile(icon: "clock.fill", value: "\(store.activeChild.watchedSecondsToday / 60)p", label: store.language == .vi ? "Đã xem" : "Used", color: accent)
                        visualStatTile(icon: "hourglass", value: "\(store.remainingSecondsToday / 60)p", label: store.language == .vi ? "Còn lại" : "Left", color: BrandPalette.blue)
                        visualStatTile(icon: "calendar", value: "\(store.activeChild.dailyLimitMinutes)p", label: store.language == .vi ? "Giới hạn" : "Limit", color: .green)
                    }

                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(uiColor: .secondarySystemFill))
                            Capsule()
                                .fill(usedRatio > 0.85 ? BrandPalette.red : accent)
                                .frame(width: max(8, proxy.size.width * CGFloat(usedRatio)))
                        }
                    }
                    .frame(height: 10)

                    HStack(spacing: 8) {
                        ForEach([15, 30, 45, 60, 90], id: \.self) { mins in
                            let selected = store.activeChild.dailyLimitMinutes == mins
                            Button {
                                var updated = store.activeChild
                                updated.dailyLimitMinutes = mins
                                store.updateChild(updated)
                            } label: {
                                Text("\(mins)p")
                                    .font(.system(.caption, design: .rounded).weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(selected ? accent : Color(uiColor: .secondarySystemGroupedBackground))
                                    .foregroundStyle(selected ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.resetTodayWatchTime(for: store.activeChild.id)
                        } label: {
                            Label(store.language == .vi ? "Đặt lại" : "Reset", systemImage: "arrow.counterclockwise")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(BrandPalette.blue.opacity(0.14))
                                .foregroundStyle(BrandPalette.blue)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        if store.children.count > 1 {
                            Button {
                                store.deleteChild(store.activeChild)
                            } label: {
                                Image(systemName: "trash.fill")
                                    .font(.subheadline.weight(.bold))
                                    .frame(width: 44, height: 44)
                                    .background(BrandPalette.red.opacity(0.14))
                                    .foregroundStyle(BrandPalette.red)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(store.language == .vi ? "Xóa hồ sơ bé" : "Delete Child Profile")
                        }
                    }

                    Divider()

                    Toggle(isOn: Binding(
                        get: { store.activeChild.isPaused },
                        set: { val in
                            var updated = store.activeChild
                            updated.isPaused = val
                            store.updateChild(updated)
                        }
                    )) {
                        Label(store.language == .vi ? "Tạm dừng ứng dụng" : "Pause App", systemImage: "pause.circle.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                    }
                    .tint(BrandPalette.red)

                    Toggle(isOn: Binding(
                        get: { store.activeChild.enforceTimeWindow },
                        set: { val in
                            var updated = store.activeChild
                            updated.enforceTimeWindow = val
                            store.updateChild(updated)
                        }
                    )) {
                        Label(
                            "\(store.language == .vi ? "Khung giờ" : "Hours") (\(store.activeChild.allowedStartHour):00 – \(store.activeChild.allowedEndHour):00)",
                            systemImage: "moon.zzz.fill"
                        )
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                    }
                    .tint(accent)

                    // Interactive Start / End Hour Steppers when Time Window is enabled
                    if store.activeChild.enforceTimeWindow {
                        HStack(spacing: 10) {
                            hourStepperTile(
                                title: store.language == .vi ? "Bắt đầu" : "Start",
                                hour: store.activeChild.allowedStartHour,
                                canDec: store.activeChild.allowedStartHour > 5,
                                canInc: store.activeChild.allowedStartHour < store.activeChild.allowedEndHour - 1
                            ) { delta in
                                var updated = store.activeChild
                                updated.allowedStartHour = max(5, min(updated.allowedEndHour - 1, updated.allowedStartHour + delta))
                                store.updateChild(updated)
                            }

                            hourStepperTile(
                                title: store.language == .vi ? "Kết thúc" : "End",
                                hour: store.activeChild.allowedEndHour,
                                canDec: store.activeChild.allowedEndHour > store.activeChild.allowedStartHour + 1,
                                canInc: store.activeChild.allowedEndHour < 23
                            ) { delta in
                                var updated = store.activeChild
                                updated.allowedEndHour = max(updated.allowedStartHour + 1, min(23, updated.allowedEndHour + delta))
                                store.updateChild(updated)
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // 3. Visual Top Watched Categories
                if !store.categoryWatchStats.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(store.categoryWatchStats.prefix(3), id: \.category) { item in
                            VStack(spacing: 5) {
                                Image(systemName: item.category.iconName)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(item.category.accentColor)
                                Text("\(item.minutes)p")
                                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                Text(item.category.title(lang: store.language))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(uiColor: .systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                }
            }
            .padding(14)
        }
        .sheet(item: $editingChildProfile) { target in
            ChildProfileEditorSheet(store: store, child: target)
        }
    }

    private func visualStatTile(icon: String, value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.black))
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func hourStepperTile(
        title: String,
        hour: Int,
        canDec: Bool,
        canInc: Bool,
        onStep: @escaping (Int) -> Void
    ) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("\(hour):00")
                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
            }
            Spacer()
            Button { onStep(-1) } label: {
                Image(systemName: "minus")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 32, height: 32)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TactileControlButtonStyle())
            .disabled(!canDec)
            .opacity(canDec ? 1 : 0.35)
            .accessibilityLabel(store.language == .vi ? "Giảm 1 giờ cho \(title)" : "Decrease \(title) by 1 hour")

            Button { onStep(1) } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 32, height: 32)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TactileControlButtonStyle())
            .disabled(!canInc)
            .accessibilityLabel(store.language == .vi ? "Tăng 1 giờ cho \(title)" : "Increase \(title) by 1 hour")
            .opacity(canInc ? 1 : 0.35)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Tab 4: Scientifically Organized Settings, 7 Themes (w/ Superhero) & Multi-Device Sync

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
    @State private var confirmNewPINText = ""
    @State private var uiClockTick = Date()
    private static func formatLogTime(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        return String(format: "%02d:%02d:%02d", c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }

    private var accent: Color { store.festiveTheme.accentColor }

    private var appMarketingVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "4.0.0"
    }

    private var fullVersionLabel: String {
        "v\(appMarketingVersion)"
    }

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
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                // Card 1: Themes & Appearance (Symmetrical 2x4 Grid for All 8 Themes + Frame Decorations)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label(store.language == .vi ? "Chủ đề & Khung video (8)" : "Themes & Video Frames (8)", systemImage: "paintpalette.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.heavy))
                        Spacer()
                        Text("v\(appMarketingVersion)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(accent.opacity(0.14))
                            .clipShape(Capsule())
                    }

                    LazyVGrid(columns: themeColumns, spacing: 10) {
                        ForEach(FestiveTheme.allCases) { theme in
                            let selected = store.festiveTheme == theme
                            Button {
                                HapticFeedback.selectionChanged()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    store.setFestiveTheme(theme)
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    HStack(spacing: 10) {
                                        KidsTubeBrandMark(compact: true, theme: theme, colorScheme: .dark).equatable()
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(theme.title(lang: store.language))
                                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(theme.effectLabel(lang: store.language))
                                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                                .foregroundStyle(.white.opacity(0.88))
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 4)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 11)
                                    .background(
                                        ZStack {
                                            LinearGradient(
                                                colors: theme.previewGradientColors,
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.20), Color.clear],
                                                startPoint: .top,
                                                endPoint: .center
                                            )
                                        }
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .stroke(selected ? Color.primary : Color.white.opacity(0.18), lineWidth: selected ? 2.4 : 0.8)
                                    )
                                    .shadow(color: theme.accentColor.opacity(selected ? 0.34 : 0.14), radius: selected ? 6 : 3, y: 2)

                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(.white)
                                            .shadow(color: Color.black.opacity(0.25), radius: 2, y: 1)
                                            .padding(6)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    VStack(spacing: 9) {
                        Toggle(isOn: Binding(
                            get: { store.themeEffectsEnabled },
                            set: { v in
                                store.themeEffectsEnabled = v
                                store.saveToDisk()
                            }
                        )) {
                            Label(
                                store.language == .vi ? "Hiệu ứng nền rơi" : "Background Effects",
                                systemImage: "sparkles"
                            )
                            .font(.system(.caption, design: .rounded).weight(.bold))
                        }
                        .tint(accent)

                        Divider()

                        Toggle(isOn: Binding(
                            get: { store.frameCharactersEnabled },
                            set: { v in
                                HapticFeedback.selectionChanged()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                    store.frameCharactersEnabled = v
                                }
                                store.saveToDisk()
                            }
                        )) {
                            Label(
                                store.language == .vi ? "Nhân vật góc khung video" : "Frame Corner Characters",
                                systemImage: "face.smiling.fill"
                            )
                            .font(.system(.caption, design: .rounded).weight(.bold))
                        }
                        .tint(accent)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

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
                                    .foregroundStyle(active ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .frame(minHeight: 40)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileControlButtonStyle())
                            .accessibilityLabel(mode.title(lang: store.language))
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }

                        Button {
                            store.language = (store.language == .vi) ? .en : .vi
                            store.saveToDisk()
                        } label: {
                            Text(store.language == .vi ? "VI" : "EN")
                                .font(.system(.caption, design: .rounded).weight(.black))
                                .frame(width: 52, height: 40)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityLabel(store.language == .vi ? "Chuyển sang tiếng Anh" : "Switch to Vietnamese")
                    }
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Card 2: Automatic Multi-Device Family Sync & Live Status
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(statusBadgeInfo.color.opacity(0.15))
                                .frame(width: 40, height: 40)
                            if store.syncHealthState.isSyncing {
                                ThemedLoadingIndicator(theme: store.festiveTheme, size: 22)
                            } else {
                                Image(systemName: statusBadgeInfo.icon)
                                    .font(.system(size: 18, weight: .bold))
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

                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: "key.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(accent)
                                TextField(store.language == .vi ? "Mã Gia Đình (VD: BB-9F4K-2M8X)" : "Family Code", text: $familyKeyInput)
                                    .font(.system(.caption, design: .monospaced).weight(.bold))
                                    .textInputAutocapitalization(.characters)
                                    .disableAutocorrection(true)

                                Button {
                                    saveFamilyIdentity()
                                } label: {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .black))
                                        .foregroundStyle(.white)
                                        .frame(width: 34, height: 34)
                                        .background(accent)
                                        .clipShape(Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .accessibilityLabel(store.language == .vi ? "Lưu mã gia đình" : "Save Family Code")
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
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            Button {
                                saveFamilyIdentity(silent: true)
                                if let code = store.exportSmartSyncCode() {
                                    UIPasteboard.general.setItems(
                                        [[UIPasteboard.typeAutomatic: code]],
                                        options: [
                                            .expirationDate: Date().addingTimeInterval(60),
                                            .localOnly: true
                                        ]
                                    )
                                    store.showToast(
                                        store.language == .vi
                                            ? "Đã copy mã ghép nối (tự xóa sau 60s). Chỉ gửi qua tin nhắn riêng!"
                                            : "Pairing code copied (auto-clears in 60s). Share privately only!",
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
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                                        .font(.system(size: 14, weight: .black))
                                        .foregroundStyle(.white)
                                        .frame(width: 36, height: 36)
                                        .background(accent)
                                        .clipShape(Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .disabled(syncCodeInput.trimmingCharacters(in: .whitespaces).isEmpty)
                                .accessibilityLabel(store.language == .vi ? "Nhập mã đồng bộ" : "Import Sync Code")
                            }
                        }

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
                                                ThemedLoadingIndicator(theme: store.festiveTheme, size: 16)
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
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                                            .frame(minHeight: 38)
                                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                                            .foregroundStyle(.primary)
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(TactileControlButtonStyle())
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
                                            Text(Self.formatLogTime(item.timestamp))
                                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                            Text(item.message)
                                                .font(.caption2.weight(.medium))
                                                .foregroundStyle(item.isError ? BrandPalette.red : Color.primary)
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

                // Card 3: Smart Content Automation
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
                                        .foregroundStyle(active ? Color.white : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                        Label(store.language == .vi ? "Tự phân loại" : "Auto-Categorize", systemImage: "tag.fill")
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
                            withAnimation {
                                showChangePIN.toggle()
                                if !showChangePIN {
                                    newPINText = ""
                                    confirmNewPINText = ""
                                }
                            }
                        } label: {
                            Label("PIN", systemImage: "key.fill")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .foregroundStyle(.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    if showChangePIN {
                        VStack(spacing: 8) {
                            SecureField(store.language == .vi ? "PIN mới (4–6 số)" : "New PIN (4–6 digits)", text: $newPINText)
                                .keyboardType(.numberPad)
                                .padding(9)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            HStack(spacing: 8) {
                                SecureField(store.language == .vi ? "Nhập lại PIN mới" : "Confirm new PIN", text: $confirmNewPINText)
                                    .keyboardType(.numberPad)
                                    .padding(9)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                Button {
                                    let trimmed = newPINText.trimmingCharacters(in: .whitespacesAndNewlines)
                                    let confirm = confirmNewPINText.trimmingCharacters(in: .whitespacesAndNewlines)
                                    guard trimmed == confirm else {
                                        store.showToast(store.language == .vi ? "2 lần nhập PIN chưa khớp." : "PIN confirmation does not match.", isError: true)
                                        return
                                    }
                                    if ParentalSecurityVault.savePIN(trimmed) {
                                        newPINText = ""
                                        confirmNewPINText = ""
                                        showChangePIN = false
                                        store.notifyParentalPINChanged()
                                        store.showToast(store.language == .vi ? "Đã đổi & đồng bộ PIN." : "PIN saved & synced.", isError: false)
                                    } else {
                                        store.showToast(store.language == .vi ? "Cần 4–6 chữ số." : "4–6 digits required.", isError: true)
                                    }
                                } label: {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .black))
                                        .foregroundStyle(.white)
                                        .frame(width: 36, height: 36)
                                        .background(accent)
                                        .clipShape(Circle())
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileControlButtonStyle())
                                .accessibilityLabel(store.language == .vi ? "Lưu mã PIN mới" : "Save New PIN")
                            }
                        }
                    }
                }
                .padding(12)
                .background(Color(uiColor: .systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Card 5: App Version Info (Live Bundle Metadata)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 11) {
                        Image("BapBoAvatar")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(accent.opacity(0.35), lineWidth: 1.2)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Bắp Bơ TV")
                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                            Text(store.language == .vi ? "Phiên bản \(fullVersionLabel)" : "Version \(fullVersionLabel)")
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .foregroundStyle(accent)
                        }

                        Spacer()

                        Button {
                            let info = "Bắp Bơ TV \(fullVersionLabel) • \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
                            UIPasteboard.general.string = info
                            HapticFeedback.selectionChanged()
                            store.showToast(store.language == .vi ? "Đã chép thông tin phiên bản." : "Version info copied.", isError: false)
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.secondary)
                                .frame(width: 34, height: 34)
                                .background(Color(uiColor: .secondarySystemGroupedBackground))
                                .clipShape(Circle())
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileControlButtonStyle())
                        .accessibilityLabel(store.language == .vi ? "Sao chép thông tin phiên bản" : "Copy Version Info")
                    }

                    Divider().opacity(0.5)

                    HStack(spacing: 8) {
                        syncMiniStat(
                            icon: "number.circle.fill",
                            title: store.language == .vi ? "Phiên bản" : "Version",
                            value: "v\(appMarketingVersion)",
                            color: accent
                        )
                        syncMiniStat(
                            icon: UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone",
                            title: UIDevice.current.systemName,
                            value: UIDevice.current.systemVersion,
                            color: .secondary
                        )
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "play.rectangle.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.green)
                        Text(store.language == .vi
                             ? "Trình phát sạch (không logo YouTube • phát tức thời)"
                             : "Clean Native Player (No YouTube Logo • Instant Play)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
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
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                guard !Task.isCancelled else { break }
                uiClockTick = Date()
            }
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
        guard cleanKey.count >= 8 else {
            if !silent {
                store.showToast(store.language == .vi ? "Mã Gia Đình bảo mật cần tối thiểu 8 ký tự (VD: BB-9F4K-2M8X)." : "Family code needs at least 8 characters.", isError: true)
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

        guard !isTestingCloud else { return }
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
