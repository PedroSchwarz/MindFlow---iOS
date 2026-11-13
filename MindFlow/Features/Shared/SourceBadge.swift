import SwiftUI

/// Says where an answer was written, so the privacy story is visible.
struct SourceBadge: View {
    let source: AIProviderKind

    var body: some View {
        Label {
            Text(source == .onDevice ? "On device" : "Gemini")
        } icon: {
            Image(systemName: source == .onDevice ? "iphone" : "cloud")
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .labelStyle(.titleAndIcon)
        .accessibilityLabel(source == .onDevice ? Text("Written on this device") : Text("Written by Gemini in the cloud"))
    }
}
