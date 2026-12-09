import AppKit
import SwiftUI

/// Every size and inset in the app. Panes must not invent their own spacing.
public enum Metrics {

    // MARK: Idle

    /// Height of the idle bar. Slightly taller than the hardware notch so content
    /// sitting in the shoulders is not cramped against the bottom edge.
    public static let idleHeight: CGFloat = 38

    public static let slotSpacing: CGFloat = 8

    /// Fixed width of the rotating right slot. Items slide through it vertically,
    /// so the notch width must not jitter as values change.
    public static let rotorWidth: CGFloat = 58
    public static let rotorHeight: CGFloat = 16

    public static let idleGlyphSize: CGFloat = 15

    // MARK: Expanded

    public static let expandedWidth: CGFloat = 520
    public static let expandedCornerRadius: CGFloat = 32
    public static let idleCornerRadius: CGFloat = 17

    /// Concave top-corner fillets where the surface meets the screen edge. They grow
    /// with the open morph so the flare keeps its proportion against the panel.
    public static let flareRadius: CGFloat = 8
    public static let expandedFlareRadius: CGFloat = 15

    /// Vertical band occupied by the pill row, measured from the top of the panel.
    public static let pillRowTop: CGFloat = 44
    public static let pillRowHeight: CGFloat = 34

    /// Where the horizontally scrolling pane host begins.
    public static let paneTop: CGFloat = 90
    public static let paneBottom: CGFloat = 20
    public static let paneInset: CGFloat = 28

    /// Fallback panel height if a pane does not state a preference.
    public static let defaultPaneHeight: CGFloat = 208

    // MARK: Inside a pane
    //
    // The scale panes lay themselves out on. Before these existed every pane defined a
    // private layout enum and the four drifted apart, which is exactly what a design
    // system is for. Anything that does not fit one of these is a gap worth reporting
    // rather than a local constant.

    /// Between a label and the value it describes.
    public static let spacingTight: CGFloat = 4
    /// Between controls in a row, and between a glyph and its text.
    public static let spacingSnug: CGFloat = 8
    /// Between stacked blocks inside a pane. The default when unsure.
    public static let spacing: CGFloat = 12
    /// Between a pane's major sections, e.g. a header and the list under it.
    public static let spacingLoose: CGFloat = 18

    /// Vertical gap between rows in a list. Smaller than `spacing` because a row already
    /// carries its own internal padding from `NotchTile`.
    public static let listRowSpacing: CGFloat = 6

    /// Blur radius that hides text while leaving its shape and width readable. Used for a
    /// private note's redacted title, where the width bucket is the only thing the file
    /// discloses. One value so nothing is redacted more weakly somewhere else.
    public static let redactionBlur: CGFloat = 3.4

    /// Panel height for a given pane content height.
    public static func panelHeight(forContent height: CGFloat) -> CGFloat {
        paneTop + height + paneBottom
    }
}

/// Where the notch physically is on a given screen, and what to do on screens without one.
public struct NotchGeometry: Equatable, Sendable {
    public let screenFrame: CGRect
    /// The physical camera housing in screen coordinates, when available.
    public let cameraFrame: CGRect?

    /// The width to reserve in the drawn notch on physical and synthetic displays.
    public var hardwareWidth: CGFloat { cameraFrame?.width ?? 200 }

    public init(screenFrame: CGRect, cameraFrame: CGRect? = nil) {
        self.screenFrame = screenFrame
        self.cameraFrame = cameraFrame
    }

    public static let synthetic = NotchGeometry(screenFrame: .zero)

    public static func measure(_ screen: NSScreen) -> NotchGeometry {
        let screenFrame = screen.frame
        let depth = screen.safeAreaInsets.top
        guard depth > 0,
              let left = screen.auxiliaryTopLeftArea,
              let right = screen.auxiliaryTopRightArea,
              left.maxX < right.minX
        else { return NotchGeometry(screenFrame: screenFrame) }

        // The auxiliary areas mark the actual boundaries even when a display
        // has an odd-sized cutout whose center falls between screen points.
        let cameraFrame = CGRect(
            x: left.maxX, y: screenFrame.maxY - depth,
            width: right.minX - left.maxX, height: depth
        )
        return NotchGeometry(screenFrame: screenFrame, cameraFrame: cameraFrame)
    }

    /// The screen the notch should live on: the one with a real notch, else the main screen.
    public static func preferredScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main
    }
}
