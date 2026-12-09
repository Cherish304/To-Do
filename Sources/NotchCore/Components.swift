import AppKit
import SwiftUI

/// Shared controls. Panes use these so every button in the app reacts identically.

public struct NotchControlStyle: ButtonStyle {
    public enum Emphasis { case primary, quiet }

    private let emphasis: Emphasis

    public init(_ emphasis: Emphasis = .quiet) {
        self.emphasis = emphasis
    }

    public func makeBody(configuration: Configuration) -> some View {
        Surface(configuration: configuration, emphasis: emphasis)
    }

    private struct Surface: View {
        let configuration: Configuration
        let emphasis: Emphasis

        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false

        private var background: Color {
            if emphasis == .primary {
                return isEnabled ? Style.blueAccent.opacity(configuration.isPressed ? 0.82 : 1)
                    : Style.fill
            }
            return isEnabled && (configuration.isPressed || isHovered) ? Style.fillHover : .clear
        }

        var body: some View {
            configuration.label
                .foregroundStyle(emphasis == .primary && isEnabled ? Style.onActive : Style.inkMuted)
                .background(background, in: RoundedRectangle(cornerRadius: 8))
                .scaleEffect(configuration.isPressed && isEnabled ? 0.97 : 1)
                .contentShape(RoundedRectangle(cornerRadius: 8))
                .modifier(PointerOnHover(enabled: isEnabled))
                .onHover { isHovered = $0 }
                .notchAnimation(Motion.tap, value: configuration.isPressed)
                .notchAnimation(Motion.tap, value: isHovered)
        }
    }
}

/// The shared icon-only control used by pane toolbars.
public struct NotchButton: View {
    private let symbol: String
    private let size: CGFloat
    private let isSelected: Bool
    private let action: () -> Void

    public init(
        _ symbol: String,
        size: CGFloat = 15,
        isSelected: Bool = false,
        action: @escaping () -> Void
    ) {
        self.symbol = symbol
        self.size = size
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .frame(width: size + 14, height: size + 14)
        }
        .buttonStyle(NotchControlStyle(isSelected ? .primary : .quiet))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public struct PaneHeading<Trailing: View>: View {
    private let title: String
    private let trailing: Trailing

    public init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: Metrics.spacingSnug) {
            Text(title)
                .font(Style.heading)
                .tracking(-0.65)
                .foregroundStyle(Style.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Metrics.spacingSnug)
            trailing
        }
        .frame(minHeight: 28)
    }
}

/// A rounded surface used for list rows, file chips and tiles.
public struct NotchTile<Content: View>: View {
    private let content: Content
    private var interactive: Bool

    @State private var hovering = false

    public init(interactive: Bool = true, @ViewBuilder content: () -> Content) {
        self.interactive = interactive
        self.content = content()
    }

    public var body: some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: Style.tileRadius, style: .continuous)
                    .fill(hovering && interactive ? Style.fillHover : Style.fill)
            )
            .modifier(PointerOnHover(enabled: interactive))
            .onHover { hovering = interactive && $0 }
            .notchAnimation(Motion.tap, value: hovering)
    }
}

public extension View {
    /// The pointing hand every clickable control shows on hover. Anything that reacts to
    /// a tap wears this, so the cursor alone says what is a button and what is not.
    func notchPointer() -> some View {
        modifier(PointerOnHover(enabled: true))
    }
}

/// Every haptic in TopNotch comes from here, so the whole app speaks one touch
/// language on a Force Touch trackpad. Only things being carried are felt (owner
/// decision, 2026-08-27): a click when something is picked up, a tick when it crosses
/// into a new place, a click when it lands. Hovering and pressing are silent; a tick on
/// every button made the app feel busy under the finger. Nothing plays when the user
/// has switched it off.
@MainActor
public enum NotchHaptics {
    private static let key = "notch.haptics"

    public static var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    /// A card coming off the grid.
    public static func lift() { perform(.levelChange) }
    /// A carried thing crossing into a new place: a card into a new slot, a file drag
    /// arriving over the notch.
    public static func snap() { perform(.alignment) }
    /// A carried thing landing: a card in its slot, files on the shelf.
    public static func drop() { perform(.generic) }

    private static func perform(_ pattern: NSHapticFeedbackManager.FeedbackPattern) {
        guard isEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
}

/// One arbiter for the cursor. SwiftUI delivers the hover exits and entries caused by
/// one mouse move in no fixed order, so a control's exit can land after its neighbour's
/// entry, and "arrow on exit" would wipe the neighbour's hand. Every hovered control
/// reports in and the cursor follows the count, whichever callback ran last.
///
/// The cursor is only ours while the notch panel is the key window, which the shell
/// arranges whenever the panel is open. `pointerStyle` and cursor rects were tried and
/// are inert here: both need a key window too, and neither survives the panel's
/// hover-driven lifecycle.
@MainActor
public final class NotchPointer {
    public static let shared = NotchPointer()

    private var hands = Set<UUID>()

    private init() {}

    fileprivate func enter(_ id: UUID) {
        hands.insert(id)
        apply()
    }

    fileprivate func leave(_ id: UUID) {
        hands.remove(id)
        apply()
    }

    /// Sets the cursor from the current count. The shell also calls this on every pointer
    /// move over the open panel, so a control that vanished under the pointer without an
    /// exit cannot leave a stale hand behind.
    public func apply() {
        (hands.isEmpty ? NSCursor.arrow : NSCursor.pointingHand).set()
    }

    /// The panel closed: nothing is hovered any more.
    public func reset() {
        hands.removeAll()
        NSCursor.arrow.set()
    }
}

private struct PointerOnHover: ViewModifier {
    let enabled: Bool
    @State private var id = UUID()
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                guard enabled, inside != hovering else { return }
                hovering = inside
                inside ? NotchPointer.shared.enter(id) : NotchPointer.shared.leave(id)
            }
            .onDisappear {
                guard hovering else { return }
                hovering = false
                NotchPointer.shared.leave(id)
            }
    }
}

/// The uppercase label used above values and sections.
public struct NotchLabel: View {
    private let text: String
    public init(_ text: String) { self.text = text }

    public var body: some View {
        Text(text)
            .font(Style.label)
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(Style.inkFaint)
    }
}

/// The circular countdown for a rest reminder.
public struct NotchRing: View {
    private let value: Double
    private let size: CGFloat
    private let lineWidth: CGFloat
    private let tint: Color

    public init(value: Double, size: CGFloat, lineWidth: CGFloat, tint: Color = Style.blueAccent) {
        self.value = min(max(value, 0), 1)
        self.size = size
        self.lineWidth = lineWidth
        self.tint = tint
    }

    public var body: some View {
        // The stroke straddles the path, so without this inset half the line width
        // hangs outside the frame and whatever contains the ring shaves its top.
        ZStack {
            Circle().stroke(Style.ink.opacity(0.16), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: value)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .frame(width: size, height: size)
        .notchAnimation(Motion.ambient, value: value)
    }
}
