import SwiftUI

/// The floating glass bar to ask a question or a follow-up.
///
/// With a `mode` binding it shows the level menu; the send button morphs out
/// of the field once there's something to send.
struct ComposeBar: View {
    @Binding var text: String
    var mode: Binding<LessonMode>?
    var placeholder: LocalizedStringKey = "Ask anything"
    var isBusy = false
    let onSend: () -> Void

    @FocusState private var isFocused: Bool
    @Namespace private var glass

    private var canSend: Bool {
        !isBusy && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(alignment: .bottom, spacing: 10) {
                if let mode {
                    modeMenu(mode)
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
        .animation(.smooth(duration: 0.25), value: canSend || isBusy)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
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

    private func send() {
        guard canSend else { return }
        isFocused = false
        onSend()
    }
}

#Preview {
    @Previewable @State var text = "How do black holes form?"
    @Previewable @State var mode = LessonMode.student
    ZStack(alignment: .bottom) {
        Color.indigo.opacity(0.2).ignoresSafeArea()
        ComposeBar(text: $text, mode: $mode) {}
    }
}
