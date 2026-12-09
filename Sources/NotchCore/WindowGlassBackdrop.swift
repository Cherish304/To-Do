import AppKit
import SwiftUI

/// Supplies the window server's live behind-window blur to a glass surface.
/// The mask is rebuilt only when the outline or the window's size changes.
struct WindowGlassBackdrop: NSViewRepresentable {
    let notch: NotchSilhouette

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = BackdropView()
        view.appearance = NSAppearance(named: .darkAqua)
        view.blendingMode = .behindWindow
        view.material = .popover
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        (view as? BackdropView)?.setNotch(notch)
    }

    private final class BackdropView: NSVisualEffectView {
        private var notch: NotchSilhouette?

        func setNotch(_ shape: NotchSilhouette) {
            if notch?.flareRadius == shape.flareRadius,
                notch?.bottomRadius == shape.bottomRadius
            {
                return
            }
            notch = shape
            maskSize = .zero
            needsLayout = true
        }

        private var maskSize: CGSize = .zero

        override func layout() {
            super.layout()
            let size = bounds.size
            guard let notch, size.width > 0, size.height > 0, size != maskSize else { return }
            let path = notch.path(in: CGRect(origin: .zero, size: size)).cgPath
            maskImage = NSImage(size: size, flipped: true) { _ in
                guard let context = NSGraphicsContext.current?.cgContext else { return false }
                context.setFillColor(NSColor.white.cgColor)
                context.addPath(path)
                context.fillPath()
                return true
            }
            maskSize = size
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
