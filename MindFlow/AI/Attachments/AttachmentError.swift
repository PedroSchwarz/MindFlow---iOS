import Foundation
import UIKit
import Vision

enum AttachmentError: LocalizedError {
    case unreadable, tooLarge

    var errorDescription: String? {
        switch self {
        case .unreadable: String(localized: "Couldn't open this file.")
        case .tooLarge: String(localized: "This PDF is too large. Try one under 15 MB.")
        }
    }
}
