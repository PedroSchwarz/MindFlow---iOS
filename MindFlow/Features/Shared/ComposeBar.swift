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
    let onSend: () -> Void

    @Environment(SubscriptionStore.self) private var subscriptions
    @FocusState private var isFocused: Bool
    @Namespace private var glass
    @State private var showsPaywall = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showsPhotoPicker = false
    @State private var showsFileImporter = false
    @State private var showsCamera = false
    @State private var isPreparing = false
    @State private var attachError: String?

    private var hasAttachment: Bool { attachment?.wrappedValue != nil }

    private var canSend: Bool {
        !isBusy && !isPreparing
            && (!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hasAttachment)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isPreparing || hasAttachment {
                AttachmentChip(attachment: attachment?.wrappedValue, isPreparing: isPreparing) {
                    withAnimation(.smooth) { attachment?.wrappedValue = nil }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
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
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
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
        .alert("Couldn't attach this", isPresented: Binding(get: { attachError != nil }, set: { if !$0 { attachError = nil } })) {
            Button("OK", role: .cancel) {}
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
            .glassEffect(.regular.interactive(), in: .circle)
            .glassEffectID("attach", in: glass)
            .accessibilityLabel("Attach a photo or PDF")
        } else {
            Button {
                showsPaywall = true
            } label: {
                attachLabel
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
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
        .accessibilityLabel(Text(mode.wrappedValue.label))
    }

    private func attachPhoto(_ data: Data) {
        isPreparing = true
        Task {
            defer { isPreparing = false }
            do {
                let file = try await Attachment.image(data)
                withAnimation(.smooth) { attachment?.wrappedValue = file }
            } catch {
                attachError = error.localizedDescription
            }
        }
    }

    private func attachPDF(at url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let file = try Attachment.pdf(data, name: url.deletingPathExtension().lastPathComponent)
            withAnimation(.smooth) { attachment?.wrappedValue = file }
        } catch {
            attachError = error.localizedDescription
        }
    }

    private func send() {
        guard canSend else { return }
        isFocused = false
        onSend()
    }
}

/// The file about to be sent, with a way to take it back.
private struct AttachmentChip: View {
    let attachment: Attachment?
    let isPreparing: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if isPreparing {
                    ProgressView()
                } else if let attachment {
                    AttachmentThumbnail(attachment: attachment, size: 36)
                }
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 1) {
                Text(isPreparing ? "Reading…" : attachment?.name ?? "")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                if let attachment, !isPreparing {
                    Text(attachment.kind == .pdf ? "PDF" : attachment.needsVision ? "Photo" : "Photo with text")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if !isPreparing {
                Button("Remove", systemImage: "xmark.circle.fill", action: onRemove)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
                    .font(.title3)
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
    }
}

/// A photo's thumbnail, or a document icon.
struct AttachmentThumbnail: View {
    let attachment: Attachment
    var size: CGFloat = 44

    var body: some View {
        Group {
            if attachment.kind == .image, let image = UIImage(data: attachment.data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: size * 0.45))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.red.gradient)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.22))
        .accessibilityHidden(true)
    }
}

/// The system camera, handing back the photo taken.
private struct CameraPicker: UIViewControllerRepresentable {
    let onPhoto: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.9) {
                parent.onPhoto(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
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
