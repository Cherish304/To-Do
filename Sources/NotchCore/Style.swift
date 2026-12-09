import AppKit
import SwiftUI

/// The visual language. Panes style themselves through these, never with raw values.
///
/// The notch is always dark regardless of system appearance, because at idle it must
/// read as the hardware. There is no light variant by design.
public enum Style {

    // MARK: Colour

    public static let ink = Color(red: 0.92, green: 0.95, blue: 0.99)
    public static let inkMuted = Color(red: 0.68, green: 0.74, blue: 0.82)
    public static let inkFaint = Color(red: 0.56, green: 0.62, blue: 0.71)
    public static let panel = Color(red: 0.065, green: 0.085, blue: 0.115)

    /// Fill behind a resting control such as an inactive pill or a tile.
    public static let fill = ink.opacity(0.07)
    /// Fill behind a hovered control.
    public static let fillHover = ink.opacity(0.13)
    /// Fill behind the selected pill. Deliberately near-opaque so it reads as selected
    /// against glass without needing an accent colour.
    public static let fillActive = blueAccent
    /// Text on `fillActive`.
    public static let onActive = Color(red: 0.06, green: 0.10, blue: 0.17)

    /// Divider and dashed drop-target strokes.
    public static let hairline = ink.opacity(0.14)
    public static let dashed = ink.opacity(0.26)

    public static let blueAccent = Color(red: 0.71, green: 0.85, blue: 0.99)
    public static let dropAccent = blueAccent
    public static let notesAccent = blueAccent
    public static let danger      = Color(red: 1.00, green: 0.26, blue: 0.19)

    public static func accent(for pane: PaneID) -> Color {
        switch pane {
        case .todo, .rest: blueAccent
        case .drop:  dropAccent
        case .notes: notesAccent
        }
    }

    // MARK: Type

    public static let heading = Font.system(size: 23, weight: .semibold)
    public static let title = Font.system(size: 15, weight: .semibold)
    public static let body = Font.system(size: 13, weight: .regular)
    public static let subtitle = Font.system(size: 12, weight: .regular)
    public static let caption = Font.system(size: 11, weight: .regular)
    public static let label = Font.system(size: 11, weight: .semibold)
    public static let control = Font.system(size: 12, weight: .semibold)
    /// Anything with digits that must not jitter: timers, elapsed time, counters.
    public static let numeric = Font.system(size: 11.5, weight: .semibold, design: .rounded)
        .monospacedDigit()
    /// A compact countdown readout.
    public static let numericLarge = Font.system(size: 19, weight: .semibold, design: .rounded)
        .monospacedDigit()

    // MARK: Shape

    public static let tileRadius: CGFloat = 10
    public static let cardRadius: CGFloat = 14

    // MARK: AppKit spellings

    /// The same tokens resolved for AppKit, for a pane hosting an `NSTextView` or any
    /// other view that cannot take a SwiftUI `Font` or `Color`.
    ///
    /// These are paired with the values above by hand. Changing one means changing the
    /// other, which is the price of AppKit not speaking SwiftUI.
    @MainActor
    public enum Hosted {
        /// Pairs with `Style.body`.
        public static let body = NSFont.systemFont(ofSize: 13, weight: .regular)
        /// Inline code inside a note. Same size as `body` so a code span does not change
        /// the line height around it.
        public static let code = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        /// Markdown headings. Level 1 pairs with `Style.title`; the others step down
        /// towards `body` so a note with three heading levels still reads as one scale.
        public static func heading(_ level: Int) -> NSFont {
            switch level {
            case 1:  NSFont.systemFont(ofSize: 15, weight: .semibold)
            case 2:  NSFont.systemFont(ofSize: 13.5, weight: .semibold)
            default: NSFont.systemFont(ofSize: 12.5, weight: .semibold)
            }
        }
        /// Pairs with `Style.ink`.
        public static let ink = NSColor(red: 0.92, green: 0.95, blue: 0.99, alpha: 1)
        /// Pairs with `Style.inkMuted`.
        public static let inkMuted = NSColor(red: 0.68, green: 0.74, blue: 0.82, alpha: 1)
        /// Pairs with `Style.inkFaint`.
        public static let inkFaint = NSColor(red: 0.56, green: 0.62, blue: 0.71, alpha: 1)
        /// Pairs with `Style.fill`.
        public static let fill = ink.withAlphaComponent(0.07)
        /// Pairs with `Style.notesAccent`.
        public static let notesAccent = NSColor(red: 0.71, green: 0.85, blue: 0.99, alpha: 1)
    }
}

// MARK: - Appearance

/// How the expanded panel is dressed. The idle notch is always black regardless; this
/// only governs the open panel's surface.
public enum MaterialMode: String, CaseIterable, Sendable {
    case liquidGlass
    case gradient
    case solid

    @MainActor public var title: String {
        switch self {
        case .liquidGlass: appText("Liquid Glass", "液态玻璃")
        case .gradient: appText("Gradient", "渐变")
        case .solid: appText("Solid", "纯色")
        }
    }
}

/// The user's appearance choice, persisted and observable. The menu writes it, the shell
/// reads it, and a change re-renders the panel live.
@MainActor
@Observable
public final class Appearance {
    public static let shared = Appearance()

    private static let key = "style.material"

    public var material: MaterialMode {
        didSet { UserDefaults.standard.set(material.rawValue, forKey: Self.key) }
    }

    private init() {
        material = UserDefaults.standard.string(forKey: Self.key)
            .flatMap(MaterialMode.init(rawValue:)) ?? .solid
    }
}

/// Only the expanded surface mounts a material. A synthetic notch draws a black
/// surface at idle; a physical notch is already part of the display.
public struct NotchMaterial: ViewModifier {
    let isExpanded: Bool
    let cornerRadius: CGFloat
    let flareRadius: CGFloat
    let drawsIdleSurface: Bool

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public func body(content: Content) -> some View {
        let shape = NotchSilhouette(flareRadius: flareRadius, bottomRadius: cornerRadius)
        return content
            .clipShape(shape)
            .background {
                if isExpanded {
                    surface(shape, mode: Appearance.shared.material)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                } else if drawsIdleSurface {
                    shape.fill(.black)
                }
            }
    }

    private func surface(_ shape: NotchSilhouette, mode: MaterialMode) -> some View {
        ZStack {
            switch mode {
            case .solid:
                shape.fill(Style.panel)
            case .gradient:
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color(red: 0.19, green: 0.32, blue: 0.47), location: 0),
                            .init(color: Color(red: 0.12, green: 0.20, blue: 0.32), location: 0.44),
                            .init(color: Style.panel, location: 1),
                        ],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            case .liquidGlass:
                if reduceTransparency {
                    shape.fill(Style.panel)
                } else {
                    WindowGlassBackdrop(notch: shape)
                    // Lightly dim the sampled backdrop for the existing light text.
                    shape.fill(.black.opacity(0.23))
                    Color.clear.glassEffect(.clear, in: shape)
                }
            }
        }
        .overlay {
            shape.stroke(
                LinearGradient(
                    colors: [Style.blueAccent.opacity(0.34), Style.ink.opacity(0.08)],
                    startPoint: .top, endPoint: .bottom
                ),
                lineWidth: 1
            )
        }
        .shadow(
            color: .black.opacity(mode == .liquidGlass && !reduceTransparency ? 0.14 : 0.38),
            radius: 24,
            y: 12
        )
    }
}

public extension View {
    func notchMaterial(
        isExpanded: Bool, cornerRadius: CGFloat, flareRadius: CGFloat = 0,
        drawsIdleSurface: Bool = true
    ) -> some View {
        modifier(NotchMaterial(
            isExpanded: isExpanded, cornerRadius: cornerRadius, flareRadius: flareRadius,
            drawsIdleSurface: drawsIdleSurface
        ))
    }

    /// Standard horizontal padding for pane content.
    func paneInsets() -> some View {
        padding(.horizontal, Metrics.paneInset)
    }
}
