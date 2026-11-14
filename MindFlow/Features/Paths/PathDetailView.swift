import SwiftData
import SwiftUI

struct PathDetailView: View {
    let path: LearningPath
    @Binding var route: [PathsRoute]

    @Environment(\.modelContext) private var modelContext
    @Environment(SubscriptionStore.self) private var subscriptions
    @State private var pathToDelete: LearningPath?
    @State private var showsPaywall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                PathHeader(path: path)

                if path.practiceLanguage != nil, !subscriptions.hasPremium {
                    LanguagePremiumNotice { showsPaywall = true }
                }

                VStack(spacing: 0) {
                    let steps = path.orderedSteps
                    ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                        StepRow(
                            step: step,
                            number: index + 1,
                            status: path.status(of: step),
                            isCurrent: step === path.currentStep,
                            isLast: index == steps.count - 1,
                            onOpen: { open(step) }
                        )
                    }
                }
            }
            .padding(Theme.Spacing.page)
        }
        .readableWidth()
        .cardBackground()
        .sheet(isPresented: $showsPaywall) { PaywallView() }
        .navigationTitle(path.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("More", systemImage: "ellipsis") {
                    Picker(selection: Binding(
                        get: { path.practiceLanguage },
                        set: { path.practiceLanguage = $0 }
                    )) {
                        Text("Off").tag(PracticeLanguage?.none)
                        ForEach(PracticeLanguage.allCases) { language in
                            Text(verbatim: language.nativeName).tag(Optional(language))
                        }
                    } label: {
                        Label("Speaking practice", systemImage: "waveform")
                    }
                    .pickerStyle(.menu)
                    Button("Delete path", systemImage: "trash", role: .destructive) {
                        pathToDelete = path
                    }
                }
            }
        }
        .deletePathConfirmation(path: $pathToDelete) { path in
            route.removeAll()
            path.delete(from: modelContext)
            modelContext.saveChanges()
        }
    }

    /// Opens the step's lesson, starting it the first time.
    private func open(_ step: PathStep) {
        if let conversation = step.conversation {
            route.append(.lesson(conversation))
            return
        }
        let conversation = Conversation(title: step.title, mode: path.level, topic: path.topic)
        modelContext.insert(conversation)
        conversation.pathStep = step
        let message = Message(role: .user, text: step.title)
        modelContext.insert(message)
        message.conversation = conversation
        QuestionLog.record(message, in: modelContext)
        modelContext.saveChanges()
        route.append(.lesson(conversation))
    }
}
