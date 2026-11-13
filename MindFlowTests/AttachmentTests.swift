import Foundation
import PDFKit
import Testing
import UIKit
@testable import MindFlow

@Suite struct AttachmentTests {
    /// A white page with `text` in large black letters.
    private func photo(_ text: String, size: CGSize = CGSize(width: 2_400, height: 1_200)) -> Data {
        let renderer = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }())
        return renderer.jpegData(withCompressionQuality: 0.9) { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            (text as NSString).draw(
                in: CGRect(x: 80, y: 80, width: size.width - 160, height: size.height - 160),
                withAttributes: [.font: UIFont.systemFont(ofSize: 90), .foregroundColor: UIColor.black]
            )
        }
    }

    @Test func readsTheTextOfAPhotoAndScalesItDown() async throws {
        let file = try await Attachment.image(photo("Photosynthesis turns light into chemical energy in plants."))
        #expect(file.kind == .image)
        #expect(file.text.localizedCaseInsensitiveContains("photosynthesis"))
        #expect(!file.needsVision)
        let image = try #require(UIImage(data: file.data))
        #expect(max(image.size.width, image.size.height) <= Attachment.maxImageSide)
    }

    @Test func aPictureWithoutTextNeedsVision() async throws {
        let file = try await Attachment.image(photo(""))
        #expect(file.needsVision)
        #expect(file.describedText(limit: 100).contains("no readable text"))
    }

    @Test func readsAPDF() async throws {
        let data = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792)).pdfData { context in
            context.beginPage()
            ("The mitochondria is the powerhouse of the cell." as NSString)
                .draw(at: CGPoint(x: 72, y: 72), withAttributes: [.font: UIFont.systemFont(ofSize: 14)])
        }
        let file = try await Attachment.pdf(data, name: "Biology notes")
        #expect(file.kind == .pdf)
        #expect(file.text.contains("powerhouse"))
        #expect(file.describedText(limit: 1_000).hasPrefix("Text of the attached document \"Biology notes\""))
    }

    @Test func rejectsWhatIsntAFile() async {
        await #expect(throws: AttachmentError.self) { try await Attachment.image(Data("nope".utf8)) }
        await #expect(throws: AttachmentError.self) { try await Attachment.pdf(Data("nope".utf8), name: "x") }
    }

    @Test func longTextIsCutForTheModel() {
        let file = Attachment(kind: .pdf, data: Data(), name: "Long", text: String(repeating: "a", count: 500))
        #expect(file.describedText(limit: 100).hasSuffix("…"))
    }
}

@MainActor
@Suite struct UntitledConversationTests {
    @Test(arguments: [
        ("## The Water Cycle\nWater moves…", "The Water Cycle"),
        ("This is a **Monstera** plant. It grows…", "This is a Monstera plant"),
    ])
    func takesItsTitleFromTheFirstAnswer(answer: String, title: String) {
        let conversation = Conversation(title: "Photo", mode: .quick)
        conversation.isUntitled = true
        conversation.takeTitle(from: answer)
        #expect(conversation.title == title)
        #expect(!conversation.isUntitled)
    }

    @Test func keepsATypedTitle() {
        let conversation = Conversation(title: "Why is the sky blue?", mode: .quick)
        conversation.takeTitle(from: "## Rayleigh scattering")
        #expect(conversation.title == "Why is the sky blue?")
    }
}
