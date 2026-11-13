import SwiftUI

/// Every topic as a card to pick or unpick, the learner's own included,
/// and a card to make a new one. Meant for a grouped background.
struct InterestsGrid: View {
    @Binding var selection: Set<String>

    @Environment(ProfileStore.self) private var profile
    @State private var editing: TopicEditor.Target?

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 12)]

    var body: some View {
        // Read through the profile, so a new or edited topic shows at once.
        let custom = profile.customTopics.map(\.topic)
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Topic.builtIns + custom) { topic in
                TopicCard(topic: topic, isSelected: selection.contains(topic.id)) {
                    withAnimation(.snappy) {
                        if selection.contains(topic.id) {
                            selection.remove(topic.id)
                        } else {
                            selection.insert(topic.id)
                        }
                    }
                }
                .contextMenu {
                    if topic.isCustom {
                        Button("Edit", systemImage: "pencil") { editing = .edit(topic.id) }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            withAnimation {
                                selection.remove(topic.id)
                                profile.deleteTopic(topic.id)
                            }
                        }
                    }
                }
            }
            NewTopicCard { editing = .new }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .sheet(item: $editing) { target in
            TopicEditor(target: target) { topic in
                // A new topic is picked right away.
                selection.insert(topic.id)
            }
        }
    }
}

/// Symbol and checkmark on top, the name below with the card's full width,
/// so long names and large text wrap instead of truncating.
private struct TopicCard: View {
    let topic: Topic
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    Image(systemName: topic.symbol)
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(topic.color))
                        .frame(width: 44, height: 44)
                        .background(isSelected ? topic.color : topic.color.opacity(0.14), in: .circle)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(topic.color) : AnyShapeStyle(.quaternary))
                        .contentTransition(.symbolEffect(.replace))
                }
                Text(topic.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(topic.color, lineWidth: isSelected ? 2 : 0)
            }
            .contentShape(.rect(cornerRadius: Theme.Radius.medium))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(topic.isCustom ? Text("Touch and hold to edit or delete") : Text(verbatim: ""))
    }
}

private struct NewTopicCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "plus")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 44, height: 44)
                    .background(.tint.opacity(0.14), in: .circle)
                Text("New topic")
                    .font(.headline)
                    .foregroundStyle(.tint)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(.tint.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            }
            .contentShape(.rect(cornerRadius: Theme.Radius.medium))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Editor

/// Names a topic and picks its icon and color.
struct TopicEditor: View {
    enum Target: Identifiable {
        case new
        case edit(String)

        var id: String {
            switch self {
            case .new: "new"
            case .edit(let id): id
            }
        }
    }

    let target: Target
    let onCreated: (CustomTopic) -> Void

    @Environment(ProfileStore.self) private var profile
    @Environment(AIRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var symbol = CustomTopic.symbols[0]
    @State private var color = TopicColor.blue
    @FocusState private var isNameFocused: Bool

    private var cleanedName: String { CustomTopic.cleaned(name) }

    private var isNew: Bool {
        if case .new = target { true } else { false }
    }

    private var isDuplicate: Bool {
        let editingID: String? = if case .edit(let id) = target { id } else { nil }
        return Topic.all.contains {
            $0.id != editingID && String(localized: $0.name).localizedCaseInsensitiveCompare(cleanedName) == .orderedSame
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: symbol)
                            .font(.title3)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(color.color, in: .circle)
                            .contentTransition(.symbolEffect(.replace))
                            .accessibilityHidden(true)
                        TextField("Topic name", text: $name)
                            .font(.headline)
                            .focused($isNameFocused)
                            .submitLabel(.done)
                            .onSubmit(save)
                            .onChange(of: name) { _, new in
                                if new.count > CustomTopic.maxNameLength {
                                    name = String(new.prefix(CustomTopic.maxNameLength))
                                }
                            }
                    }
                } footer: {
                    if isDuplicate {
                        Text("There's already a topic with this name.")
                            .foregroundStyle(.red)
                    } else {
                        Text("Anything you're curious about, like Astronomy or Coffee.")
                    }
                }

                Section("Color") {
                    HStack {
                        ForEach(TopicColor.allCases) { option in
                            Button {
                                withAnimation(.snappy) { color = option }
                            } label: {
                                Circle()
                                    .fill(option.color)
                                    .frame(width: 30, height: 30)
                                    .overlay {
                                        if option == color {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(option.name))
                            .accessibilityAddTraits(option == color ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(CustomTopic.symbols, id: \.self) { option in
                            Button {
                                withAnimation(.snappy) { symbol = option }
                            } label: {
                                Image(systemName: option)
                                    .font(.title3)
                                    .foregroundStyle(option == symbol ? AnyShapeStyle(.white) : AnyShapeStyle(color.color))
                                    .frame(width: 44, height: 44)
                                    .background(option == symbol ? color.color : color.color.opacity(0.12), in: .circle)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(option == symbol ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .navigationTitle(isNew ? "New topic" : "Edit topic")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save", systemImage: "checkmark", role: .confirm, action: save)
                        .disabled(cleanedName.isEmpty || isDuplicate)
                }
            }
            .onAppear(perform: load)
            .sensoryFeedback(.selection, trigger: symbol)
            .sensoryFeedback(.selection, trigger: color)
        }
    }

    private func load() {
        guard case .edit(let id) = target, let topic = profile.customTopics.first(where: { $0.id == id }) else {
            isNameFocused = true
            return
        }
        name = topic.name
        symbol = topic.symbol
        color = topic.color
    }

    private func save() {
        guard !cleanedName.isEmpty, !isDuplicate else { return }
        let saved: CustomTopic?
        switch target {
        case .new:
            saved = profile.addTopic(name: cleanedName, symbol: symbol, color: color)
            if let saved { onCreated(saved) }
        case .edit(let id):
            profile.updateTopic(id, name: cleanedName, symbol: symbol, color: color)
            saved = profile.customTopics.first { $0.id == id }
        }
        if let saved, saved.starters.isEmpty {
            writeStarters(for: saved)
        }
        dismiss()
    }

    /// In the background: Home just shows none for it until they're in.
    private func writeStarters(for topic: CustomTopic) {
        guard router.canWriteStartersForFree else { return }
        let router = router
        let profile = profile
        Task {
            guard let provider = try? router.provider(for: .starters, inputLength: topic.name.count),
                  let draft = try? await provider.starters(
                      instructions: Prompts.starters(languageCode: Locale.current.language.languageCode?.identifier ?? "en"),
                      topic: topic.name
                  )
            else { return }
            let starters = draft.cleaned
            if !starters.isEmpty {
                profile.setStarters(starters, for: topic.id, name: topic.name)
            }
        }
    }
}

#Preview {
    @Previewable @State var selection: Set<String> = ["music", "food"]
    ScrollView {
        InterestsGrid(selection: $selection).padding()
    }
    .background(.canvas)
    .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
    .environment(AIRouter(cloud: nil))
}
