import SwiftData
import SwiftUI

struct LessonView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AIRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model: LessonViewModel
    @State private var followUp = ""
    @State private var followUpFile: Attachment?
    @State private var showsQuiz = false
    @State private var scroll = ScrollPosition()
    @State private var practicePhrase: PracticePhrase?

    private struct PracticePhrase: Identifiable {
        let phrase: String
        let language: PracticeLanguage
        var id: String { phrase }
    }

    private static let streamingID = "streaming"

    init(conversation: Conversation) {
        _model = State(initialValue: LessonViewModel(conversation: conversation))
    }

    private var conversation: Conversation { model.conversation }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                ForEach(Array(conversation.orderedMessages.enumerated()), id: \.element.id) { index, message in
                    MessageView(message: message, isFirst: index == 0)
                        .id(message.id)
                }

                if let text = model.streamingText {
                    StreamingAnswer(text: text, source: model.streamingSource)
                        .id(Self.streamingID)
                }

                if let error = model.error {
                    LessonErrorCard(error: error) {
                        model.answerPendingQuestion(router: router, context: modelContext)
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .scrollTargetLayout()
        }
        .scrollPosition($scroll)
        .readableWidth()
        .navigationTitle(conversation.mode.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Quiz", systemImage: "checklist") { showsQuiz = true }
                    .disabled(!model.canQuiz)
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: Prompts.transcript(conversation.orderedMessages)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .disabled(model.isGenerating)
            }
        }
        .safeAreaBar(edge: .bottom) {
            ComposeBar(
                text: $followUp,
                attachment: $followUpFile,
                placeholder: "Ask a follow-up",
                isBusy: model.isGenerating
            ) {
                model.send(followUp, attachment: followUpFile, router: router, context: modelContext)
                followUp = ""
                followUpFile = nil
            }
        }
        .fullScreenCover(isPresented: $showsQuiz) {
            QuizView(conversation: conversation)
        }
        .environment(\.openURL, OpenURLAction { url in
            guard let phrase = SpeakLinks.phrase(in: url) else { return .systemAction }
            // A phrase written before the path's language was turned off
            // still reads in a sensible voice.
            let language = conversation.practiceLanguage
                ?? PracticeLanguage(tag: Locale.current.language.languageCode?.identifier) ?? .english
            practicePhrase = PracticePhrase(phrase: phrase, language: language)
            return .handled
        })
        .sheet(item: $practicePhrase) { practice in
            PhrasePracticeView(phrase: practice.phrase, language: practice.language)
        }
        .onChange(of: model.answerStarted) {
            // Read the new answer from its top while it streams in, rather
            // than chasing its last line.
            withAnimation(reduceMotion ? nil : Theme.Motion.standard) {
                scroll.scrollTo(id: Self.streamingID, anchor: .top)
            }
        }
        .sensoryFeedback(.success, trigger: conversation.orderedMessages.count) { old, new in
            new > old && conversation.orderedMessages.last?.role == .model
        }
        .onChange(of: conversation.orderedMessages.count) { old, new in
            // Said once when the answer is complete, not as each word arrives.
            guard new > old, conversation.orderedMessages.last?.role == .model else { return }
            AccessibilityNotification.Announcement(String(localized: "Answer ready")).post()
        }
        .task {
            model.answerPendingQuestion(router: router, context: modelContext)
        }
        .onDisappear {
            model.cancel()
        }
    }
}
