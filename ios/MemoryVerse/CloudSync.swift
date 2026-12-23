import CloudKit
import SwiftUI
import UIKit

/// iCloud sync of every profile (private database) and family sharing (CloudKit shares).
/// Profiles are merged card by card, so reviews made on two devices are both kept.
@MainActor
final class CloudSync: ObservableObject {
    static let shared = CloudSync()
    static let containerID = "iCloud.io.hathawayj.memoryverse"

    enum Status: Equatable {
        case starting, noAccount, ready, syncing, failed(String)
        var text: String {
            switch self {
            case .starting: "Connecting to iCloud…"
            case .noAccount: "Sign in to iCloud in Settings to sync and share."
            case .ready: "Synced with iCloud"
            case .syncing: "Syncing…"
            case .failed(let m): "iCloud problem: \(m)"
            }
        }
    }

    @Published private(set) var status: Status = .starting
    @Published private(set) var received: [ReceivedShare] = []
    @Published private(set) var lastSync: Date?

    private let container = CKContainer(identifier: CloudSync.containerID)
    private var privateDB: CKDatabase { container.privateCloudDatabase }
    private var sharedDB: CKDatabase { container.sharedCloudDatabase }
    private let zoneID = CKRecordZone.ID(zoneName: "MemoryVerse", ownerName: CKCurrentUserDefaultName)
    private weak var model: AppModel?
    private var pushTask: Task<Void, Never>?
    private var lastPushed: [String: Int] = [:]
    private var started = false
    private var tokenKey = "mv.cloud.zoneToken"

    // MARK: Lifecycle

    func start(model: AppModel) {
        self.model = model
        guard !started else { return }
        started = true
        Task { await bootstrap() }
    }

    private func bootstrap() async {
        do {
            guard try await container.accountStatus() == .available else { status = .noAccount; return }
            status = .syncing
            _ = try await privateDB.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
            await subscribeIfNeeded()
            await syncNow()
        } catch { status = .failed(describe(error)) }
    }

    /// Pull, merge, push, and refresh shares. Safe to call often.
    func syncNow() async {
        guard started, status != .noAccount else { return }
        status = .syncing
        do {
            try await pull()
            try await push()
            try await republishLiveShares()
            await refreshReceived()
            lastSync = Date()
            status = .ready
        } catch { status = .failed(describe(error)) }
    }

    /// Called after local edits; waits a moment so a burst of changes becomes one upload.
    func scheduleSync() {
        guard started else { return }
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    // MARK: Profiles

    private func pull() async throws {
        do { try await pullChanges() }
        catch let error as CKError where error.code == .changeTokenExpired {
            saveToken(nil)
            try await pullChanges()
        }
    }

    private func pullChanges() async throws {
        var token = loadToken()
        var more = true
        while more {
            let result = try await privateDB.recordZoneChanges(inZoneWith: zoneID, since: token)
            for (_, outcome) in result.modificationResultsByID {
                guard case .success(let mod) = outcome, mod.record.recordType == "Profile" else { continue }
                if let remote = decodeProfile(mod.record) { model?.applyRemote(remote) }
            }
            token = result.changeToken
            saveToken(token)
            more = result.moreComing
        }
    }

    private func push() async throws {
        guard let model else { return }
        var records: [CKRecord] = []
        var hashes: [String: Int] = [:]
        for profile in model.state.profiles where !profile.isExample {
            guard let data = try? JSONEncoder().encode(profile) else { continue }
            let hash = data.hashValue
            if lastPushed[profile.id.uuidString] == hash { continue }
            hashes[profile.id.uuidString] = hash
            let record = CKRecord(recordType: "Profile", recordID: CKRecord.ID(recordName: profile.id.uuidString, zoneID: zoneID))
            record["name"] = profile.name as CKRecordValue
            record["payload"] = try asset(for: data, name: profile.id.uuidString)
            records.append(record)
        }
        guard !records.isEmpty else { return }
        _ = try await privateDB.modifyRecords(saving: records, deleting: [], savePolicy: .allKeys, atomically: false)
        lastPushed.merge(hashes) { $1 }
    }

    private func decodeProfile(_ record: CKRecord) -> Profile? {
        guard let file = record["payload"] as? CKAsset, let url = file.fileURL, let data = try? Data(contentsOf: url),
              let raw = try? (data as NSData).decompressed(using: .zlib) as Data else { return nil }
        return try? JSONDecoder().decode(Profile.self, from: raw)
    }

    private func asset(for json: Data, name: String) throws -> CKAsset {
        let packed = try (json as NSData).compressed(using: .zlib) as Data
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name)-\(UUID().uuidString).bin")
        try packed.write(to: url, options: .atomic)
        return CKAsset(fileURL: url)
    }

    // MARK: Sharing (owner side)

    /// Publishes a snapshot and creates the CloudKit share. The caller presents the system invitation sheet.
    func createShare(level: ShareLevel, label: String, live: Bool, only: Set<String>? = nil) async throws -> CKShare {
        try await withThrowingTaskGroup(of: CKShare.self) { group in
            group.addTask { try await self.createShareNow(level: level, label: label, live: live, only: only) }
            group.addTask {
                try await Task.sleep(nanoseconds: 30_000_000_000)
                throw NSError(domain: "MemoryVerse", code: 1, userInfo: [NSLocalizedDescriptionKey: "iCloud did not answer in 30 seconds. Check that this phone is signed in to iCloud with a connection, and that the iCloud schema has been deployed to Production if this is a TestFlight build."])
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }

    private func createShareNow(level: ShareLevel, label: String, live: Bool, only: Set<String>?) async throws -> CKShare {
        guard let model else { throw CKError(.internalError) }
        _ = try? await privateDB.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
        let profile = model.profile
        let snapshot = SharedSnapshot.make(profile: profile, level: level, day: model.day, only: only)
        let root = CKRecord(recordType: "Share", recordID: CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID))
        root["level"] = level.rawValue as CKRecordValue
        root["ownerName"] = profile.name as CKRecordValue
        root["day"] = snapshot.day as CKRecordValue
        root["payload"] = try asset(for: try JSONEncoder().encode(snapshot), name: root.recordID.recordName)
        let share = CKShare(rootRecord: root)
        share[CKShare.SystemFieldKey.title] = "\(profile.name)’s \(level.noun)" as CKRecordValue
        share.publicPermission = .none
        _ = try await privateDB.modifyRecords(saving: [root, share], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: true)
        model.updateProfile { $0.shares.append(OwnedShare(id: root.recordID.recordName, level: level.rawValue, label: label, live: live && level == .week)) }
        return share
    }

    struct Person: Identifiable { let id: String; let name: String; let status: String; let access: String }

    /// The live CloudKit share for one of my shares, with the people invited to it.
    func people(of owned: OwnedShare) async -> (share: CKShare, people: [Person])? {
        let rootID = CKRecord.ID(recordName: owned.id, zoneID: zoneID)
        guard let root = try? await privateDB.record(for: rootID), let ref = root.share,
              let share = try? await privateDB.record(for: ref.recordID) as? CKShare else { return nil }
        let people = share.participants.filter { $0.role != .owner }.map { p -> Person in
            var name = ""
            if let c = p.userIdentity.nameComponents { name = PersonNameComponentsFormatter.localizedString(from: c, style: .default) }
            if name.isEmpty { name = p.userIdentity.lookupInfo?.emailAddress ?? p.userIdentity.lookupInfo?.phoneNumber ?? "Someone" }
            let status: String = switch p.acceptanceStatus {
            case .accepted: "Joined"
            case .pending: "Invited, not opened yet"
            case .removed: "Removed"
            default: "Declined"
            }
            return Person(id: p.userIdentity.userRecordID?.recordName ?? UUID().uuidString, name: name, status: status,
                          access: p.permission == .readWrite ? "can edit" : "can view")
        }
        return (share, people)
    }

    func stopSharing(_ owned: OwnedShare) async {
        // Forget it on this phone first, and remember that it was stopped, so it can't come back from another copy.
        model?.updateProfile { $0.shares.removeAll { $0.id == owned.id }; if !$0.removedShares.contains(owned.id) { $0.removedShares.append(owned.id) } }
        // Then delete it from iCloud. It may not be there at all (an old attempt that never connected), and that's fine.
        let id = CKRecord.ID(recordName: owned.id, zoneID: zoneID)
        _ = try? await privateDB.modifyRecords(saving: [], deleting: [id])
    }

    /// "Always share my week": refresh the snapshot of every live share. Recipients see the new version next time they open it.
    private func republishLiveShares() async throws {
        guard let model else { return }
        let profile = model.profile
        for owned in profile.shares where owned.live {
            let id = CKRecord.ID(recordName: owned.id, zoneID: zoneID)
            guard let record = try? await privateDB.record(for: id) else { continue }
            let snapshot = SharedSnapshot.make(profile: profile, level: .week, day: model.day)
            guard let data = try? JSONEncoder().encode(snapshot) else { continue }
            if let old = (record["payload"] as? CKAsset)?.fileURL, let oldData = try? (Data(contentsOf: old) as NSData).decompressed(using: .zlib) as Data,
               oldData == data { continue }
            record["day"] = snapshot.day as CKRecordValue
            record["payload"] = try asset(for: data, name: owned.id)
            _ = try await privateDB.modifyRecords(saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: true)
        }
    }

    var container_: CKContainer { container }

    // MARK: Sharing (recipient side)

    func accept(_ metadata: CKShare.Metadata) async {
        do {
            _ = try await container.accept(metadata)
            await refreshReceived()
        } catch { status = .failed(describe(error)) }
    }

    func refreshReceived() async {
        guard let zones = try? await sharedDB.allRecordZones() else { return }
        var found: [ReceivedShare] = []
        for zone in zones {
            guard let result = try? await sharedDB.recordZoneChanges(inZoneWith: zone.zoneID, since: nil) else { continue }
            for (_, outcome) in result.modificationResultsByID {
                guard case .success(let mod) = outcome, mod.record.recordType == "Share",
                      let file = (mod.record["payload"] as? CKAsset)?.fileURL, let data = try? Data(contentsOf: file),
                      let raw = try? (data as NSData).decompressed(using: .zlib) as Data,
                      let snapshot = try? JSONDecoder().decode(SharedSnapshot.self, from: raw) else { continue }
                found.append(ReceivedShare(id: mod.record.recordID.recordName, snapshot: snapshot, updated: mod.record.modificationDate ?? Date()))
            }
        }
        received = found.sorted { $0.updated > $1.updated }
    }

    // MARK: Push notifications for changes from other devices

    private func subscribeIfNeeded() async {
        let key = "mv.cloud.subscribed.v1"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        for (db, id) in [(privateDB, "mv-private"), (sharedDB, "mv-shared")] {
            let subscription = CKDatabaseSubscription(subscriptionID: id)
            let info = CKSubscription.NotificationInfo()
            info.shouldSendContentAvailable = true
            subscription.notificationInfo = info
            _ = try? await db.save(subscription)
        }
        UserDefaults.standard.set(true, forKey: key)
    }

    // MARK: Helpers

    private func loadToken() -> CKServerChangeToken? {
        guard let data = UserDefaults.standard.data(forKey: tokenKey) else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: data)
    }
    private func saveToken(_ token: CKServerChangeToken?) {
        if let token, let data = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true) {
            UserDefaults.standard.set(data, forKey: tokenKey)
        } else { UserDefaults.standard.removeObject(forKey: tokenKey) }
    }
    private func describe(_ error: Error) -> String {
        if let e = error as? CKError {
            switch e.code {
            case .notAuthenticated: return "not signed in to iCloud"
            case .networkUnavailable, .networkFailure: return "no connection"
            case .quotaExceeded: return "iCloud storage is full"
            default: return "\(e.localizedDescription) (CloudKit \(e.code.rawValue))"
            }
        }
        return error.localizedDescription
    }
}

// MARK: System invitation sheet

struct CloudSharingView: UIViewControllerRepresentable {
    let share: CKShare
    let container: CKContainer
    var onDone: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let controller = UICloudSharingController(share: share, container: container)
        controller.availablePermissions = [.allowReadOnly, .allowPrivate]
        controller.delegate = context.coordinator
        controller.modalPresentationStyle = .formSheet
        return controller
    }
    func updateUIViewController(_ controller: UICloudSharingController, context: Context) {}

    final class Coordinator: NSObject, UICloudSharingControllerDelegate {
        let onDone: () -> Void
        init(onDone: @escaping () -> Void) { self.onDone = onDone }
        func cloudSharingController(_ c: UICloudSharingController, failedToSaveShareWithError error: Error) { onDone() }
        func itemTitle(for c: UICloudSharingController) -> String? { c.share?[CKShare.SystemFieldKey.title] as? String }
        func cloudSharingControllerDidSaveShare(_ c: UICloudSharingController) { onDone() }
        func cloudSharingControllerDidStopSharing(_ c: UICloudSharingController) { onDone() }
    }
}
