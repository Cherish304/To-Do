import SwiftUI

/// The panes available in the notch.
public enum PaneID: String, CaseIterable, Identifiable, Sendable {
    case todo, notes, drop, rest

    public var id: String { rawValue }

    @MainActor public var title: String {
        switch self {
        case .todo: appText("Tasks", "待办")
        case .drop: appText("Drop", "暂存")
        case .notes: appText("Notes", "笔记")
        case .rest: appText("Rest", "休息")
        }
    }

    /// SF Symbol shown in the idle bar when this pane is the focused identity.
    public var glyph: String {
        switch self {
        case .todo: "checkmark.circle"
        case .drop:  "square.stack.3d.up"
        case .notes: "pencil.and.scribble"
        case .rest: "eye"
        }
    }
}

/// A pane's visible count and optional acknowledgement on the closed notch.
public struct IdleSignal: Equatable, Sendable {
    public let count: Int
    public let pulse: Int

    public init(count: Int, pulse: Int = 0) {
        self.count = count
        self.pulse = pulse
    }

    public static let inactive = IdleSignal(count: 0)
}

/// Implemented once per feature module. The shell owns everything else.
///
/// Conformers must be `@MainActor` and `@Observable` so the shell re-renders when
/// `idle` or `contentHeight` changes.
@MainActor
public protocol NotchPane: AnyObject {
    var id: PaneID { get }

    /// Height this pane wants for its content area, excluding the pill row and padding.
    /// The panel animates its total height to match. Keep it stable; changing it on every
    /// keystroke will make the panel breathe.
    var contentHeight: CGFloat { get }

    /// What this pane wants shown while the notch is closed.
    var idle: IdleSignal { get }

    /// The expanded content. Sized to the full panel width; use `Metrics.paneInset`
    /// for horizontal padding rather than inventing your own.
    @ViewBuilder func content() -> AnyView

    /// Called when the pane scrolls into view. Start observers and timers here.
    func activate()

    /// Called when the pane scrolls away or the notch closes. Stop anything expensive.
    /// Anything that must keep running while closed belongs in a service, not here.
    func deactivate()
}

public extension NotchPane {
    func activate() {}
    func deactivate() {}
}
