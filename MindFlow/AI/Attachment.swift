import Foundation
import PDFKit
import UIKit
import Vision

/// A photo or PDF sent with a question, with the text read from it on the
/// device. The on-device model only reads text; Gemini also sees the file.
nonisolated struct Attachment: Equatable, Sendable {
    enum Kind: String, Sendable {
        case image, pdf
    }

    let kind: Kind
    let data: Data
    let name: String
    /// Read on the device: Vision for photos, PDFKit for documents.
    let text: String

    var mimeType: String { kind == .image ? "image/jpeg" : "application/pdf" }

    /// Photos are scaled to this on their longer side: plenty to read, and
    /// small enough to send and sync.
    static let maxImageSide: CGFloat = 1_600
    /// Gemini takes up to 20 MB in a request.
    static let maxPDFSize = 15_000_000
    /// Kept from a long document, for the on-device model and follow-ups.
    static let maxTextLength = 20_000
    /// Less text than this and a photo is a picture, not a page: only
    /// Gemini can make sense of it.
    static let minReadableText = 40

    /// A photo whose words can't carry the question.
    var needsVision: Bool { kind == .image && text.count < Self.minReadableText }

    /// Scales and compresses the photo, then reads its text. Off the main
    /// actor: a full-size photo takes a noticeable moment to redraw.
    @concurrent
    static func image(_ data: Data, name: String = String(localized: "Photo")) async throws -> Attachment {
        guard let image = UIImage(data: data) else { throw AttachmentError.unreadable }
        let scaled = image.scaled(toFit: maxImageSide)
        guard let jpeg = scaled.jpegData(compressionQuality: 0.8) else { throw AttachmentError.unreadable }
        let text = (try? await recognizeText(in: jpeg)) ?? ""
        return Attachment(kind: .image, data: jpeg, name: name, text: String(text.prefix(maxTextLength)))
    }

    /// Reads a PDF the learner picked, which may sit outside the sandbox.
    @concurrent
    static func pdf(at url: URL) async throws -> Attachment {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        return try await pdf(data, name: url.deletingPathExtension().lastPathComponent)
    }

    /// Off the main actor: a long document takes a while to read through.
    @concurrent
    static func pdf(_ data: Data, name: String) async throws -> Attachment {
        guard data.count <= maxPDFSize else { throw AttachmentError.tooLarge }
        guard let document = PDFDocument(data: data) else { throw AttachmentError.unreadable }
        let text = (document.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return Attachment(kind: .pdf, data: data, name: name, text: String(text.prefix(maxTextLength)))
    }

    private static func recognizeText(in data: Data) async throws -> String {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let observations = try await request.perform(on: data)
        return observations
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// How the file is described to a model that can't see it.
    func describedText(limit: Int) -> String {
        let label = kind == .image ? "Text read from the attached photo" : "Text of the attached document \"\(name)\""
        guard !text.isEmpty else { return "(The learner attached a \(kind == .image ? "photo" : "document") with no readable text.)" }
        let body = text.count > limit ? String(text.prefix(limit)) + "…" : text
        return "\(label):\n\(body)"
    }
}

enum AttachmentError: LocalizedError {
    case unreadable, tooLarge

    var errorDescription: String? {
        switch self {
        case .unreadable: String(localized: "Couldn't open this file.")
        case .tooLarge: String(localized: "This PDF is too large. Try one under 15 MB.")
        }
    }
}

private extension UIImage {
    nonisolated func scaled(toFit side: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > side else { return self }
        let scale = side / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
