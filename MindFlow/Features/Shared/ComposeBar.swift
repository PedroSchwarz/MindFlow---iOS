import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// The floating glass bar to ask a question or a follow-up.
///
/// With a `mode` binding it shows the level menu; with an `attachment`
/// binding, a button to add a photo or PDF. The send button morphs out of
/// the field once there's something to send.
struct ComposeBar: View {
    @Binding var text: String
    var mode: Binding<LessonMode>?
    var attachment: Binding<Attachment?>?
    var placeholder: LocalizedStringKey = "Ask anything"
    var isBusy = false
    /// Set to focus the field, as when the Ask widget opens the app; the
    /// bar clears it once the field has focus.
    var focusRequest: Binding<Bool>?
    let onSend: () -> Void

    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFocused: Bool
    @Namespace private var glass
    @State private var showsPaywall = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showsPhotoPicker = false
    @State private var showsFileImporter = false
    @State private var showsCamera = false
    @State private var isPreparing = false
    @State private var attachError: String?
    @State private var showsAttachError = false

    private var hasAttachment: Bool { attachment?.wrappedValue != nil }

    private var canSend: Bool {
        !isBusy && !isPreparing
            && (!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hasAttachment)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isPreparing || hasAttachment {
                AttachmentChip(attachment: attachment?.wrappedValue, isPreparing: isPreparing) {
                    withAnimation(Theme.Motion.standard) { attachment?.wrappedValue = nil }
                }
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }

            GlassEffectContainer(spacing: 10) {
                HStack(alignment: .bottom, spacing: 10) {
                    if let mode {
                        modeMenu(mode)
                    }
                    if attachment != nil {
                        attachMenu
                    }

                    TextField(placeholder, text: $text, axis: .vertical)
                        .lineLimit(1...5)
                        .focused($isFocused)
                        .submitLabel(.send)
                        .onSubmit(send)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 13)
                        // Not interactive glass: the menus' bottom rows open over
                        // the bar, and interactive glass underneath swallows
                        // their taps. The same goes for the attach button.
                        .glassEffect(.regular, in: .rect(cornerRadius: Theme.Radius.large))
                        .glassEffectID("field", in: glass)

                    if canSend || isBusy {
                        Button(action: send) {
                            Group {
                                if isBusy {
                                    ProgressView()
                                } else {
                                    Image(systemName: "arrow.up")
                                        .font(.body.weight(.semibold))
                                }
                            }
                            .frame(width: 30, height: 30)
                        }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.circle)
                        .disabled(!canSend)
                        .glassEffectID("send", in: glass)
                        .accessibilityLabel("Send")
                    }
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: canSend || isBusy)
        .animation(.smooth(duration: 0.25), value: hasAttachment || isPreparing)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .readableBar(ReadableWidth.column + 32)
        .onChange(of: focusRequest?.wrappedValue ?? false, initial: true) { _, requested in
            guard requested else { return }
            isFocused = true
            focusRequest?.wrappedValue = false
        }
        .sheet(isPresented: $showsPaywall) { PaywallView() }
        .photosPicker(isPresented: $showsPhotoPicker, selection: $photoItem, matching: .images)
        .fileImporter(isPresented: $showsFileImporter, allowedContentTypes: [.pdf]) { result in
            if case .success(let url) = result { attachPDF(at: url) }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker { data in attachPhoto(data) }
                .ignoresSafeArea()
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    attachPhoto(data)
                }
            }
        }
        .alert("Couldn't attach this", isPresented: $showsAttachError) {
        } message: {
            Text(attachError ?? "")
        }
    }

    /// Photos and PDFs are a Premium feature: without it, the button
    /// offers Premium instead.
    @ViewBuilder
    private var attachMenu: some View {
        if subscriptions.hasPremium {
            Menu {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Take Photo", systemImage: "camera") { showsCamera = true }
                }
                Button("Photo Library", systemImage: "photo.on.rectangle") { showsPhotoPicker = true }
                Button("Choose PDF", systemImage: "doc") { showsFileImporter = true }
            } label: {
                attachLabel
            }
            .glassEffect(.regular, in: .circle)
            .glassEffectID("attach", in: glass)
            .accessibilityLabel("Attach a photo or PDF")
        } else {
            Button {
                showsPaywall = true
            } label: {
                attachLabel
            }
            .buttonStyle(.plain)
            .glassEffect(.regular, in: .circle)
            .glassEffectID("attach", in: glass)
            .accessibilityLabel("Attach a photo or PDF")
            .accessibilityHint("Photos and PDFs are part of MindFlow Premium")
        }
    }

    private var attachLabel: some View {
        Image(systemName: "paperclip")
            .font(.body.weight(.medium))
            .frame(width: 48, height: 48)
            .contentShape(.circle)
    }

    private func modeMenu(_ mode: Binding<LessonMode>) -> some View {
        Menu {
            Picker("Answer style", selection: mode) {
                ForEach(LessonMode.allCases) { option in
                    Label {
                        Text(option.label)
                    } icon: {
                        Image(systemName: option.symbol)
                    }
                    .tag(option)
                }
            }
        } label: {
            Image(systemName: mode.wrappedValue.symbol)
                .font(.body.weight(.medium))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 48, height: 48)
        }
        .glassEffect(.regular.interactive(), in: .circle)
        .glassEffectID("mode", in: glass)
        .accessibilityLabel("Answer style")
        .accessibilityValue(Text(mode.wrappedValue.label))
    }

    private func attachPhoto(_ data: Data) {
        isPreparing = true
        Task {
            defer { isPreparing = false }
            do {
                let file = try await Attachment.image(data)
                withAnimation(Theme.Motion.standard) { attachment?.wrappedValue = file }
            } catch {
                attachError = error.localizedDescription
                showsAttachError = true
            }
        }
    }

    private func attachPDF(at url: URL) {
        isPreparing = true
        Task {
            defer { isPreparing = false }
            do {
                let file = try await Attachment.pdf(at: url)
                withAnimation(Theme.Motion.standard) { attachment?.wrappedValue = file }
            } catch {
                attachError = error.localizedDescription
                showsAttachError = true
            }
        }
    }

    private func send() {
        guard canSend else { return }
        isFocused = false
        onSend()
    }
}

#Preview {
    @Previewable @State var text = "How do black holes form?"
    @Previewable @State var mode = LessonMode.student
    @Previewable @State var attachment: Attachment?
    ZStack(alignment: .bottom) {
        Color.indigo.opacity(0.2).ignoresSafeArea()
        ComposeBar(text: $text, mode: $mode, attachment: $attachment) {}
    }
    .environment(SubscriptionStore(listen: false))
}
