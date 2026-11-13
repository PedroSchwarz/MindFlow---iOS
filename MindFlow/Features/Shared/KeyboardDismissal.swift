import SwiftUI
import UIKit

extension View {
    /// Tapping anywhere outside a text field or text view ends editing, so
    /// the keyboard goes away. Applied once at the root: sheets and full
    /// screen covers share the window, so they get it too.
    ///
    /// SwiftUI has no app-wide way to do this, and a tap gesture on each
    /// screen would swallow taps meant for its buttons, so a window-level
    /// recognizer that lets every touch through does it instead.
    func dismissesKeyboardOnTapOutside() -> some View {
        background(KeyboardDismissalInstaller())
    }
}

/// An empty view that adds the recognizer to its window once it's in one.
private struct KeyboardDismissalInstaller: UIViewRepresentable {
    func makeUIView(context: Context) -> InstallerView { InstallerView() }
    func updateUIView(_ uiView: InstallerView, context: Context) {}

    final class InstallerView: UIView {
        private let recognizer = KeyboardDismissalRecognizer()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            recognizer.view?.removeGestureRecognizer(recognizer)
            window?.addGestureRecognizer(recognizer)
        }
    }
}

/// Ends editing on a tap outside text input, without cancelling the tap:
/// a button tapped while typing still works.
private final class KeyboardDismissalRecognizer: UITapGestureRecognizer, UIGestureRecognizerDelegate {
    init() {
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(endEditing))
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    @objc private func endEditing() {
        view?.endEditing(true)
    }

    /// Taps on a field (or inside one, like its clear button) keep it editing.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var view = touch.view
        while let current = view {
            if current is UITextField || current is UITextView || current is UISearchBar {
                return false
            }
            view = current.superview
        }
        return true
    }

    /// Never blocks scrolling, swipes or other taps.
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }
}
