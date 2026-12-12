import Foundation
import Observation

/// Picks the model for each request with explicit rules, never by asking a
/// model whether it needs the cloud.
///
/// 1. With Premium, lessons go to the cloud.
/// 2. Everything else stays on the device when it's available and the input
///    fits its context window (or, with no Premium, even when it doesn't: it
///    trims history).
/// 3. Otherwise the cloud: unlimited with Premium, or from the free monthly
///    allowance.
/// 4. Otherwise `AIError.needsPremium`, or `AIError.unavailable` when cloud AI
///    is off or this device can't reach it.
///
/// Both are Apple Foundation Models: "cloud" is Private Cloud Compute, which
/// needs iOS 27 and an Apple Intelligence device.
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

    /// Set from `SubscriptionStore`.
    var hasPremium = false

    let allowance: CloudAllowance

    private(set) var onDeviceStatus: AppleModelProvider.Status

    private let onDevice = AppleModelProvider.onDevice
    private let defaults: UserDefaults
    private let readOnDeviceStatus: () -> AppleModelProvider.Status
    private let readCloudAvailable: () -> Bool
    private static let allowsCloudKey = "allowsCloudAI"

    init(
        defaults: UserDefaults = .standard,
        allowance: CloudAllowance? = nil,
        onDeviceStatus: @escaping () -> AppleModelProvider.Status = { AppleModelProvider.onDeviceStatus },
        cloudAvailable: @escaping () -> Bool = { AppleModelProvider.isPrivateCloudAvailable }
    ) {
        self.defaults = defaults
        self.allowance = allowance ?? CloudAllowance(defaults: defaults)
        self.readOnDeviceStatus = onDeviceStatus
        self.onDeviceStatus = onDeviceStatus()
        self.readCloudAvailable = cloudAvailable
        let choice = defaults.object(forKey: Self.allowsCloudKey) as? Bool
        self.allowsCloud = choice ?? false
        self.hasChosenCloud = choice != nil
    }

    /// Whether this device can use cloud AI at all, whatever the learner chose.
    var isCloudAvailable: Bool { cloud != nil }

    private var cloud: AppleModelProvider? {
        readCloudAvailable() ? .privateCloud : nil
    }

    /// Re-reads on-device availability: the model can finish downloading, or
    /// Apple Intelligence be turned on, while the app runs.
    func refreshStatus() {
        onDeviceStatus = readOnDeviceStatus()
    }

    /// Starters cost nothing to skip, so they never spend the free cloud
    /// allowance: on device, or the cloud with Premium.
    var canWriteStartersForFree: Bool {
        refreshStatus()
        return onDeviceStatus == .available || (hasPremium && allowsCloud && cloud != nil)
    }

    /// The model that explains pronunciation slips: the cloud when allowed,
    /// otherwise the device. Premium only, and never from the free allowance.
    func pronunciationProvider() throws -> AppleModelProvider {
        guard hasPremium else { throw AIError.premiumFeature }
        refreshStatus()
        if allowsCloud, let cloud { return cloud }
        if onDeviceStatus == .available { return onDevice }
        throw AIError.unavailable
    }

    /// Spends from the free allowance when it picks the cloud without Premium.
    /// `needsVision` is a photo with no text to read: only the cloud sees it.
    func provider(for task: AITask, inputLength: Int, needsVision: Bool = false) throws -> any AIProvider {
        refreshStatus()
        if needsVision {
            guard allowsCloud, let cloud else { throw AIError.imageNeedsCloud }
            if hasPremium { return cloud }
            guard allowance.remaining > 0 else { throw AIError.needsPremium }
            allowance.consume()
            return cloud
        }
        let isOnDeviceAvailable = onDeviceStatus == .available
        let fitsOnDevice = isOnDeviceAvailable && inputLength <= AppleModelProvider.onDeviceInputBudget
        let cloud = allowsCloud ? self.cloud : nil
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
        throw AIError.unavailable
    }
}
