import Foundation
import Observation

/// What a request is for; decides which model takes it.
enum AITask {
    case answer(LessonMode)
    case followUp
    case quiz
    case explain

    /// Writing a lesson from scratch leans on world knowledge, which the
    /// small on-device model lacks: Gemini takes it when the learner allows
    /// cloud AI.
    var prefersCloud: Bool {
        if case .answer(let mode) = self { mode.isLesson } else { false }
    }
}

/// Picks the model for each request with explicit rules, never by asking a
/// model whether it needs the cloud.
///
/// 1. Tasks that prefer the cloud go to Gemini when cloud AI is allowed.
/// 2. Everything else stays on the device when it's available and the input
///    fits its context window.
/// 3. Otherwise Gemini, when allowed; otherwise `AIError.unavailable`.
@Observable
final class AIRouter {
    /// Whether requests may leave the device. Stands in for the premium
    /// entitlement until StoreKit is wired in.
    var allowsCloud: Bool {
        didSet { defaults.set(allowsCloud, forKey: Self.allowsCloudKey) }
    }

    private(set) var onDeviceStatus: OnDeviceProvider.Status

    private let onDevice = OnDeviceProvider()
    private let cloud: GeminiProvider?
    private let defaults: UserDefaults
    private let readOnDeviceStatus: () -> OnDeviceProvider.Status
    private static let allowsCloudKey = "allowsCloudAI"

    init(
        cloud: GeminiProvider? = .fromBundle(),
        defaults: UserDefaults = .standard,
        onDeviceStatus: @escaping () -> OnDeviceProvider.Status = { OnDeviceProvider.status }
    ) {
        self.cloud = cloud
        self.defaults = defaults
        self.readOnDeviceStatus = onDeviceStatus
        self.onDeviceStatus = onDeviceStatus()
        self.allowsCloud = defaults.bool(forKey: Self.allowsCloudKey)
    }

    var isCloudConfigured: Bool { cloud != nil }

    /// Re-reads on-device availability: the model can finish downloading, or
    /// Apple Intelligence be turned on, while the app runs.
    func refreshStatus() {
        onDeviceStatus = readOnDeviceStatus()
    }

    func provider(for task: AITask, inputLength: Int) throws -> any AIProvider {
        refreshStatus()
        let cloud = allowsCloud ? self.cloud : nil
        let onDevice = onDeviceStatus == .available && inputLength <= OnDeviceProvider.inputBudget
            ? self.onDevice : nil

        if task.prefersCloud, let cloud { return cloud }
        if let onDevice { return onDevice }
        if let cloud { return cloud }
        // Too long for one on-device pass but on-device is there: it trims
        // history to its budget rather than failing.
        if onDeviceStatus == .available { return self.onDevice }
        throw AIError.unavailable
    }
}
