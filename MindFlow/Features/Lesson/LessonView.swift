import PDFKit
import SwiftData
import SwiftUI

struct LessonView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AIRouter.self) private var router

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
                    ErrorCard(error: error) {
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
        .safeAreaInset(edge: .bottom) {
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
            withAnimation(Theme.Motion.standard) {
                scroll.scrollTo(id: Self.streamingID, anchor: .top)
            }
        }
        .sensoryFeedback(.success, trigger: conversation.orderedMessages.count) { old, new in
            new > old && conversation.orderedMessages.last?.role == .model
        }
        .task {
            model.answerPendingQuestion(router: router, context: modelContext)
        }
        .onDisappear {
            model.cancel()
        }
    }
}

private struct MessageView: View {
    let message: Message
    let isFirst: Bool

    var body: some View {
        switch message.role {
        case .user where isFirst:
            VStack(alignment: .leading, spacing: 16) {
                if let attachment = message.attachment {
                    AttachmentPreview(attachment: attachment)
                }
                // A file sent alone shows the title the answer gave it.
                Text(message.text.isEmpty ? (message.conversation?.title ?? "") : message.text)
                    .font(.largeTitle.bold())
                    .fontDesign(.serif)
                    .textSelection(.enabled)
            }
        case .user:
            VStack(alignment: .trailing, spacing: 8) {
                if let attachment = message.attachment {
                    AttachmentPreview(attachment: attachment, maxHeight: 160)
                }
                if !message.text.isEmpty {
                    Text(message.text)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(.tint.opacity(0.14), in: .rect(cornerRadius: Theme.Radius.medium))
                        .textSelection(.enabled)
                }
            }
            .padding(.leading, 48)
            .frame(maxWidth: .infinity, alignment: .trailing)
        case .model:
            VStack(alignment: .leading, spacing: 12) {
                MarkdownView(text: message.text)
                if let source = message.source {
                    SourceBadge(source: source)
                }
            }
        }
    }
}

/// A sent photo, or a document card; tapping opens it full screen.
private struct AttachmentPreview: View {
    let attachment: Attachment
    var maxHeight: CGFloat = 260
    @State private var showsFile = false

    var body: some View {
        Button { showsFile = true } label: {
            if attachment.kind == .image, let image = UIImage(data: attachment.data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: maxHeight)
                    .clipShape(.rect(cornerRadius: Theme.Radius.medium))
            } else {
                HStack(spacing: 12) {
                    AttachmentThumbnail(attachment: attachment, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(attachment.name).font(.subheadline.weight(.semibold)).lineLimit(2)
                        Text("PDF").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(.fill.quinary, in: .rect(cornerRadius: 16))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(attachment.kind == .image ? Text("Attached photo") : Text("Attached document \(attachment.name)"))
        .fullScreenCover(isPresented: $showsFile) {
            AttachmentViewer(attachment: attachment)
        }
    }
}

/// The photo zoomable, or the PDF, full screen.
private struct AttachmentViewer: View {
    let attachment: Attachment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if attachment.kind == .image, let image = UIImage(data: attachment.data) {
                    ScrollView([.horizontal, .vertical]) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .containerRelativeFrame([.horizontal, .vertical])
                    }
                } else {
                    PDFPreview(data: attachment.data)
                        .ignoresSafeArea(edges: .bottom)
                }
            }
            .navigationTitle(attachment.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}

private struct PDFPreview: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}

private struct StreamingAnswer: View {
    let text: String
    let source: AIProviderKind?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if text.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<4, id: \.self) { line in
                        Text(String(repeating: "placeholder ", count: line == 3 ? 4 : 9))
                    }
                }
                .redacted(reason: .placeholder)
                .phaseAnimator([0.35, 0.8]) { content, opacity in
                    content.opacity(opacity)
                } animation: { _ in .easeInOut(duration: 0.9) }
            } else {
                MarkdownView(text: text)
            }
            if let source {
                SourceBadge(source: source)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Answer being written")
    }
}

private struct ErrorCard: View {
    let error: AIError
    let retry: () -> Void
    @State private var showsPaywall = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(error.localizedDescription, systemImage: error == .needsPremium ? "sparkles" : "exclamationmark.triangle")
                .foregroundStyle(.secondary)
            HStack {
                if error == .needsPremium {
                    Button("Get MindFlow Premium") { showsPaywall = true }
                        .buttonStyle(.borderedProminent)
                }
                Button("Try again", systemImage: "arrow.clockwise", action: retry)
                    .buttonStyle(.bordered)
            }
        }
        .sheet(isPresented: $showsPaywall) { PaywallView() }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quinary, in: .rect(cornerRadius: Theme.Radius.medium))
    }
}
