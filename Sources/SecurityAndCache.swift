import SwiftUI
import UIKit
import Security
import CryptoKit
import LocalAuthentication
import ImageIO

// MARK: - Keychain Hashed PIN Storage (Never Plaintext)

enum ParentalSecurityVault {
    private static let service = "com.minhvuongtech.kidstube.security"
    private static let pinHashAccount = "parental_pin_hash_v1"
    private static let pinSaltAccount = "parental_pin_salt_v1"

    static var hasPIN: Bool {
        readKeychainString(account: pinHashAccount) != nil
    }

    static func savePIN(_ pin: String) -> Bool {
        let trimmed = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4, trimmed.count <= 6, trimmed.allSatisfy({ $0.isNumber }) else {
            return false
        }
        let salt = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let hash = sha256Hex("\(salt):\(trimmed)")
        let s1 = writeKeychainString(salt, account: pinSaltAccount)
        let s2 = writeKeychainString(hash, account: pinHashAccount)
        return s1 && s2
    }

    static func verifyPIN(_ pin: String) -> Bool {
        guard let salt = readKeychainString(account: pinSaltAccount),
              let expectedHash = readKeychainString(account: pinHashAccount) else {
            return false
        }
        let candidate = sha256Hex("\(salt):\(pin.trimmingCharacters(in: .whitespacesAndNewlines))")
        return candidate == expectedHash
    }

    static func clearPIN() {
        deleteKeychainItem(account: pinHashAccount)
        deleteKeychainItem(account: pinSaltAccount)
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
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }

    private static func sha256Hex(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func writeKeychainString(_ value: String, account: String) -> Bool {
        let data = Data(value.utf8)
        deleteKeychainItem(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    private static func readKeychainString(account: String) -> String? {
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

    private static func deleteKeychainItem(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Memory-Safe Downsampled Image Cache (iPad Air 2 2GB RAM Ready)

final class DownsampledImageCache: @unchecked Sendable {
    static let shared = DownsampledImageCache()

    private let cache = NSCache<NSURL, UIImage>()
    private let session: URLSession

    private init() {
        cache.countLimit = 80
        cache.totalCostLimit = 18 * 1024 * 1024

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 16
        config.httpMaximumConnectionsPerHost = 4
        self.session = URLSession(configuration: config)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMemoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }

    @objc private func handleMemoryWarning() {
        clearCache()
    }

    func clearCache() {
        cache.removeAllObjects()
    }

    func cachedImage(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func loadImage(from url: URL, maxPixelSize: CGFloat = 420) async -> UIImage? {
        let key = url as NSURL
        if let existing = cache.object(forKey: key) {
            return existing
        }

        do {
            let (data, response) = try await session.data(from: url)
            guard !Task.isCancelled,
                  let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  !data.isEmpty,
                  let image = DownsampledImageCache.downsample(data: data, maxPixelSize: maxPixelSize) else {
                return nil
            }
            let cost = Int(image.size.width * image.size.height * 4)
            cache.setObject(image, forKey: key, cost: cost)
            return image
        } catch {
            return nil
        }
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
    let url: URL?
    var fallbackIcon: String = "play.tv.fill"
    var maxPixelSize: CGFloat = 420
    @State private var image: UIImage?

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
        .task(id: url) {
            guard let url = url else {
                image = nil
                return
            }
            if let cached = DownsampledImageCache.shared.cachedImage(for: url) {
                image = cached
                return
            }
            image = await DownsampledImageCache.shared.loadImage(from: url, maxPixelSize: maxPixelSize)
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
                SafeThumbnailView(url: url, fallbackIcon: "person.fill", maxPixelSize: 160)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            }
        }
        .frame(width: size, height: size)
    }
}
