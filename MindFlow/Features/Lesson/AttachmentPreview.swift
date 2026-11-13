import SwiftUI

/// A sent photo, or a document card; tapping opens it full screen.
struct AttachmentPreview: View {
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
