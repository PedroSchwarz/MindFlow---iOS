import SwiftData
import SwiftUI

/// A lesson to read, with a follow-up to ask at the end.
struct WatchLessonView: View {
    let conversation: Conversation
    /// A question asked on this watch is answered as the lesson opens. One
    /// that synced from another device may be mid-answer there, so it waits
    /// for a tap.
    let answersOnArrival: Bool

    @Environment(WatchRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @State private var model: LessonViewModel
    @State private var speaker = PhraseSpeaker()

    init(conversation: Conversation, answersOnArrival: Bool) {
        self.conversation = conversation
        self.answersOnArrival = answersOnArrival
        _model = State(initialValue: LessonViewModel(conversation: conversation))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(conversation.orderedMessages) { message in
                    if message.role == .user {
                        question(message)
                    } else {
                        MarkdownView(text: message.text)
                    }
                }

                if let answer = model.streamingText {
                    if answer.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel("Writing the answer")
                    } else {
                        MarkdownView(text: answer)
                    }
                } else if let error = model.error {
                    failure(error)
                } else if conversation.pendingQuestion != nil {
                    Button("Get the answer", systemImage: "sparkles", action: answer)
                } else {
                    TextFieldLink(prompt: Text("Ask a follow-up")) {
                        Label("Ask a follow-up", systemImage: "text.bubble")
                            .frame(maxWidth: .infinity)
                    } onSubmit: { text in
                        model.send(text, router: router, context: modelContext)
                    }
                }
            }
            .padding(.horizontal, 6)
        }
        .navigationTitle("Lesson")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if answersOnArrival { answer() }
        }
        .onDisappear { model.cancel() }
        // A phrase to practice is read aloud; saying it back is on iPhone.
        .environment(\.openURL, OpenURLAction { url in
            guard let phrase = SpeakLinks.phrase(in: url) else { return .systemAction }
            speaker.speak(phrase, in: conversation.practiceLanguage)
            return .handled
        })
    }

    private func question(_ message: Message) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if !message.text.isEmpty {
                Text(message.text)
                    .font(.headline)
            }
            if let kind = message.attachmentKindRaw {
                Label(message.attachmentName ?? "", systemImage: kind == Attachment.Kind.pdf.rawValue ? "doc" : "photo")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.tint.opacity(0.2), in: .rect(cornerRadius: 12))
        .accessibilityAddTraits(.isHeader)
    }

    private func failure(_ error: AIError) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(error == .unavailable
                 ? String(localized: "Answers aren't available on this Apple Watch right now. You can still ask on iPhone.")
                 : error.localizedDescription)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("Try again", systemImage: "arrow.clockwise", action: answer)
        }
    }

    private func answer() {
        model.answerPendingQuestion(router: router, context: modelContext)
    }
}

#if DEBUG
#Preview {
    let container = WatchSampleData.container()
    let lesson = try? container.mainContext.fetch(FetchDescriptor<Conversation>()).first
    return NavigationStack {
        if let lesson {
            WatchLessonView(conversation: lesson, answersOnArrival: false)
        }
    }
    .environment(WatchRouter())
    .modelContainer(container)
}
#endif
