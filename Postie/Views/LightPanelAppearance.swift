import AppKit
import SwiftUI

/// Renders a column light when the "light message panels" setting is on. The structure is the same
/// either way, so switching the setting never rebuilds the column or loses its scroll position.
///
/// A SwiftUI colour-scheme override alone doesn't reach the AppKit-backed list, so the column's
/// split-view item also gets an explicit `NSAppearance`. The sidebar never uses this modifier.
struct LightPanelAppearance: ViewModifier {
    let isOn: Bool
    @Environment(\.colorScheme) private var systemScheme

    func body(content: Content) -> some View {
        content
            // Parts of a column draw no background of their own (the list's status footer), so the dark
            // window would show through. Declared inside the override so the colour resolves light.
            .background(isOn ? Color(nsColor: .windowBackgroundColor) : Color.clear)
            .environment(\.colorScheme, isOn ? .light : systemScheme)
            .background(SplitItemAppearance(appearance: isOn ? NSAppearance(named: .aqua) : nil))
    }
}

/// Sets the appearance of the `NSSplitView` item that contains this view (nil follows the window).
private struct SplitItemAppearance: NSViewRepresentable {
    let appearance: NSAppearance?

    func makeNSView(context: Context) -> AnchorView { AnchorView() }

    func updateNSView(_ view: AnchorView, context: Context) {
        view.appearanceToApply = appearance
        view.apply()
    }

    final class AnchorView: NSView {
        var appearanceToApply: NSAppearance?

        override func viewDidMoveToSuperview() {
            super.viewDidMoveToSuperview()
            apply()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        func apply() {
            var view: NSView? = self
            while let current = view, let parent = current.superview {
                if let split = parent as? NSSplitView, split.arrangedSubviews.contains(current) {
                    current.appearance = appearanceToApply
                    return
                }
                view = parent
            }
        }
    }
}

/// Renders the whole composer window light when the "light message panels" setting is on.
struct ComposerAppearance: ViewModifier {
    let isOn: Bool

    @Environment(\.colorScheme) private var systemScheme

    func body(content: Content) -> some View {
        content
            // SwiftUI owns the scene's window appearance, so ask it too; the AppKit value alone can be reset.
            .preferredColorScheme(isOn ? .light : nil)
            .environment(\.colorScheme, isOn ? .light : systemScheme)
            .background(WindowAppearance(appearance: isOn ? NSAppearance(named: .aqua) : nil))
    }
}

/// Sets the appearance of the window this view is in (nil follows the system).
private struct WindowAppearance: NSViewRepresentable {
    let appearance: NSAppearance?

    func makeNSView(context: Context) -> AnchorView { AnchorView() }

    func updateNSView(_ view: AnchorView, context: Context) {
        view.appearanceToApply = appearance
        view.apply()
    }

    final class AnchorView: NSView {
        var appearanceToApply: NSAppearance?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        func apply() { window?.appearance = appearanceToApply }
    }
}
