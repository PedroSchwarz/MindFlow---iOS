import Foundation
import Observation

/// The iCloud key-value store, as far as the profile uses it; faked in tests.
nonisolated protocol CloudKeyValueStore: AnyObject {
    func string(forKey key: String) -> String?
    func array(forKey key: String) -> [Any]?
    func data(forKey key: String) -> Data?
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
    /// Oldest first.
    private(set) var customTopics: [CustomTopic] = [] {
        didSet { TopicCatalog.setCustom(customTopics) }
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cloud: (any CloudKeyValueStore)?
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    enum Key {
        static let name = "profile.name"
        static let interests = "profile.interests"
        static let onboarded = "profile.onboarded"
        static let customTopics = "profile.customTopics"
    }

    init(
        defaults: UserDefaults = .standard,
        cloud: (any CloudKeyValueStore)? = NSUbiquitousKeyValueStore.default,
        notificationCenter: NotificationCenter = .default
    ) {
        self.defaults = defaults
        self.cloud = cloud
        name = defaults.string(forKey: Key.name) ?? ""
        // In the catalog before the interests: they're ordered through it.
        let topics = Self.decodeTopics(defaults.data(forKey: Key.customTopics))
        TopicCatalog.setCustom(topics)
        interestIDs = defaults.stringArray(forKey: Key.interests) ?? []
        hasOnboarded = defaults.bool(forKey: Key.onboarded)
        customTopics = topics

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

    // MARK: Custom topics

    /// Adds a topic and picks it as an interest.
    @discardableResult
    func addTopic(name: String, symbol: String, color: TopicColor) -> CustomTopic? {
        let topic = CustomTopic(name: name, symbol: symbol, color: color)
        guard !topic.name.isEmpty else { return nil }
        customTopics.append(topic)
        interestIDs = Topic.ordered(interestIDs + [topic.id]).map(\.id)
        save()
        return topic
    }

    /// A new name drops its starters: they were written for the old one.
    func updateTopic(_ id: String, name: String, symbol: String, color: TopicColor) {
        guard let index = customTopics.firstIndex(where: { $0.id == id }) else { return }
        let cleaned = CustomTopic.cleaned(name)
        guard !cleaned.isEmpty else { return }
        var topic = customTopics[index]
        if topic.name != cleaned { topic.starters = [] }
        topic.name = cleaned
        topic.symbol = symbol
        topic.color = color
        customTopics[index] = topic
        save()
    }

    /// Keeps the starters only while the topic still has the name they were
    /// written for.
    func setStarters(_ starters: [String], for id: String, name: String) {
        guard let index = customTopics.firstIndex(where: { $0.id == id }),
              customTopics[index].name == name
        else { return }
        customTopics[index].starters = starters
        save()
    }

    /// Lessons on it stay; they just show no topic.
    func deleteTopic(_ id: String) {
        customTopics.removeAll { $0.id == id }
        interestIDs.removeAll { $0 == id }
        save()
    }

    private static func decodeTopics(_ data: Data?) -> [CustomTopic] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([CustomTopic].self, from: data)) ?? []
    }

    private var encodedTopics: Data? { try? JSONEncoder().encode(customTopics) }

    /// Back to a fresh install, here and in iCloud.
    func reset() {
        name = ""
        interestIDs = []
        hasOnboarded = false
        customTopics = []
        for key in [Key.name, Key.interests, Key.onboarded, Key.customTopics] {
            defaults.removeObject(forKey: key)
            cloud?.removeObject(forKey: key)
        }
    }

    /// Adopts the profile from iCloud, once it's a finished one.
    func pullFromCloud() {
        guard let cloud, cloud.bool(forKey: Key.onboarded) else { return }
        name = cloud.string(forKey: Key.name) ?? name
        if let data = cloud.data(forKey: Key.customTopics) {
            customTopics = Self.decodeTopics(data)
        }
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
        defaults.set(encodedTopics, forKey: Key.customTopics)
    }

    private func pushToCloud() {
        guard let cloud else { return }
        cloud.set(name, forKey: Key.name)
        cloud.set(interestIDs, forKey: Key.interests)
        cloud.set(hasOnboarded, forKey: Key.onboarded)
        cloud.set(encodedTopics, forKey: Key.customTopics)
    }
}
