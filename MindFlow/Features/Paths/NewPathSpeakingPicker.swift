import SwiftUI

/// The language lessons practice speaking, or automatic.
struct NewPathSpeakingPicker: View {
    @Bindable var model: NewPathModel

    var body: some View {
        CardSection(
            title: "Speaking practice",
            footer: "For a language you want to speak, lessons mark phrases to hear and say aloud."
        ) {
            Menu {
                Picker("Speaking practice", selection: $model.practiceLanguage) {
                    Label("Automatic", systemImage: "wand.and.stars").tag(PracticeLanguage?.none)
                    Divider()
                    ForEach(PracticeLanguage.allCases) { language in
                        Text(verbatim: language.nativeName).tag(Optional(language))
                    }
                }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "waveform")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                        .frame(width: 36, height: 36)
                        .background(.tint.opacity(0.12), in: .rect(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 1) {
                        Group {
                            if let practiceLanguage = model.practiceLanguage {
                                Text(verbatim: practiceLanguage.nativeName)
                            } else {
                                Text("Automatic")
                            }
                        }
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        Text(model.practiceLanguage == nil ? "On when the goal is a language" : "Phrases to say aloud in each lesson")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(14)
                .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
                .contentShape(.rect(cornerRadius: Theme.Radius.medium))
            }
            .buttonStyle(.plain)
        }
    }
}
