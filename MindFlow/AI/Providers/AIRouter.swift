import Foundation
import Observation

/// Picks the model for each request with explicit rules, never by asking a
/// model whether it needs the cloud.
///
/// 1. With Premium, lessons go to Gemini.
/// 2. Everything else stays on the device when it's available and the input
///    fits its context window (or, with no Premium, even when it doesn't: it
///    trims history).
/// 3. Otherwise Gemini: unlimited with Premium, or from the free monthly
///    allowance.
/// 4. Otherwise `AIError.needsPremium`, or `AIError.unavailable` when cloud AI
///    is off or not configured.
@Observable
final class AIRouter: AIProviderSource {
    /// The learner's choice to let requests leave the device at all. Off
    /// until they've chosen: nothing is sent without their permission.
    var allowsCloud: Bool {
        didSet {
            defaults.set(allowsCloud, forKey: Self.allowsCloudKey)
            hasChosenCloud = true
        }
    }

    /// Whether the learner has said yes or no to cloud AI, here or in
    /// Settings. Until then the app asks (see `CloudConsentSheet`).
    private(set) var hasChosenCloud: Bool

    /// From the age check in `CloudConsentSheet`; `nil` until it's done.
    /// Cloud AI is only used for an adult, whatever `allowsCloud` says.
    private(set) var age: CloudAge? {
        didSet { defaults.set(age?.rawValue, forKey: Self.ageKey) }
    }

    /// Set from `SubscriptionStore`.
    var hasPremium = false

    let allowance: CloudAllowance

    private(set) var onDeviceStatus: OnDeviceProvider.Status

    private let onDevice = OnDeviceProvider()
    private let cloud: GeminiProvider?
    private let defaults: UserDefaults
    private let readOnDeviceStatus: () -> OnDeviceProvider.Status
    private static let allowsCloudKey = "allowsCloudAI"
    private static let ageKey = "cloudAge"

    init(
        cloud: GeminiProvider? = GeminiProvider(),
        defaults: UserDefaults = .standard,
        allowance: CloudAllowance? = nil,
        onDeviceStatus: @escaping () -> OnDeviceProvider.Status = { OnDeviceProvider.status }
    ) {
        self.cloud = cloud
        self.defaults = defaults
        self.allowance = allowance ?? CloudAllowance(defaults: defaults)
        self.readOnDeviceStatus = onDeviceStatus
        self.onDeviceStatus = onDeviceStatus()
        let choice = defaults.object(forKey: Self.allowsCloudKey) as? Bool
        self.allowsCloud = choice ?? false
        self.hasChosenCloud = choice != nil
        self.age = defaults.string(forKey: Self.ageKey).flatMap(CloudAge.init(rawValue:))
    }

    /// Records the age check. A minor's cloud AI is turned off for good.
    func confirmAge(_ age: CloudAge) {
        self.age = age
        if age == .minor { allowsCloud = false }
    }

    /// Whether requests may go to the cloud: allowed, and old enough.
    private var mayUseCloud: Bool { allowsCloud && age == .adult }

    /// Whether to ask about cloud AI: never asked, or allowed before there
    /// was an age check.
    var needsCloudConsent: Bool {
        isCloudConfigured && (!hasChosenCloud || (allowsCloud && age == nil))
    }

    var isCloudConfigured: Bool { cloud != nil }

    /// Re-reads on-device availability: the model can finish downloading, or
    /// Apple Intelligence be turned on, while the app runs.
    func refreshStatus() {
        onDeviceStatus = readOnDeviceStatus()
    }

    /// Starters cost nothing to skip, so they never spend the free cloud
    /// allowance: on device, or Gemini with Premium.
    var canWriteStartersForFree: Bool {
        refreshStatus()
        return onDeviceStatus == .available || (hasPremium && mayUseCloud && cloud != nil)
    }

    /// Gemini for pronunciation feedback, which only it can hear: Premium
    /// only, and never from the free allowance.
    func pronunciationProvider() throws -> GeminiProvider {
        guard mayUseCloud, let cloud else { throw age == .minor ? AIError.adultsOnly : .unavailable }
        guard hasPremium else { throw AIError.premiumFeature }
        return cloud
    }

    /// Spends from the free allowance when it picks Gemini without Premium.
    /// `needsVision` is a photo with no text to read: only Gemini can see it.
    func provider(for task: AITask, inputLength: Int, needsVision: Bool = false) throws -> any AIProvider {
        refreshStatus()
        if needsVision {
            guard mayUseCloud, let cloud else { throw age == .minor ? AIError.adultsOnly : .imageNeedsCloud }
            if hasPremium { return cloud }
            guard allowance.remaining > 0 else { throw AIError.needsPremium }
            allowance.consume()
            return cloud
        }
        let isOnDeviceAvailable = onDeviceStatus == .available
        let fitsOnDevice = isOnDeviceAvailable && inputLength <= OnDeviceProvider.inputBudget
        let cloud = mayUseCloud ? self.cloud : nil
        let unlimitedCloud = hasPremium ? cloud : nil

        if task.prefersCloud, let unlimitedCloud { return unlimitedCloud }
        if fitsOnDevice { return onDevice }
        if let unlimitedCloud { return unlimitedCloud }
        if isOnDeviceAvailable { return onDevice }
        if let cloud {
            guard allowance.remaining > 0 else { throw AIError.needsPremium }
            allowance.consume()
            return cloud
        }
        throw age == .minor ? AIError.adultsOnly : .unavailable
    }
}
