import SwiftUI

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
                            .accessibilityLabel(Text(CustomTopic.symbolName(option)))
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

private extension CustomTopic {
    /// For VoiceOver, like `TopicColor.name`.
    static func symbolName(_ symbol: String) -> LocalizedStringResource {
        switch symbol {
        case "book": "Book"
        case "books.vertical": "Books"
        case "text.book.closed": "Closed book"
        case "globe": "Globe"
        case "globe.americas": "Americas"
        case "atom": "Atom"
        case "flask": "Flask"
        case "function": "Function"
        case "brain": "Brain"
        case "chevron.left.forwardslash.chevron.right": "Code"
        case "iphone": "Phone"
        case "airplane": "Airplane"
        case "leaf": "Leaf"
        case "tree": "Tree"
        case "pawprint": "Paw print"
        case "mountain.2": "Mountains"
        case "figure.run": "Running"
        case "soccerball": "Soccer ball"
        case "basketball": "Basketball"
        case "figure.mind.and.body": "Meditation"
        case "sparkles": "Sparkles"
        case "paintpalette": "Palette"
        case "paintbrush": "Paintbrush"
        case "camera": "Camera"
        case "theatermasks": "Theater masks"
        case "pianokeys": "Piano keys"
        case "puzzlepiece": "Puzzle piece"
        case "heart": "Heart"
        case "dollarsign.circle": "Money"
        case "building.columns": "Bank"
        case "chart.line.uptrend.xyaxis": "Chart"
        case "scalemass": "Scale"
        case "car": "Car"
        case "map": "Map"
        case "fork.knife": "Fork and knife"
        case "cup.and.saucer": "Cup"
        default: "Icon"
        }
    }
}
