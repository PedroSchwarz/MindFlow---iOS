import Foundation
import Observation

/// What a request is for; decides which model takes it.
enum AITask {
    case answer(LessonMode)
    case followUp
    case quiz
    case explain
    case plan
    case starters

    /// Writing a lesson or planning a path from scratch leans on world
    /// knowledge, which the small on-device model lacks: Gemini takes them
    /// for Premium learners.
    var prefersCloud: Bool {
        switch self {
        case .answer(let mode): mode.isLesson
        case .plan: true
        default: false
        }
    }
}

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
final class AIRouter {
    /// The learner's choice to let requests leave the device at all.
    var allowsCloud: Bool {
        didSet { defaults.set(allowsCloud, forKey: Self.allowsCloudKey) }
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
        self.allowsCloud = defaults.object(forKey: Self.allowsCloudKey) as? Bool ?? true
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
        return onDeviceStatus == .available || (hasPremium && allowsCloud && cloud != nil)
    }

    /// Gemini for pronunciation feedback, which only it can hear: Premium
    /// only, and never from the free allowance.
    func pronunciationProvider() throws -> GeminiProvider {
        guard allowsCloud, let cloud else { throw AIError.unavailable }
        guard hasPremium else { throw AIError.premiumFeature }
        return cloud
    }

    /// Spends from the free allowance when it picks Gemini without Premium.
    /// `needsVision` is a photo with no text to read: only Gemini can see it.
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
        let fitsOnDevice = isOnDeviceAvailable && inputLength <= OnDeviceProvider.inputBudget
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
