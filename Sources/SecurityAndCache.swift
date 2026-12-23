import SwiftUI
import UIKit
import Security
import CryptoKit
import LocalAuthentication
import ImageIO
import PhotosUI
import UniformTypeIdentifiers

// MARK: - Reusable Haptic Feedback Engine (Zero Per-Gesture Allocations)

@MainActor
enum HapticFeedback {
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let lightImpactGenerator = UIImpactFeedbackGenerator(style: .light)

    static func selectionChanged() {
        selectionGenerator.selectionChanged()
        selectionGenerator.prepare()
    }

    static func impactLight() {
        lightImpactGenerator.impactOccurred()
        lightImpactGenerator.prepare()
    }
}

// MARK: - Responsive Tactile Press Styles (Instant Visual Feedback on Every Video & Control Tap)

struct TactileVideoButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 14
    var pressScale: CGFloat = 0.965

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressScale : 1.0)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.14 : 0.0))
                    .allowsHitTesting(false)
            )
            .brightness(configuration.isPressed ? -0.04 : 0.0)
            .animation(.spring(response: 0.18, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

struct TactileControlButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .animation(.spring(response: 0.16, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

// MARK: - Hardened Keychain PIN Storage (Stretched HMAC-SHA256 + Persistent Lockout)

enum PINVerifyResult: Equatable {
    case success
    case invalid(remainingAttempts: Int)
    case locked(remainingSeconds: Int)
}

enum ParentalSecurityVault {
    private static let service = "com.minhvuongtech.bapbotv.security"
    private static let legacyService = "com.minhvuongtech.kidstube.security"

    private static let pinHashV2Account = "parental_pin_hash_v2"
    private static let pinHashV1Account = "parental_pin_hash_v1"
    private static let pinSaltAccount = "parental_pin_salt_v1"
    private static let failedAttemptsAccount = "parental_pin_failed_attempts_v1"
    private static let lockedUntilAccount = "parental_pin_locked_until_v1"

    private static let maxFailedAttempts = 5
    private static let lockoutDurationSeconds: TimeInterval = 300 // 5 minutes
    private static let stretchIterations = 10_000

    static var hasPIN: Bool {
        readKeychainString(account: pinHashV2Account, service: service) != nil
            || readKeychainString(account: pinHashV1Account, service: service) != nil
            || readKeychainString(account: pinHashV1Account, service: legacyService) != nil
    }

    static func remainingLockoutSeconds() -> Int {
        guard let raw = readKeychainString(account: lockedUntilAccount, service: service),
              let ts = Double(raw) else {
            return 0
        }
        let rem = Int(ceil(ts - Date().timeIntervalSince1970))
        if rem <= 0 {
            deleteKeychainItem(account: lockedUntilAccount, service: service)
            deleteKeychainItem(account: failedAttemptsAccount, service: service)
            return 0
        }
        return rem
    }

    static func savePIN(_ pin: String) -> Bool {
        let trimmed = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4, trimmed.count <= 6, trimmed.allSatisfy({ $0.isNumber }) else {
            return false
        }
        let salt = UUID().uuidString.replacingOccurrences(of: "-", with: "")
            + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let hash = stretchedDigestHex(pin: trimmed, salt: salt)
        let s1 = writeKeychainString(salt, account: pinSaltAccount, service: service)
        let s2 = writeKeychainString(hash, account: pinHashV2Account, service: service)
        if s1 && s2 {
            deleteKeychainItem(account: pinHashV1Account, service: service)
            deleteKeychainItem(account: failedAttemptsAccount, service: service)
            deleteKeychainItem(account: lockedUntilAccount, service: service)
        }
        return s1 && s2
    }

    static func verifyPINWithLockout(_ pin: String) -> PINVerifyResult {
        let lockRem = remainingLockoutSeconds()
        if lockRem > 0 {
            return .locked(remainingSeconds: lockRem)
        }

        let trimmed = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        var matched = false

        // 1. Verify v2 key-stretched hash
        if let salt = readKeychainString(account: pinSaltAccount, service: service),
           let expectedV2 = readKeychainString(account: pinHashV2Account, service: service) {
            let candidate = stretchedDigestHex(pin: trimmed, salt: salt)
            matched = constantTimeEquals(candidate, expectedV2)
        }
        // 2. Fallback & auto-upgrade v1 hash (from earlier BapBoTV/KidsTube install)
        else if let legacy = readLegacyHashAndSalt() {
            let candidateV1 = legacySha256Hex("\(legacy.salt):\(trimmed)")
            if constantTimeEquals(candidateV1, legacy.hash) {
                matched = true
                _ = savePIN(trimmed)
            }
        }

        if matched {
            deleteKeychainItem(account: failedAttemptsAccount, service: service)
            deleteKeychainItem(account: lockedUntilAccount, service: service)
            return .success
        }

        let prevAttempts = Int(readKeychainString(account: failedAttemptsAccount, service: service) ?? "0") ?? 0
        let newAttempts = prevAttempts + 1
        _ = writeKeychainString(String(newAttempts), account: failedAttemptsAccount, service: service)

        if newAttempts >= maxFailedAttempts {
            let unlockAt = Date().timeIntervalSince1970 + lockoutDurationSeconds
            _ = writeKeychainString(String(unlockAt), account: lockedUntilAccount, service: service)
            return .locked(remainingSeconds: Int(lockoutDurationSeconds))
        }

        return .invalid(remainingAttempts: max(0, maxFailedAttempts - newAttempts))
    }

    static func clearLockoutOnBiometricSuccess() {
        deleteKeychainItem(account: failedAttemptsAccount, service: service)
        deleteKeychainItem(account: lockedUntilAccount, service: service)
    }

    static func exportSyncedPINCredentials() -> (hashV2: String, salt: String)? {
        guard let hash = readKeychainString(account: pinHashV2Account, service: service),
              let salt = readKeychainString(account: pinSaltAccount, service: service),
              !hash.isEmpty, !salt.isEmpty else {
            return nil
        }
        return (hash, salt)
    }

    static func importSyncedPINCredentials(hashV2: String?, salt: String?) {
        guard let hash = hashV2, let salt = salt, !hash.isEmpty, !salt.isEmpty else { return }
        _ = writeKeychainString(salt, account: pinSaltAccount, service: service)
        _ = writeKeychainString(hash, account: pinHashV2Account, service: service)
        deleteKeychainItem(account: pinHashV1Account, service: service)
        deleteKeychainItem(account: failedAttemptsAccount, service: service)
        deleteKeychainItem(account: lockedUntilAccount, service: service)
    }

    static func canUseBiometrics() -> Bool {
        let context = LAContext()
        var err: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
    }

    static func biometricLabel() -> String {
        let context = LAContext()
        var err: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Sinh trắc học"
        }
    }

    static func authenticateBiometrics(reason: String) async -> Bool {
        let context = LAContext()
        var err: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err) else {
            return false
        }
        let ok: Bool = await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, _ in
                continuation.resume(returning: success)
            }
        }
        if ok {
            await MainActor.run {
                clearLockoutOnBiometricSuccess()
            }
        }
        return ok
    }

    private static func readLegacyHashAndSalt() -> (hash: String, salt: String)? {
        for svc in [service, legacyService] {
            if let salt = readKeychainString(account: pinSaltAccount, service: svc),
               let hash = readKeychainString(account: pinHashV1Account, service: svc) {
                return (hash, salt)
            }
        }
        return nil
    }

    private static func stretchedDigestHex(pin: String, salt: String) -> String {
        let key = SymmetricKey(data: Data(salt.utf8))
        var state = Data("\(salt):\(pin)".utf8)
        for _ in 0..<stretchIterations {
            let mac = HMAC<SHA256>.authenticationCode(for: state, using: key)
            state = Data(mac)
        }
        return state.map { String(format: "%02x", $0) }.joined()
    }

    private static func legacySha256Hex(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func constantTimeEquals(_ lhs: String, _ rhs: String) -> Bool {
        let a = Array(lhs.utf8)
        let b = Array(rhs.utf8)
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<a.count {
            diff |= (a[i] ^ b[i])
        }
        return diff == 0
    }

    private static func writeKeychainString(_ value: String, account: String, service: String) -> Bool {
        let data = Data(value.utf8)
        deleteKeychainItem(account: account, service: service)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    private static func readKeychainString(account: String, service: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private static func deleteKeychainItem(account: String, service: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Coalesced Memory-Safe Downsampled Image Cache (iPad Air 2 2GB RAM Ready)

private actor ImageTaskCoalescer {
    private struct Entry {
        let id: UUID
        let task: Task<UIImage?, Never>
    }

    private var inFlight: [String: Entry] = [:]

    func run(for key: String, operation: @escaping @Sendable () async -> UIImage?) async -> UIImage? {
        if let existing = inFlight[key] {
            return await existing.task.value
        }
        let entryId = UUID()
        let task = Task<UIImage?, Never> {
            await operation()
        }
        inFlight[key] = Entry(id: entryId, task: task)
        let result = await task.value
        if inFlight[key]?.id == entryId {
            inFlight[key] = nil
        }
        return result
    }

    func cancelAll() {
        for entry in inFlight.values {
            entry.task.cancel()
        }
        inFlight.removeAll()
    }
}

final class DownsampledImageCache: @unchecked Sendable {
    static let shared = DownsampledImageCache()

    private let cache = NSCache<NSString, UIImage>()
    private let session: URLSession
    private let coalescer = ImageTaskCoalescer()
    private let isLowMemoryDevice: Bool
    private let failedLock = NSLock()
    private var failedURLs = Set<String>()

    private init() {
        // Respect 2GB RAM devices (e.g. iPad Air 2) while giving modern Retina iPhones full HD sharpness
        let ramBytes = ProcessInfo.processInfo.physicalMemory
        let lowMem = ramBytes < 3_200_000_000
        self.isLowMemoryDevice = lowMem

        cache.countLimit = lowMem ? 64 : 110
        cache.totalCostLimit = lowMem ? (22 * 1024 * 1024) : (48 * 1024 * 1024)

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 16
        config.httpMaximumConnectionsPerHost = 6
        self.session = URLSession(configuration: config)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleMemoryWarning() {
        clearCache()
        ChildPhotoStorage.clearMemoryCache()
    }

    func clearCache() {
        cache.removeAllObjects()
        failedLock.lock()
        defer { failedLock.unlock() }
        failedURLs.removeAll()
        Task { [weak self] in
            await self?.coalescer.cancelAll()
        }
    }

    private func effectiveMaxPixels(_ requested: CGFloat) -> CGFloat {
        let cap: CGFloat = isLowMemoryDevice ? 840 : 1280
        return min(max(120, requested), cap)
    }

    private func cacheKeyString(for url: URL, maxPixelSize: CGFloat) -> String {
        let bucket = Int(effectiveMaxPixels(maxPixelSize))
        return "\(url.absoluteString)#\(bucket)"
    }

    private func isMarkedFailed(_ url: URL) -> Bool {
        failedLock.lock()
        defer { failedLock.unlock() }
        return failedURLs.contains(url.absoluteString)
    }

    private func markFailed(_ url: URL) {
        failedLock.lock()
        defer { failedLock.unlock() }
        if failedURLs.count > 600 {
            failedURLs.removeAll()
        }
        failedURLs.insert(url.absoluteString)
    }

    func cachedImage(for candidates: [URL], maxPixelSize: CGFloat = 1080) -> UIImage? {
        guard let primary = candidates.first else { return nil }
        return cache.object(forKey: cacheKeyString(for: primary, maxPixelSize: maxPixelSize) as NSString)
    }

    func cachedImage(for url: URL, maxPixelSize: CGFloat = 1080) -> UIImage? {
        cache.object(forKey: cacheKeyString(for: url, maxPixelSize: maxPixelSize) as NSString)
    }

    func loadImage(from url: URL, maxPixelSize: CGFloat = 1080) async -> UIImage? {
        await loadBestImage(from: [url], maxPixelSize: maxPixelSize)
    }

    func loadBestImage(from candidates: [URL], maxPixelSize: CGFloat = 1080) async -> UIImage? {
        guard let primary = candidates.first else { return nil }
        let targetPixels = effectiveMaxPixels(maxPixelSize)
        let keyStr = cacheKeyString(for: primary, maxPixelSize: targetPixels)
        if let existing = cache.object(forKey: keyStr as NSString) {
            return existing
        }

        return await coalescer.run(for: keyStr) { [weak self] in
            guard let self = self else { return nil }
            if let cached = self.cache.object(forKey: keyStr as NSString) {
                return cached
            }

            let candidateCount = candidates.count
            for (index, url) in candidates.enumerated() {
                if Task.isCancelled { return nil }
                let hasFallback = index < candidateCount - 1
                if hasFallback && self.isMarkedFailed(url) {
                    continue
                }

                do {
                    let (data, response) = try await self.session.data(from: url)
                    guard !Task.isCancelled,
                          let http = response as? HTTPURLResponse,
                          (200...299).contains(http.statusCode),
                          !data.isEmpty,
                          data.count <= 12_000_000 else {
                        if hasFallback { self.markFailed(url) }
                        continue
                    }

                    // Reject YouTube's tiny 120x90 grey "missing maxres" placeholder when higher fallback exists
                    if hasFallback, let dims = DownsampledImageCache.pixelDimensions(data: data),
                       dims.width <= 120 && dims.height <= 90 {
                        self.markFailed(url)
                        continue
                    }

                    guard let image = DownsampledImageCache.downsample(data: data, maxPixelSize: targetPixels) else {
                        continue
                    }
                    let cost = Int(image.size.width * image.size.height * 4)
                    self.cache.setObject(image, forKey: keyStr as NSString, cost: cost)
                    return image
                } catch {
                    continue
                }
            }
            return nil
        }
    }

    private static func pixelDimensions(data: Data) -> (width: Int, height: Int)? {
        let opts = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let src = CGImageSourceCreateWithData(data as CFData, opts),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int,
              let h = props[kCGImagePropertyPixelHeight] as? Int else {
            return nil
        }
        return (w, h)
    }

    private static func downsample(data: Data, maxPixelSize: CGFloat) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
            return UIImage(data: data)
        }
        let downsampleOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions) else {
            return UIImage(data: data)
        }
        return UIImage(cgImage: cgImage)
    }
}

struct SafeThumbnailView: View {
    let urls: [URL]
    var fallbackIcon: String = "play.tv.fill"
    var maxPixelSize: CGFloat = 1080
    @State private var image: UIImage?

    init(url: URL?, fallbackIcon: String = "play.tv.fill", maxPixelSize: CGFloat = 1080) {
        let resolved = url.map { [$0] } ?? []
        self.urls = resolved
        self.fallbackIcon = fallbackIcon
        self.maxPixelSize = maxPixelSize
        self._image = State(initialValue: DownsampledImageCache.shared.cachedImage(for: resolved, maxPixelSize: maxPixelSize))
    }

    init(urls: [URL], fallbackIcon: String = "play.tv.fill", maxPixelSize: CGFloat = 1080) {
        self.urls = urls
        self.fallbackIcon = fallbackIcon
        self.maxPixelSize = maxPixelSize
        self._image = State(initialValue: DownsampledImageCache.shared.cachedImage(for: urls, maxPixelSize: maxPixelSize))
    }

    private var taskKey: String {
        "\(urls.first?.absoluteString ?? "none")_\(Int(maxPixelSize))"
    }

    var body: some View {
        ZStack {
            Color(uiColor: .secondarySystemFill)
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: fallbackIcon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.secondary.opacity(0.6))
            }
        }
        .task(id: taskKey) {
            guard !urls.isEmpty else {
                image = nil
                return
            }
            if let cached = DownsampledImageCache.shared.cachedImage(for: urls, maxPixelSize: maxPixelSize) {
                if image !== cached {
                    image = cached
                }
                return
            }
            // Clear stale previous thumbnail immediately so switching videos NEVER shows a mismatched frame
            image = nil
            let loaded = await DownsampledImageCache.shared.loadBestImage(from: urls, maxPixelSize: maxPixelSize)
            if !Task.isCancelled {
                image = loaded
            }
        }
    }
}

struct ChannelAvatarView: View {
    let name: String
    let colorHex: String
    let avatarURLString: String?
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(ColorHex.color(from: colorHex))
                .frame(width: size, height: size)
                .overlay(
                    Text(String(name.prefix(1)).uppercased())
                        .font(.system(size: size * 0.44, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                )

            if let urlStr = avatarURLString, let url = URL(string: urlStr) {
                SafeThumbnailView(url: url, fallbackIcon: "person.fill", maxPixelSize: 240)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            }
        }
        .frame(width: size, height: size)
    }
}


// MARK: - Local Custom Child Profile Photo Storage & iOS 15+ PHPicker

enum ChildPhotoStorage {
    private static let memoryCache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 16
        c.totalCostLimit = 8 * 1024 * 1024
        return c
    }()

    private static var photosDirectory: URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        let dir = base.appendingPathComponent("BapBoTV/ChildPhotos", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func saveAvatarPhoto(_ image: UIImage, for childId: String) -> String? {
        let side: CGFloat = 360
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let square = renderer.image { _ in
            let w = max(1, image.size.width)
            let h = max(1, image.size.height)
            let scale = max(side / w, side / h)
            let drawW = w * scale
            let drawH = h * scale
            image.draw(in: CGRect(x: (side - drawW) / 2.0, y: (side - drawH) / 2.0, width: drawW, height: drawH))
        }
        guard let data = square.jpegData(compressionQuality: 0.86) else { return nil }
        let safeId = String(childId.filter { $0.isLetter || $0.isNumber }.prefix(16))
        let nonce = String(UUID().uuidString.prefix(6).lowercased())
        let filename = "child_\(safeId)_\(Int(Date().timeIntervalSince1970))_\(nonce).jpg"
        let url = photosDirectory.appendingPathComponent(filename)
        do {
            removePhotos(for: childId, keeping: filename)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            let cost = Int(side * side * 4)
            memoryCache.setObject(square, forKey: filename as NSString, cost: cost)
            return "photo:\(filename)"
        } catch {
            return nil
        }
    }

    static func removePhotos(for childId: String, keeping keepFilename: String? = nil) {
        let safeId = String(childId.filter { $0.isLetter || $0.isNumber }.prefix(16))
        guard !safeId.isEmpty else { return }
        let prefix = "child_\(safeId)_"
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: photosDirectory, includingPropertiesForKeys: nil) else { return }
        for item in items {
            let name = item.lastPathComponent
            if name.hasPrefix(prefix) && name != keepFilename {
                memoryCache.removeObject(forKey: name as NSString)
                try? fm.removeItem(at: item)
            }
        }
    }

    static func loadAvatarPhoto(symbol: String) -> UIImage? {
        guard symbol.hasPrefix("photo:") else { return nil }
        let filename = String(symbol.dropFirst("photo:".count))
        guard !filename.isEmpty, !filename.contains("/"), !filename.contains("..") else { return nil }
        if let cached = memoryCache.object(forKey: filename as NSString) {
            return cached
        }
        let url = photosDirectory.appendingPathComponent(filename)
        guard let data = try? Data(contentsOf: url), !data.isEmpty,
              let img = UIImage(data: data), img.size.width > 0, img.size.height > 0 else { return nil }
        let cost = Int(img.size.width * img.scale * img.size.height * img.scale * 4)
        memoryCache.setObject(img, forKey: filename as NSString, cost: max(65_536, cost))
        return img
    }

    static func clearMemoryCache() {
        memoryCache.removeAllObjects()
    }
}

struct ChildPhotoPicker: UIViewControllerRepresentable {
    let onPicked: (UIImage) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPicked: onPicked)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onPicked: (UIImage) -> Void

        init(onPicked: @escaping (UIImage) -> Void) {
            self.onPicked = onPicked
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider else { return }
            if provider.canLoadObject(ofClass: UIImage.self) {
                provider.loadObject(ofClass: UIImage.self) { [weak self] obj, _ in
                    if let img = obj as? UIImage {
                        DispatchQueue.main.async {
                            self?.onPicked(img)
                        }
                    } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                        provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] data, _ in
                            guard let data = data, let fallbackImg = UIImage(data: data) else { return }
                            DispatchQueue.main.async {
                                self?.onPicked(fallbackImg)
                            }
                        }
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] data, _ in
                    guard let data = data, let fallbackImg = UIImage(data: data) else { return }
                    DispatchQueue.main.async {
                        self?.onPicked(fallbackImg)
                    }
                }
            }
        }
    }
}
