@preconcurrency import DeclaredAgeRange
import SwiftUI

/// Asks once, before anything leaves the device, whether requests may go to
/// cloud AI. Apple requires explicit permission before personal data is
/// shared with a third-party AI, so this names the provider and what's sent.
/// The choice can be changed in Settings.
///
/// Allowing it checks the learner is an adult first, as Gemini's terms
/// require: from the age range the system shares, or else their birth month
/// and year. A minor stays on device.
struct CloudConsentSheet: View {
    @Environment(AIRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestAgeRange) private var requestAgeRange
    @State private var step = Step.initial
    @State private var isCheckingAge = false

    private enum Step: String {
        case intro, birthDate, tooYoung

        /// Launch with `-ConsentStep birthDate` (DEBUG) to open on that step.
        static var initial: Step {
            #if DEBUG
            UserDefaults.standard.string(forKey: "ConsentStep").flatMap(Step.init(rawValue:)) ?? .intro
            #else
            .intro
            #endif
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .intro: intro
                case .birthDate:
                    BirthDateForm { month, year in
                        decide(CloudAge(birthMonth: month, birthYear: year))
                    }
                case .tooYoung: tooYoung
                }
            }
            .background(.canvas)
            .animation(.smooth, value: step)
        }
        // A choice is needed: swiping it away would leave it unanswered.
        .interactiveDismissDisabled()
    }

    private var intro: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 14) {
                    Image(systemName: "cloud.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text("Use cloud AI?")
                        .font(.title.bold())
                    Text("MindFlow answers on your device whenever it can. Full lessons, photos, pronunciation feedback and questions your device can't handle are sent to Google's Gemini to be answered.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 0) {
                    FeatureRow(
                        symbol: "text.bubble",
                        title: "Only what's needed",
                        detail: "Just the conversation you're in, with any photo, PDF or recording you add. Never your name, Apple Account or location."
                    )
                    Divider().padding(.vertical, 16)
                    FeatureRow(
                        symbol: "lock.shield",
                        title: "Not used for training",
                        detail: "Google doesn't use your requests to train its models."
                    )
                    Divider().padding(.vertical, 16)
                    FeatureRow(
                        symbol: "gearshape",
                        title: "Your choice",
                        detail: "Without it, MindFlow works on your device only. Change it any time in Settings."
                    )
                }
                .card()

                Link("Read the Privacy Policy", destination: AppLinks.privacy)
                    .font(.subheadline.weight(.medium))
            }
            .padding(Theme.Spacing.page)
        }
        .safeAreaBar(edge: .bottom) {
            VStack(spacing: 10) {
                Button {
                    Task { await allow() }
                } label: {
                    Text("Allow Cloud AI")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .opacity(isCheckingAge ? 0 : 1)
                        .overlay { if isCheckingAge { ProgressView() } }
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(isCheckingAge)
                Button("Use On-Device Only") { useOnDevice() }
                    .font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.bottom, 8)
        }
    }

    private var tooYoung: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "iphone")
                    .font(.largeTitle)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text("MindFlow will use your device")
                    .font(.title.bold())
                Text("Cloud AI is only for adults, so everything MindFlow does for you stays on this device.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.page)
        }
        .safeAreaBar(edge: .bottom) {
            Button {
                router.confirmAge(.minor)
                dismiss()
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.bottom, 8)
        }
    }

    /// Asks the system for an age range first; when it can't or won't say,
    /// asks for a birth date.
    private func allow() async {
        if let age = router.age {
            decide(age)
            return
        }
        isCheckingAge = true
        defer { isCheckingAge = false }
        if case .sharing(let range)? = try? await requestAgeRange(ageGates: CloudAge.minimum),
           let age = CloudAge(lowerBound: range.lowerBound, upperBound: range.upperBound) {
            decide(age)
        } else {
            step = .birthDate
        }
    }

    private func decide(_ age: CloudAge) {
        switch age {
        case .adult:
            router.confirmAge(.adult)
            router.allowsCloud = true
            dismiss()
        case .minor:
            step = .tooYoung
        }
    }

    private func useOnDevice() {
        router.allowsCloud = false
        dismiss()
    }
}

#Preview {
    CloudConsentSheet()
        .environment(AIRouter(cloud: nil))
}
