import Foundation
import Testing
@testable import MindFlow

// Serialized: profiles share the global topic catalog.
@Suite(.serialized) struct ProfileStoreTests {
    let defaults: UserDefaults
    let cloud = FakeCloudStore()
    let center = NotificationCenter()

    init() {
        let suite = "ProfileStoreTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    private func makeStore(cloud: FakeCloudStore? = nil) -> ProfileStore {
        ProfileStore(defaults: defaults, cloud: cloud ?? self.cloud, notificationCenter: center)
    }

    @Test func startsWithoutAProfile() {
        let store = makeStore()
        #expect(!store.hasOnboarded)
        #expect(store.name.isEmpty)
        #expect(store.interestIDs.isEmpty)
    }

    @Test func completingOnboardingSavesLocallyAndToICloud() {
        let store = makeStore()
        store.completeOnboarding(name: "  Ada ", interestIDs: ["food", "technology", "unknown"])

        #expect(store.hasOnboarded)
        #expect(store.name == "Ada")
        #expect(store.interestIDs == ["technology", "food"], "catalog order, unknown ids dropped")

        let reopened = ProfileStore(defaults: defaults, cloud: nil)
        #expect(reopened.hasOnboarded)
        #expect(reopened.interestIDs == ["technology", "food"])

        #expect(cloud.bool(forKey: ProfileStore.Key.onboarded))
        #expect(cloud.string(forKey: ProfileStore.Key.name) == "Ada")
    }

    @Test func adoptsAFinishedProfileFromICloudOnLaunch() {
        cloud.set("Grace", forKey: ProfileStore.Key.name)
        cloud.set(["music"], forKey: ProfileStore.Key.interests)
        cloud.set(true, forKey: ProfileStore.Key.onboarded)

        let store = makeStore()

        #expect(store.hasOnboarded)
        #expect(store.name == "Grace")
        #expect(store.interestIDs == ["music"])
    }

    @Test func adoptsAProfileThatArrivesWhileOnboarding() {
        let store = makeStore()
        #expect(!store.hasOnboarded)

        cloud.set("Grace", forKey: ProfileStore.Key.name)
        cloud.set(["gaming"], forKey: ProfileStore.Key.interests)
        cloud.set(true, forKey: ProfileStore.Key.onboarded)
        center.post(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil)

        #expect(store.hasOnboarded)
        #expect(store.name == "Grace")
        #expect(ProfileStore(defaults: defaults, cloud: nil).hasOnboarded, "saved locally too")
    }

    @Test func ignoresAnUnfinishedProfileFromICloud() {
        let store = makeStore()
        cloud.set("Half", forKey: ProfileStore.Key.name)
        center.post(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil)

        #expect(!store.hasOnboarded)
        #expect(store.name.isEmpty)
    }

    @Test func sharesALocalProfileICloudDoesNotHaveYet() {
        ProfileStore(defaults: defaults, cloud: nil)
            .completeOnboarding(name: "Ada", interestIDs: ["health"])

        _ = makeStore()

        #expect(cloud.bool(forKey: ProfileStore.Key.onboarded))
        #expect(cloud.array(forKey: ProfileStore.Key.interests) as? [String] == ["health"])
    }

    @Test func keepsAtLeastOneInterest() {
        let store = makeStore()
        store.completeOnboarding(name: "Ada", interestIDs: ["health"])

        store.update(interestIDs: [])
        #expect(store.interestIDs == ["health"])

        store.update(interestIDs: ["movies", "health"])
        #expect(store.interestIDs == ["health", "movies"])
    }

    // MARK: Custom topics

    @Test func addingATopicPicksItAndSyncsIt() throws {
        let store = makeStore()
        store.completeOnboarding(name: "Ana", interestIDs: ["music"])
        let topic = try #require(store.addTopic(name: "  Coffee   brewing ", symbol: "cup.and.saucer", color: .orange))

        #expect(topic.name == "Coffee brewing")
        #expect(store.interestIDs == ["music", topic.id], "built-ins first, then custom")
        #expect(Topic.find(topic.id)?.promptName == "Coffee brewing")
        #expect(cloud.data(forKey: ProfileStore.Key.customTopics) != nil)

        let reopened = makeStore()
        #expect(reopened.customTopics.map(\.name) == ["Coffee brewing"])
        #expect(reopened.interests.map(\.id) == ["music", topic.id])
    }

    @Test func blankNamesAreIgnored() {
        let store = makeStore()
        #expect(store.addTopic(name: "   ", symbol: "book", color: .blue) == nil)
        #expect(store.customTopics.isEmpty)
    }

    @Test func renamingDropsStartersWrittenForTheOldName() throws {
        let store = makeStore()
        let topic = try #require(store.addTopic(name: "Coffee", symbol: "cup.and.saucer", color: .orange))
        store.setStarters(["Why is espresso bitter?"], for: topic.id, name: "Coffee")
        #expect(store.customTopics.first?.starters == ["Why is espresso bitter?"])

        store.updateTopic(topic.id, name: "Coffee", symbol: "leaf", color: .green)
        #expect(store.customTopics.first?.starters.count == 1, "same name keeps them")

        store.updateTopic(topic.id, name: "Tea", symbol: "leaf", color: .green)
        #expect(store.customTopics.first?.starters.isEmpty == true)
        store.setStarters(["Late answer for Coffee"], for: topic.id, name: "Coffee")
        #expect(store.customTopics.first?.starters.isEmpty == true, "starters for an old name are dropped")
    }

    @Test func deletingATopicUnpicksIt() throws {
        let store = makeStore()
        store.completeOnboarding(name: "Ana", interestIDs: ["music"])
        let topic = try #require(store.addTopic(name: "Coffee", symbol: "cup.and.saucer", color: .orange))
        store.deleteTopic(topic.id)
        #expect(store.customTopics.isEmpty)
        #expect(store.interestIDs == ["music"])
        #expect(Topic.find(topic.id) == nil)
    }

    @Test func customTopicsArriveFromICloud() throws {
        let other = makeStore()
        other.completeOnboarding(name: "Ana", interestIDs: ["music"])
        let topic = try #require(other.addTopic(name: "Coffee", symbol: "cup.and.saucer", color: .orange))

        let suite = "ProfileStoreTests-\(UUID().uuidString)"
        let fresh = ProfileStore(defaults: UserDefaults(suiteName: suite)!, cloud: cloud, notificationCenter: center)
        #expect(fresh.customTopics.map(\.id) == [topic.id])
        #expect(fresh.interests.map(\.id) == ["music", topic.id])
    }

    @Test func resetClearsBothStores() {
        let store = makeStore()
        store.completeOnboarding(name: "Ada", interestIDs: ["health"])

        store.reset()

        #expect(!store.hasOnboarded)
        #expect(!cloud.bool(forKey: ProfileStore.Key.onboarded))
        #expect(!ProfileStore(defaults: defaults, cloud: nil).hasOnboarded)
    }
}

final class FakeCloudStore: CloudKeyValueStore {
    private var values: [String: Any] = [:]

    func string(forKey key: String) -> String? { values[key] as? String }
    func array(forKey key: String) -> [Any]? { values[key] as? [Any] }
    func data(forKey key: String) -> Data? { values[key] as? Data }
    func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
    func removeObject(forKey key: String) { values[key] = nil }
    func synchronize() -> Bool { true }
}
