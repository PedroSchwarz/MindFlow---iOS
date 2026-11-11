import Foundation
import Observation

/// The iCloud key-value store, as far as the profile uses it; faked in tests.
nonisolated protocol CloudKeyValueStore: AnyObject {
    func string(forKey key: String) -> String?
    func array(forKey key: String) -> [Any]?
    func bool(forKey key: String) -> Bool
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
    func synchronize() -> Bool
}

extension NSUbiquitousKeyValueStore: CloudKeyValueStore {}

/// The learner's name, interests and whether they finished onboarding.
///
/// Kept in `UserDefaults` and mirrored to the iCloud key-value store, which
/// syncs in seconds, unlike SwiftData's CloudKit sync. On a new device or
/// after a reinstall, the profile arrives from iCloud while onboarding is
/// showing, and the app moves past it.
@Observable
final class ProfileStore {
    private(set) var name: String
    /// Catalog order.
    private(set) var interestIDs: [String]
    private(set) var hasOnboarded: Bool

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cloud: (any CloudKeyValueStore)?
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    enum Key {
        static let name = "profile.name"
        static let interests = "profile.interests"
        static let onboarded = "profile.onboarded"
    }

    init(
        defaults: UserDefaults = .standard,
        cloud: (any CloudKeyValueStore)? = NSUbiquitousKeyValueStore.default,
        notificationCenter: NotificationCenter = .default
    ) {
        self.defaults = defaults
        self.cloud = cloud
        name = defaults.string(forKey: Key.name) ?? ""
        interestIDs = defaults.stringArray(forKey: Key.interests) ?? []
        hasOnboarded = defaults.bool(forKey: Key.onboarded)

        guard let cloud else { return }
        observer = notificationCenter.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.pullFromCloud() }
        }
        _ = cloud.synchronize()
        if hasOnboarded, !cloud.bool(forKey: Key.onboarded) {
            // A profile made before iCloud was reachable: share it now.
            pushToCloud()
        } else {
            pullFromCloud()
        }
    }

    var interests: [Topic] { Topic.ordered(interestIDs) }

    var displayName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    func completeOnboarding(name: String, interestIDs: some Sequence<String>) {
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.interestIDs = Topic.ordered(interestIDs).map(\.id)
        hasOnboarded = true
        save()
    }

    func update(name: String) {
        self.name = name
        save()
    }

    /// Keeps at least one interest: an empty selection is ignored.
    func update(interestIDs: some Sequence<String>) {
        let ordered = Topic.ordered(interestIDs).map(\.id)
        guard !ordered.isEmpty else { return }
        self.interestIDs = ordered
        save()
    }

    /// Back to a fresh install, here and in iCloud.
    func reset() {
        name = ""
        interestIDs = []
        hasOnboarded = false
        for key in [Key.name, Key.interests, Key.onboarded] {
            defaults.removeObject(forKey: key)
            cloud?.removeObject(forKey: key)
        }
    }

    /// Adopts the profile from iCloud, once it's a finished one.
    func pullFromCloud() {
        guard let cloud, cloud.bool(forKey: Key.onboarded) else { return }
        name = cloud.string(forKey: Key.name) ?? name
        interestIDs = (cloud.array(forKey: Key.interests) as? [String]).map { Topic.ordered($0).map(\.id) } ?? interestIDs
        hasOnboarded = true
        saveLocally()
    }

    private func save() {
        saveLocally()
        pushToCloud()
    }

    private func saveLocally() {
        defaults.set(name, forKey: Key.name)
        defaults.set(interestIDs, forKey: Key.interests)
        defaults.set(hasOnboarded, forKey: Key.onboarded)
    }

    private func pushToCloud() {
        guard let cloud else { return }
        cloud.set(name, forKey: Key.name)
        cloud.set(interestIDs, forKey: Key.interests)
        cloud.set(hasOnboarded, forKey: Key.onboarded)
    }
}
