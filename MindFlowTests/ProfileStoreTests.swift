import Foundation
import Testing
@testable import MindFlow

@Suite struct ProfileStoreTests {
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
    func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
    func removeObject(forKey key: String) { values[key] = nil }
    func synchronize() -> Bool { true }
}
