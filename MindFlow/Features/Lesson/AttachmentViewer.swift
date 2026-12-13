import PDFKit
import SwiftUI

/// The photo zoomable, or the PDF, full screen.
struct AttachmentViewer: View {
    let attachment: Attachment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if attachment.kind == .image, let image = UIImage(data: attachment.data) {
                    ScrollView([.horizontal, .vertical]) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .containerRelativeFrame([.horizontal, .vertical])
                            .accessibilityLabel("Attached photo")
                    }
                } else {
                    PDFPreview(data: attachment.data)
                        .ignoresSafeArea(edges: .bottom)
                }
            }
            .navigationTitle(attachment.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}
