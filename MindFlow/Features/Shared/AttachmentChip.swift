import SwiftUI
import UniformTypeIdentifiers

/// The file about to be sent, with a way to take it back.
struct AttachmentChip: View {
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
