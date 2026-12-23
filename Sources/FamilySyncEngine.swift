import Foundation
import Security
import UIKit
import CryptoKit
import MultipeerConnectivity

// MARK: - Sync Configuration, Snapshot & Status Models

struct FamilySyncConfiguration: Codable, Equatable, Sendable {
    var autoSyncEnabled: Bool
    var familySyncKey: String       // Shared family code (e.g., "BB-9F4K-2M8X")
    var deviceLabel: String         // Friendly device name (e.g., "iPhone Bố", "iPad Bắp Bơ")
    var cloudSyncEnabled: Bool
    var supabaseURL: String
    var supabaseAnonKey: String

    var normalizedKey: String {
        familySyncKey
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
    }

    var effectiveDeviceLabel: String {
        let clean = deviceLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? "Bắp Bơ TV" : clean
    }

    var isCloudConfigured: Bool {
        let u = supabaseURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let k = supabaseAnonKey.trimmingCharacters(in: .whitespacesAndNewlines)
        return cloudSyncEnabled && u.hasPrefix("https://") && k.count >= 20 && normalizedKey.count >= 4
    }

    static func generateStrongFamilyKey() -> String {
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        var bytes = [UInt8](repeating: 0, count: 8)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        var chars: [Character] = []
        chars.reserveCapacity(8)
        if status == errSecSuccess {
            for b in bytes {
                chars.append(alphabet[Int(b) % alphabet.count])
            }
        } else {
            for _ in 0..<8 {
                chars.append(alphabet.randomElement() ?? "X")
            }
        }
        return "BB-\(String(chars.prefix(4)))-\(String(chars.suffix(4)))"
    }

    @MainActor
    static func defaultConfig() -> FamilySyncConfiguration {
        let model = UIDevice.current.userInterfaceIdiom == .pad ? "iPad Bắp Bơ" : "iPhone Phụ huynh"
        let generatedKey = generateStrongFamilyKey()
        return FamilySyncConfiguration(
            autoSyncEnabled: true,
            familySyncKey: generatedKey,
            deviceLabel: model,
            cloudSyncEnabled: false,
            supabaseURL: "",
            supabaseAnonKey: ""
        )
    }

    enum CodingKeys: String, CodingKey {
        case autoSyncEnabled, familySyncKey, deviceLabel, cloudSyncEnabled, supabaseURL, supabaseAnonKey
    }

    init(
        autoSyncEnabled: Bool,
        familySyncKey: String,
        deviceLabel: String,
        cloudSyncEnabled: Bool,
        supabaseURL: String,
        supabaseAnonKey: String
    ) {
        self.autoSyncEnabled = autoSyncEnabled
        self.familySyncKey = familySyncKey
        self.deviceLabel = deviceLabel
        self.cloudSyncEnabled = cloudSyncEnabled
        self.supabaseURL = supabaseURL
        self.supabaseAnonKey = supabaseAnonKey
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.autoSyncEnabled = try c.decodeIfPresent(Bool.self, forKey: .autoSyncEnabled) ?? true
        self.familySyncKey = try c.decodeIfPresent(String.self, forKey: .familySyncKey) ?? FamilySyncConfiguration.generateStrongFamilyKey()
        self.deviceLabel = try c.decodeIfPresent(String.self, forKey: .deviceLabel) ?? "Thiết bị Bắp Bơ"
        self.cloudSyncEnabled = try c.decodeIfPresent(Bool.self, forKey: .cloudSyncEnabled) ?? false
        self.supabaseURL = try c.decodeIfPresent(String.self, forKey: .supabaseURL) ?? ""
        self.supabaseAnonKey = try c.decodeIfPresent(String.self, forKey: .supabaseAnonKey) ?? ""
    }
}

enum SyncHealthState: Equatable, Sendable {
    case disabled
    case idle
    case syncing
    case synced(source: String)
    case warning(message: String)
    case error(message: String)

    var isSyncing: Bool {
        if case .syncing = self { return true }
        return false
    }
}

struct SyncLogEntry: Identifiable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let message: String
    let isError: Bool

    init(timestamp: Date = Date(), message: String, isError: Bool = false) {
        self.id = UUID()
        self.timestamp = timestamp
        self.message = message
        self.isError = isError
    }
}

struct FamilySyncSnapshot: Sendable {
    let payload: FamilyBackupPayload
    let settingsRevision: Int
    let settingsUpdatedAt: Date
    let activityRevision: Int
    let activityUpdatedAt: Date

    var combinedRevision: Int {
        settingsRevision * 100_000 + min(max(0, activityRevision), 99_999)
    }

    var latestTimestamp: Date {
        max(settingsUpdatedAt, activityUpdatedAt)
    }
}

struct FamilySyncInvitePacket: Codable, Sendable {
    var type: String // "bapbotv_invite_v1"
    var familySyncKey: String
    var cloudSyncEnabled: Bool
    var supabaseURL: String
    var supabaseAnonKey: String
    var initialPayload: FamilyBackupPayload?
}

struct FamilySyncWireEnvelope: Codable, Sendable {
    var roomId: String
    var revision: Int
    var updatedAt: Date
    var originDeviceId: String
    var originDeviceName: String
    var encryptedPayload: String // Base64 AES-256-GCM sealed box of FamilyBackupPayload JSON
}

private enum MeshPacketKind: String, Codable {
    case hello
    case requestState
    case fullState
}

private struct MeshWireMessage: Codable {
    var kind: MeshPacketKind
    var roomId: String
    var settingsRevision: Int
    var activityRevision: Int
    var updatedAt: Date
    var originDeviceId: String
    var originDeviceName: String
    var encryptedPayload: String?
}

// MARK: - End-to-End AES-256-GCM Sync Crypto

enum FamilySyncCrypto {
    private static let kdfIterations = 10_000
    private static let v2Prefix = "v2:"

    static func roomID(for familyKey: String) -> String {
        let normalized = familyKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let digest = SHA256.hash(data: Data("bapbotv.room.v1:\(normalized)".utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Legacy v1 single-hash symmetric key (backward-compatible decryption during rolling upgrades)
    private static func legacySymmetricKeyV1(for familyKey: String) -> SymmetricKey {
        let normalized = familyKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let digest = SHA256.hash(data: Data("bapbotv.aes256.v1:\(normalized)".utf8))
        return SymmetricKey(data: Data(digest))
    }

    private static let kdfCacheLock = NSLock()
    private static var v2KeyCache: [String: SymmetricKey] = [:]

    /// Hardened v2 stretched HMAC-SHA256 KDF (10,000 rounds) with thread-safe in-memory cache
    private static func stretchedSymmetricKeyV2(for familyKey: String) -> SymmetricKey {
        let normalized = familyKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        kdfCacheLock.lock()
        if let cached = v2KeyCache[normalized] {
            kdfCacheLock.unlock()
            return cached
        }
        kdfCacheLock.unlock()

        let saltKey = SymmetricKey(data: Data("bapbotv.kdf.v2:\(normalized)".utf8))
        var state = Data("bapbotv.aes256.v2:\(normalized)".utf8)
        for _ in 0..<kdfIterations {
            let mac = HMAC<SHA256>.authenticationCode(for: state, using: saltKey)
            state = Data(mac)
        }
        let derived = SymmetricKey(data: state)

        kdfCacheLock.lock()
        defer { kdfCacheLock.unlock() }
        if v2KeyCache.count >= 8 {
            v2KeyCache.removeAll()
        }
        v2KeyCache[normalized] = derived
        return derived
    }

    static func encrypt(_ payload: FamilyBackupPayload, familyKey: String) -> String? {
        guard let plainData = try? JSONEncoder().encode(payload) else { return nil }
        let key = stretchedSymmetricKeyV2(for: familyKey)
        guard let sealed = try? AES.GCM.seal(plainData, using: key),
              let combined = sealed.combined else {
            return nil
        }
        return v2Prefix + combined.base64EncodedString()
    }

    static func decrypt(_ encoded: String, familyKey: String) -> FamilyBackupPayload? {
        if encoded.hasPrefix(v2Prefix) {
            let b64 = String(encoded.dropFirst(v2Prefix.count))
            guard let combined = Data(base64Encoded: b64) else { return nil }
            let keyV2 = stretchedSymmetricKeyV2(for: familyKey)
            guard let box = try? AES.GCM.SealedBox(combined: combined),
                  let plainData = try? AES.GCM.open(box, using: keyV2),
                  let decoded = try? JSONDecoder().decode(FamilyBackupPayload.self, from: plainData) else {
                return nil
            }
            return decoded
        }

        guard let combined = Data(base64Encoded: encoded) else { return nil }
        let keyV1 = legacySymmetricKeyV1(for: familyKey)
        guard let box = try? AES.GCM.SealedBox(combined: combined),
              let plainData = try? AES.GCM.open(box, using: keyV1),
              let decoded = try? JSONDecoder().decode(FamilyBackupPayload.self, from: plainData) else {
            return nil
        }
        return decoded
    }

    static func encryptAsync(_ payload: FamilyBackupPayload, familyKey: String) async -> String? {
        await Task.detached(priority: .utility) {
            FamilySyncCrypto.encrypt(payload, familyKey: familyKey)
        }.value
    }

    static func decryptAsync(_ base64: String, familyKey: String) async -> FamilyBackupPayload? {
        await Task.detached(priority: .utility) {
            FamilySyncCrypto.decrypt(base64, familyKey: familyKey)
        }.value
    }
}

// MARK: - Keychain Persistent Sync Config Vault

enum FamilySyncConfigStore {
    private static let service = "com.minhvuongtech.bapbotv.sync"
    private static let configAccount = "sync_config_v1"
    private static let deviceIdAccount = "sync_device_id_v1"

    static func localDeviceID() -> String {
        if let existing = read(account: deviceIdAccount), !existing.isEmpty {
            return existing
        }
        let fresh = UUID().uuidString
        _ = write(fresh, account: deviceIdAccount)
        return fresh
    }

    @MainActor
    static func loadConfig() -> FamilySyncConfiguration {
        guard let raw = read(account: configAccount),
              let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(FamilySyncConfiguration.self, from: data) else {
            let fresh = FamilySyncConfiguration.defaultConfig()
            saveConfig(fresh)
            return fresh
        }
        return decoded
    }

    static func saveConfig(_ config: FamilySyncConfiguration) {
        guard let data = try? JSONEncoder().encode(config),
              let raw = String(data: data, encoding: .utf8) else { return }
        _ = write(raw, account: configAccount)
    }

    private static func write(_ value: String, account: String) -> Bool {
        let data = Data(value.utf8)
        let delQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(delQuery as CFDictionary)
        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    private static func read(account: String) -> String? {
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
}

// MARK: - Layer 1: Local Wi-Fi Mesh Controller (Zero-Server Automatic Peer Sync)

private final class LocalWiFiMeshController: NSObject, @unchecked Sendable {
    private static let serviceType = "bapbotv-sync"

    private let localDeviceId: String
    private var myPeerID: MCPeerID

    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?

    private var activeRoomId: String = ""
    private var activeDisplayLabel: String = ""
    private var isRunning: Bool = false
    private let queue = DispatchQueue(label: "com.minhvuongtech.bapbotv.mesh", qos: .utility)

    var onConnectedPeersChanged: (([String]) -> Void)?
    var onPeerConnected: ((MCPeerID) -> Void)?
    var onMessageReceived: ((MeshWireMessage, MCPeerID) -> Void)?

    init(deviceId: String, deviceName: String) {
        self.localDeviceId = deviceId
        self.activeDisplayLabel = deviceName
        self.myPeerID = LocalWiFiMeshController.makePeerID(name: deviceName, deviceId: deviceId)
        super.init()
    }

    deinit {
        advertiser?.stopAdvertisingPeer()
        advertiser?.delegate = nil
        browser?.stopBrowsingForPeers()
        browser?.delegate = nil
        session?.disconnect()
        session?.delegate = nil
    }

    private static func utf8BoundedPrefix(_ text: String, maxBytes: Int) -> String {
        var result = ""
        var byteCount = 0
        for ch in text {
            let s = String(ch)
            let len = s.utf8.count
            if byteCount + len > maxBytes { break }
            result.append(ch)
            byteCount += len
        }
        return result
    }

    private static func makePeerID(name: String, deviceId: String) -> MCPeerID {
        let stripped = name
            .components(separatedBy: .controlCharacters)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // Apple MCPeerID strictly requires 1...63 UTF-8 bytes (throws NSInvalidArgumentException otherwise)
        let boundedBase = utf8BoundedPrefix(stripped, maxBytes: 50)
        let safeBase = boundedBase.isEmpty ? "BapBoTV" : boundedBase
        let rawSuffix = String(deviceId.filter { $0.isLetter || $0.isNumber }.prefix(4))
        let suffix = rawSuffix.isEmpty ? "0001" : rawSuffix
        let finalDisplay = utf8BoundedPrefix("\(safeBase)-\(suffix)", maxBytes: 62)
        return MCPeerID(displayName: finalDisplay.isEmpty ? "BapBoTV-0001" : finalDisplay)
    }

    func start(roomId: String, deviceName: String) {
        queue.async { [weak self] in
            guard let self = self else { return }
            if self.isRunning && self.activeRoomId == roomId && self.activeDisplayLabel == deviceName {
                return
            }
            self.stopInternal()
            self.activeRoomId = roomId
            self.activeDisplayLabel = deviceName
            self.myPeerID = LocalWiFiMeshController.makePeerID(name: deviceName, deviceId: self.localDeviceId)
            self.isRunning = true

            let sess = MCSession(peer: self.myPeerID, securityIdentity: nil, encryptionPreference: .required)
            sess.delegate = self
            self.session = sess

            let info = ["room": String(roomId.prefix(16)), "dev": self.localDeviceId]
            let adv = MCNearbyServiceAdvertiser(peer: self.myPeerID, discoveryInfo: info, serviceType: Self.serviceType)
            adv.delegate = self
            adv.startAdvertisingPeer()
            self.advertiser = adv

            let brw = MCNearbyServiceBrowser(peer: self.myPeerID, serviceType: Self.serviceType)
            brw.delegate = self
            brw.startBrowsingForPeers()
            self.browser = brw
        }
    }

    func stop() {
        queue.async { [weak self] in
            self?.stopInternal()
        }
    }

    private func stopInternal() {
        isRunning = false
        advertiser?.stopAdvertisingPeer()
        advertiser?.delegate = nil
        advertiser = nil

        browser?.stopBrowsingForPeers()
        browser?.delegate = nil
        browser = nil

        session?.disconnect()
        session?.delegate = nil
        session = nil

        notifyPeers([])
    }

    func send(_ message: MeshWireMessage, to specificPeer: MCPeerID? = nil) {
        queue.async { [weak self] in
            guard let self = self, let sess = self.session else { return }
            let targets: [MCPeerID]
            if let peer = specificPeer {
                targets = sess.connectedPeers.contains(peer) ? [peer] : []
            } else {
                targets = sess.connectedPeers
            }
            guard !targets.isEmpty,
                  let data = try? JSONEncoder().encode(message) else { return }
            try? sess.send(data, toPeers: targets, with: .reliable)
        }
    }

    private func notifyPeers(_ peers: [MCPeerID]) {
        let names = peers.map { peer -> String in
            let raw = peer.displayName
            if let dash = raw.lastIndex(of: "-") {
                return String(raw[..<dash])
            }
            return raw
        }
        DispatchQueue.main.async { [weak self] in
            self?.onConnectedPeersChanged?(names)
        }
    }
}

extension LocalWiFiMeshController: MCNearbyServiceAdvertiserDelegate {
    func advertiser(
        _ advertiser: MCNearbyServiceAdvertiser,
        didReceiveInvitationFromPeer peerID: MCPeerID,
        withContext context: Data?,
        invitationHandler: @escaping (Bool, MCSession?) -> Void
    ) {
        queue.async { [weak self] in
            guard let self = self, let sess = self.session else {
                invitationHandler(false, nil)
                return
            }
            if let ctx = context, let roomTag = String(data: ctx, encoding: .utf8) {
                let accept = !self.activeRoomId.isEmpty && roomTag == String(self.activeRoomId.prefix(16))
                invitationHandler(accept, accept ? sess : nil)
            } else {
                // Fail-closed: reject unknown peers without a valid room context token
                invitationHandler(false, nil)
            }
        }
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {}
}

extension LocalWiFiMeshController: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        queue.async { [weak self] in
            guard let self = self, let sess = self.session else { return }
            if let remoteRoom = info?["room"], remoteRoom != String(self.activeRoomId.prefix(16)) {
                return
            }
            if sess.connectedPeers.contains(peerID) { return }
            // Deterministic tie-breaker so only one peer initiates the invitation
            if self.myPeerID.displayName < peerID.displayName {
                let ctx = Data(String(self.activeRoomId.prefix(16)).utf8)
                browser.invitePeer(peerID, to: sess, withContext: ctx, timeout: 12)
            }
        }
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}
    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {}
}

extension LocalWiFiMeshController: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        let peers = session.connectedPeers
        notifyPeers(peers)
        if state == .connected {
            DispatchQueue.main.async { [weak self] in
                self?.onPeerConnected?(peerID)
            }
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard let msg = try? JSONDecoder().decode(MeshWireMessage.self, from: data) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onMessageReceived?(msg, peerID)
        }
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

// MARK: - Layer 2: Lightweight Supabase Cloud REST Sync Client (Zero External SDKs)

private struct CloudSyncRow: Codable {
    let room_id: String
    let revision: Int
    let updated_at: String
    let updated_by_device_id: String
    let updated_by_device_name: String
    let encrypted_payload: String
}

private enum CloudSyncRESTClient {
    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 20
        return URLSession(configuration: cfg)
    }()

    static func parseISO(_ raw: String) -> Date {
        let f1 = ISO8601DateFormatter()
        f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f1.date(from: raw) { return d }
        let f2 = ISO8601DateFormatter()
        f2.formatOptions = [.withInternetDateTime]
        return f2.date(from: raw) ?? Date()
    }

    static func formatISO(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: date)
    }

    static func fetchEnvelope(config: FamilySyncConfiguration, roomId: String) async throws -> FamilySyncWireEnvelope? {
        let base = config.supabaseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let apiKey = config.supabaseAnonKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeRoomId = roomId.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? roomId
        guard !safeRoomId.isEmpty,
              let url = URL(string: "\(base)/rest/v1/bapbotv_family_sync?room_id=eq.\(safeRoomId)&select=*&limit=1"),
              url.scheme?.lowercased() == "https" else {
            throw NSError(domain: "BapBoCloudSync", code: -1, userInfo: [NSLocalizedDescriptionKey: "URL Supabase phải sử dụng HTTPS hợp lệ."])
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue(apiKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "BapBoCloudSync", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không nhận được phản hồi Cloud."])
        }
        guard (200...299).contains(http.statusCode) else {
            throw NSError(domain: "BapBoCloudSync", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Lỗi Cloud HTTP \(http.statusCode). Kiểm tra bảng SQL & API Key."])
        }

        guard data.count <= 3_000_000 else {
            throw NSError(domain: "BapBoCloudSync", code: -4, userInfo: [NSLocalizedDescriptionKey: "Gói dữ liệu đồng bộ vượt quá giới hạn an toàn (3 MB)."])
        }
        let rows = try JSONDecoder().decode([CloudSyncRow].self, from: data)
        guard let first = rows.first else { return nil }
        return FamilySyncWireEnvelope(
            roomId: first.room_id,
            revision: first.revision,
            updatedAt: parseISO(first.updated_at),
            originDeviceId: first.updated_by_device_id,
            originDeviceName: first.updated_by_device_name,
            encryptedPayload: first.encrypted_payload
        )
    }

    static func pushEnvelope(_ envelope: FamilySyncWireEnvelope, config: FamilySyncConfiguration) async throws {
        let base = config.supabaseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let apiKey = config.supabaseAnonKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: "\(base)/rest/v1/bapbotv_family_sync?on_conflict=room_id"),
              url.scheme?.lowercased() == "https" else {
            throw NSError(domain: "BapBoCloudSync", code: -1, userInfo: [NSLocalizedDescriptionKey: "URL Supabase phải sử dụng HTTPS hợp lệ."])
        }

        let row = CloudSyncRow(
            room_id: envelope.roomId,
            revision: envelope.revision,
            updated_at: formatISO(envelope.updatedAt),
            updated_by_device_id: envelope.originDeviceId,
            updated_by_device_name: envelope.originDeviceName,
            encrypted_payload: envelope.encryptedPayload
        )

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
        req.httpBody = try JSONEncoder().encode(row)

        let (_, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -3
            throw NSError(domain: "BapBoCloudSync", code: code, userInfo: [NSLocalizedDescriptionKey: "Không đẩy được lên Cloud (HTTP \(code))."])
        }
    }
}

// MARK: - Unified Automatic Family Sync Coordinator (Conflict-Safe Settings + Activity)

@MainActor
final class FamilySyncCoordinator: ObservableObject {
    @Published var config: FamilySyncConfiguration
    @Published var healthState: SyncHealthState = .idle
    @Published var connectedWiFiPeers: [String] = []
    @Published var lastSyncedAt: Date? = nil
    @Published var lastSyncedSource: String = ""
    @Published var lastRemoteDeviceName: String = ""
    @Published var recentLogs: [SyncLogEntry] = []

    let localDeviceId: String

    private let mesh: LocalWiFiMeshController
    private var cloudPollTask: Task<Void, Never>?
    private var pushDebounceTask: Task<Void, Never>?
    private var isAppActive: Bool = true
    private var isCloudSyncInFlight: Bool = false
    private var lastAppliedCloudFingerprint: String = ""

    var localDeviceName: String {
        config.effectiveDeviceLabel
    }

    var provideCurrentSnapshot: (() -> FamilySyncSnapshot)?
    var onReceiveRemotePayload: ((_ payload: FamilyBackupPayload, _ deviceName: String, _ sourceLabel: String) -> Bool)?

    static let supabaseSetupSQL: String = """
    CREATE TABLE IF NOT EXISTS public.bapbotv_family_sync (
        room_id TEXT PRIMARY KEY,
        revision BIGINT NOT NULL DEFAULT 0,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        updated_by_device_id TEXT NOT NULL,
        updated_by_device_name TEXT NOT NULL,
        encrypted_payload TEXT NOT NULL
    );
    ALTER TABLE public.bapbotv_family_sync ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS bapbotv_sync_select ON public.bapbotv_family_sync;
    CREATE POLICY bapbotv_sync_select ON public.bapbotv_family_sync FOR SELECT TO anon, authenticated USING (true);
    DROP POLICY IF EXISTS bapbotv_sync_insert ON public.bapbotv_family_sync;
    CREATE POLICY bapbotv_sync_insert ON public.bapbotv_family_sync FOR INSERT TO anon, authenticated WITH CHECK (room_id ~ '^[0-9a-f]{64}$' AND char_length(updated_by_device_id) <= 128 AND char_length(updated_by_device_name) <= 128 AND char_length(encrypted_payload) < 2097152);
    DROP POLICY IF EXISTS bapbotv_sync_update ON public.bapbotv_family_sync;
    CREATE POLICY bapbotv_sync_update ON public.bapbotv_family_sync FOR UPDATE TO anon, authenticated USING (room_id ~ '^[0-9a-f]{64}$') WITH CHECK (room_id ~ '^[0-9a-f]{64}$' AND char_length(updated_by_device_id) <= 128 AND char_length(updated_by_device_name) <= 128 AND char_length(encrypted_payload) < 2097152);
    """

    init() {
        let devId = FamilySyncConfigStore.localDeviceID()
        let loaded = FamilySyncConfigStore.loadConfig()
        self.localDeviceId = devId
        self.config = loaded
        self.mesh = LocalWiFiMeshController(deviceId: devId, deviceName: loaded.effectiveDeviceLabel)

        bindMeshCallbacks()
        applyConfigLifecycle()
    }

    deinit {
        cloudPollTask?.cancel()
        pushDebounceTask?.cancel()
        mesh.stop()
    }

    var currentRoomId: String {
        FamilySyncCrypto.roomID(for: config.normalizedKey)
    }

    var isCloudActive: Bool {
        config.autoSyncEnabled && config.isCloudConfigured
    }

    func setAppActive(_ active: Bool) {
        isAppActive = active
        if active {
            applyConfigLifecycle()
            if config.autoSyncEnabled {
                Task { [weak self] in await self?.syncNow(pushIfNewer: true) }
            }
        } else {
            cloudPollTask?.cancel()
            cloudPollTask = nil
            pushDebounceTask?.cancel()
            pushDebounceTask = nil
            mesh.stop()
        }
    }

    func updateConfig(_ updated: FamilySyncConfiguration) {
        config = updated
        FamilySyncConfigStore.saveConfig(updated)
        lastAppliedCloudFingerprint = ""
        applyConfigLifecycle()
        if config.autoSyncEnabled {
            appendLog("Cập nhật cấu hình đồng bộ (\(config.normalizedKey))")
            Task { [weak self] in await self?.syncNow(pushIfNewer: true) }
        } else {
            appendLog("Đã tạm tắt đồng bộ tự động")
        }
    }

    func notifyLocalChange(isSettingsChange: Bool) {
        guard config.autoSyncEnabled else { return }
        pushDebounceTask?.cancel()
        // Settings changes sync fast (0.5s); routine activity ticks batch gently (1.6s)
        let delayNs: UInt64 = isSettingsChange ? 500_000_000 : 1_600_000_000
        pushDebounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delayNs)
            guard !Task.isCancelled else { return }
            await self?.broadcastAndPushCurrentState(reason: isSettingsChange ? "cài đặt & kênh" : "tiến độ xem")
        }
    }

    func syncNow(pushIfNewer: Bool = true) async {
        guard config.autoSyncEnabled else {
            healthState = .disabled
            return
        }
        guard config.normalizedKey.count >= 4 else {
            healthState = .warning(message: "Mã Gia Đình cần tối thiểu 4 ký tự")
            return
        }

        healthState = .syncing

        // 1. Exchange handshake with connected local Wi-Fi peers
        broadcastHelloToPeers()

        // 2. Reconcile with Cloud if configured
        if config.isCloudConfigured {
            await syncWithCloud(pushIfNewer: pushIfNewer)
        } else {
            if !connectedWiFiPeers.isEmpty {
                await broadcastStateToWiFiPeers()
                lastSyncedAt = Date()
                lastSyncedSource = "Wi-Fi"
                healthState = .synced(source: "Wi-Fi (\(connectedWiFiPeers.count))")
                appendLog("Đã đồng bộ Wi-Fi tới \(connectedWiFiPeers.count) máy")
            } else {
                healthState = .idle
            }
        }
    }

    func testCloudConnection() async -> (ok: Bool, message: String) {
        guard config.isCloudConfigured else {
            return (false, "Hãy bật Cloud và nhập URL + Anon Key.")
        }
        do {
            let env = try await CloudSyncRESTClient.fetchEnvelope(config: config, roomId: currentRoomId)
            if let env = env {
                return (true, "Kết nối Cloud thành công! (Bản từ \(env.originDeviceName))")
            }
            return (true, "Kết nối Cloud thành công! Bảng dữ liệu sẵn sàng.")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    func exportPairingInviteCode(includeSnapshot: FamilyBackupPayload?) -> String? {
        let packet = FamilySyncInvitePacket(
            type: "bapbotv_invite_v1",
            familySyncKey: config.normalizedKey,
            cloudSyncEnabled: config.cloudSyncEnabled,
            supabaseURL: config.supabaseURL,
            supabaseAnonKey: config.supabaseAnonKey,
            initialPayload: includeSnapshot
        )
        guard let data = try? JSONEncoder().encode(packet) else { return nil }
        return "BAPBO_SYNC:" + data.base64EncodedString()
    }

    func parsePairingInviteCode(_ raw: String) -> FamilySyncInvitePacket? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.hasPrefix("BAPBO_SYNC:"), cleaned.count <= 2_600_000 else { return nil }
        let b64 = String(cleaned.dropFirst("BAPBO_SYNC:".count))
        guard let data = Data(base64Encoded: b64),
              data.count <= 2_100_000,
              let packet = try? JSONDecoder().decode(FamilySyncInvitePacket.self, from: data),
              packet.type == "bapbotv_invite_v1" else {
            return nil
        }
        let cleanKey = packet.familySyncKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanKey.count >= 4, cleanKey.count <= 128 else { return nil }
        if packet.cloudSyncEnabled {
            let trimmedURL = packet.supabaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedURL.isEmpty, URL(string: trimmedURL)?.scheme?.lowercased() != "https" {
                return nil
            }
        }
        return packet
    }

    // MARK: - Internal Lifecycle & Event Log

    private func appendLog(_ message: String, isError: Bool = false) {
        let entry = SyncLogEntry(timestamp: Date(), message: message, isError: isError)
        recentLogs.insert(entry, at: 0)
        if recentLogs.count > 6 {
            recentLogs = Array(recentLogs.prefix(6))
        }
    }

    private func applyConfigLifecycle() {
        cloudPollTask?.cancel()
        cloudPollTask = nil

        guard config.autoSyncEnabled else {
            mesh.stop()
            healthState = .disabled
            return
        }

        guard config.normalizedKey.count >= 4 else {
            mesh.stop()
            healthState = .warning(message: "Mã Gia Đình quá ngắn")
            return
        }

        if isAppActive {
            mesh.start(roomId: currentRoomId, deviceName: localDeviceName)
            if config.isCloudConfigured {
                startCloudPollingLoop()
            } else if connectedWiFiPeers.isEmpty {
                healthState = .idle
            }
        }
    }

    private func startCloudPollingLoop() {
        cloudPollTask?.cancel()
        cloudPollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000_000) // Lightweight check every 15s while active
                guard !Task.isCancelled, let self = self, self.isAppActive, self.config.isCloudConfigured else { continue }
                await self.syncWithCloud(pushIfNewer: false)
            }
        }
    }

    private func bindMeshCallbacks() {
        mesh.onConnectedPeersChanged = { [weak self] peerNames in
            guard let self = self else { return }
            let previousCount = self.connectedWiFiPeers.count
            self.connectedWiFiPeers = peerNames
            if !peerNames.isEmpty && self.config.autoSyncEnabled {
                if peerNames.count > previousCount {
                    self.appendLog("Kết nối Wi-Fi với \(peerNames.joined(separator: ", "))")
                }
                if !self.healthState.isSyncing {
                    let src = self.config.isCloudConfigured ? "Wi-Fi + Cloud" : "Wi-Fi (\(peerNames.count))"
                    self.healthState = .synced(source: src)
                }
            } else if !self.config.isCloudConfigured && self.config.autoSyncEnabled {
                self.healthState = .idle
            }
        }

        mesh.onPeerConnected = { [weak self] peer in
            self?.sendHello(to: peer)
        }

        mesh.onMessageReceived = { [weak self] message, peer in
            self?.handleIncomingMeshMessage(message, from: peer)
        }
    }

    private func sendHello(to peer: MCPeerID) {
        guard config.autoSyncEnabled, let snap = provideCurrentSnapshot?() else { return }
        let msg = MeshWireMessage(
            kind: .hello,
            roomId: currentRoomId,
            settingsRevision: snap.settingsRevision,
            activityRevision: snap.activityRevision,
            updatedAt: snap.latestTimestamp,
            originDeviceId: localDeviceId,
            originDeviceName: localDeviceName,
            encryptedPayload: nil
        )
        mesh.send(msg, to: peer)
    }

    private func broadcastHelloToPeers() {
        guard config.autoSyncEnabled, let snap = provideCurrentSnapshot?() else { return }
        let msg = MeshWireMessage(
            kind: .hello,
            roomId: currentRoomId,
            settingsRevision: snap.settingsRevision,
            activityRevision: snap.activityRevision,
            updatedAt: snap.latestTimestamp,
            originDeviceId: localDeviceId,
            originDeviceName: localDeviceName,
            encryptedPayload: nil
        )
        mesh.send(msg, to: nil)
    }

    private func broadcastStateToWiFiPeers(targetPeer: MCPeerID? = nil) async {
        guard config.autoSyncEnabled, let snap = provideCurrentSnapshot?() else { return }
        let key = config.normalizedKey
        guard let encrypted = await FamilySyncCrypto.encryptAsync(snap.payload, familyKey: key) else { return }
        let msg = MeshWireMessage(
            kind: .fullState,
            roomId: currentRoomId,
            settingsRevision: snap.settingsRevision,
            activityRevision: snap.activityRevision,
            updatedAt: snap.latestTimestamp,
            originDeviceId: localDeviceId,
            originDeviceName: localDeviceName,
            encryptedPayload: encrypted
        )
        mesh.send(msg, to: targetPeer)
    }

    private func broadcastAndPushCurrentState(reason: String) async {
        guard config.autoSyncEnabled else { return }
        healthState = .syncing

        var pushedWiFi = false
        if !connectedWiFiPeers.isEmpty {
            await broadcastStateToWiFiPeers()
            pushedWiFi = true
        }

        if config.isCloudConfigured {
            await pushCurrentToCloud(reason: reason)
        } else {
            lastSyncedAt = Date()
            lastSyncedSource = pushedWiFi ? "Wi-Fi" : "Cục bộ"
            healthState = pushedWiFi ? .synced(source: "Wi-Fi (\(connectedWiFiPeers.count))") : .idle
            if pushedWiFi {
                appendLog("Đã gửi \(reason) qua Wi-Fi")
            }
        }
    }

    private func handleIncomingMeshMessage(_ msg: MeshWireMessage, from peer: MCPeerID) {
        guard config.autoSyncEnabled,
              msg.roomId == currentRoomId,
              msg.originDeviceId != localDeviceId,
              let snap = provideCurrentSnapshot?() else { return }

        switch msg.kind {
        case .hello:
            let remoteHasNewerSettings = msg.settingsRevision > snap.settingsRevision
            let remoteHasNewerActivity = msg.activityRevision > snap.activityRevision
            let localHasNewerSettings = snap.settingsRevision > msg.settingsRevision
            let localHasNewerActivity = snap.activityRevision > msg.activityRevision

            if remoteHasNewerSettings || remoteHasNewerActivity || msg.updatedAt > snap.latestTimestamp.addingTimeInterval(1.5) {
                let reqMsg = MeshWireMessage(
                    kind: .requestState,
                    roomId: currentRoomId,
                    settingsRevision: snap.settingsRevision,
                    activityRevision: snap.activityRevision,
                    updatedAt: snap.latestTimestamp,
                    originDeviceId: localDeviceId,
                    originDeviceName: localDeviceName,
                    encryptedPayload: nil
                )
                mesh.send(reqMsg, to: peer)
            }
            if localHasNewerSettings || localHasNewerActivity {
                Task { [weak self] in await self?.broadcastStateToWiFiPeers(targetPeer: peer) }
            }

        case .requestState:
            Task { [weak self] in await self?.broadcastStateToWiFiPeers(targetPeer: peer) }

        case .fullState:
            guard let enc = msg.encryptedPayload else { return }
            let key = config.normalizedKey
            let senderName = msg.originDeviceName
            Task { [weak self] in
                guard let self = self else { return }
                guard let decoded = await FamilySyncCrypto.decryptAsync(enc, familyKey: key) else {
                    self.healthState = .warning(message: "Khác Mã Gia Đình với máy Wi-Fi")
                    self.appendLog("Không giải mã được gói Wi-Fi (sai Mã Gia Đình)", isError: true)
                    return
                }
                let didChange = self.onReceiveRemotePayload?(decoded, senderName, "Wi-Fi") ?? false
                self.lastSyncedAt = Date()
                self.lastSyncedSource = "Wi-Fi"
                self.lastRemoteDeviceName = senderName
                let src = self.config.isCloudConfigured ? "Wi-Fi + Cloud" : "Wi-Fi (\(max(1, self.connectedWiFiPeers.count)))"
                self.healthState = .synced(source: src)
                if didChange {
                    self.appendLog("Nhận cập nhật từ \(senderName) (Wi-Fi)")
                    if self.config.isCloudConfigured {
                        await self.pushCurrentToCloud(reason: "đồng bộ chéo")
                    }
                }
            }
        }
    }

    private func syncWithCloud(pushIfNewer: Bool) async {
        guard !isCloudSyncInFlight, let snap = provideCurrentSnapshot?() else { return }
        isCloudSyncInFlight = true
        defer { isCloudSyncInFlight = false }
        do {
            let remote = try await CloudSyncRESTClient.fetchEnvelope(config: config, roomId: currentRoomId)
            if let remote = remote {
                let fp = "\(remote.revision)_\(Int(remote.updatedAt.timeIntervalSince1970))_\(remote.originDeviceId)"
                if remote.originDeviceId != localDeviceId && fp != lastAppliedCloudFingerprint {
                    if let decoded = await FamilySyncCrypto.decryptAsync(remote.encryptedPayload, familyKey: config.normalizedKey) {
                        lastAppliedCloudFingerprint = fp
                        let remoteSettingsRev = decoded.settingsRevision ?? decoded.syncRevision ?? 0
                        let didChange = onReceiveRemotePayload?(decoded, remote.originDeviceName, "Cloud") ?? false
                        lastSyncedAt = Date()
                        lastSyncedSource = connectedWiFiPeers.isEmpty ? "Cloud" : "Wi-Fi + Cloud"
                        lastRemoteDeviceName = remote.originDeviceName
                        healthState = .synced(source: lastSyncedSource)

                        if didChange {
                            appendLog("Nhận cập nhật từ \(remote.originDeviceName) (Cloud)")
                            if !connectedWiFiPeers.isEmpty {
                                await broadcastStateToWiFiPeers()
                            }
                        }

                        // If local actually had newer settings than Cloud, push merged state back up!
                        if snap.settingsRevision > remoteSettingsRev {
                            await pushCurrentToCloud(reason: "gộp cài đặt mới")
                        }
                        return
                    } else {
                        healthState = .error(message: "Sai Mã Gia Đình để giải mã Cloud")
                        appendLog("Giải mã Cloud thất bại: sai Mã Gia Đình", isError: true)
                        return
                    }
                } else if pushIfNewer && snap.combinedRevision > remote.revision {
                    await pushCurrentToCloud(reason: "cập nhật mới")
                    return
                }

                lastSyncedAt = Date()
                lastSyncedSource = connectedWiFiPeers.isEmpty ? "Cloud" : "Wi-Fi + Cloud"
                healthState = .synced(source: lastSyncedSource)
            } else if pushIfNewer {
                await pushCurrentToCloud(reason: "khởi tạo Cloud")
            } else {
                healthState = .synced(source: "Cloud")
            }
        } catch {
            healthState = .error(message: error.localizedDescription)
            appendLog(error.localizedDescription, isError: true)
        }
    }

    private func pushCurrentToCloud(reason: String) async {
        guard config.isCloudConfigured, let snap = provideCurrentSnapshot?() else { return }
        let key = config.normalizedKey
        var candidatePayload = snap.payload
        guard var encrypted = await FamilySyncCrypto.encryptAsync(candidatePayload, familyKey: key) else { return }
        if encrypted.count >= 1_950_000 {
            candidatePayload.history = Array(candidatePayload.history.prefix(30))
            if let trimmed = await FamilySyncCrypto.encryptAsync(candidatePayload, familyKey: key) {
                encrypted = trimmed
            }
        }
        guard encrypted.count < 2_090_000 else {
            healthState = .warning(message: "Gói đồng bộ vượt quá giới hạn 2 MB của Cloud")
            appendLog("Gói đồng bộ quá lớn (>2 MB)", isError: true)
            return
        }
        let env = FamilySyncWireEnvelope(
            roomId: currentRoomId,
            revision: snap.combinedRevision,
            updatedAt: snap.latestTimestamp,
            originDeviceId: localDeviceId,
            originDeviceName: localDeviceName,
            encryptedPayload: encrypted
        )
        do {
            try await CloudSyncRESTClient.pushEnvelope(env, config: config)
            lastSyncedAt = Date()
            lastSyncedSource = connectedWiFiPeers.isEmpty ? "Cloud" : "Wi-Fi + Cloud"
            healthState = .synced(source: lastSyncedSource)
            appendLog("Đã đẩy \(reason) lên Cloud")
        } catch {
            healthState = .error(message: error.localizedDescription)
            appendLog(error.localizedDescription, isError: true)
        }
    }
}
