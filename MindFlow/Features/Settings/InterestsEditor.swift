import SwiftUI

/// Picks which topics Home and lessons lean on; at least one stays picked.
struct InterestsEditor: View {
    @Environment(ProfileStore.self) private var profile
    @State private var selection: Set<String> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                InterestsGrid(selection: $selection)
                Text("Keep at least one. Starter questions on Home come from these.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(Theme.Spacing.page)
        }
        .cardBackground()
        .navigationTitle("Interests")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: profile.interestIDs, initial: true) { _, ids in selection = Set(ids) }
        .onChange(of: selection) { _, ids in
            if ids != Set(profile.interestIDs) { profile.update(interestIDs: ids) }
        }
    }
}
