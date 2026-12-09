import NotchCore
import SwiftUI

struct IdleBadge: Equatable {
    let pane: PaneID
    let count: Int
}

struct IdleComposition: Equatable {
    let leading: PaneID?
    let badges: [IdleBadge]
}

/// Everything the shell views read. The controller owns one of these and mutates it from
/// the cursor monitor; the views observe it.
@MainActor
@Observable
final class NotchShellModel {
    let panes: [any NotchPane]
    var geometry: NotchGeometry
    var phase: NotchPhase = .idle
    var rotorIndex: Int = 0

    /// Bound straight to the pane host's scroll position, which makes it the single source
    /// of truth for where the panel is. A pill tap and a swipe both just write here, so the
    /// two can never fight over the same value.
    var scrollTarget: PaneID? {
        didSet {
            guard let id = scrollTarget, id != oldValue else { return }
            if phase == .expanded { setActive(id) }
            focus(id)
        }
    }

    /// The pane the notch is about: what the idle bar draws for, and where opening lands.
    ///
    /// Sticky, and remembered across launches. It moves only when the user lands on a
    /// pane; no pane may ever claim it on its own.
    private(set) var focusedID: PaneID

    /// The pane that has had `activate()` called without a matching `deactivate()`.
    private var activated: PaneID?

    private let defaults: UserDefaults
    private static let focusedKey = "shell.focusedPane"

    init(panes: [any NotchPane], geometry: NotchGeometry, defaults: UserDefaults = .standard) {
        self.panes = panes
        self.geometry = geometry
        self.defaults = defaults

        let remembered = defaults.string(forKey: Self.focusedKey).flatMap(PaneID.init(rawValue:))
        let start = remembered.flatMap { id in panes.first { $0.id == id }?.id }
            ?? panes.first?.id ?? .todo
        self.focusedID = start
        self.scrollTarget = start
    }

    var landed: PaneID { scrollTarget ?? panes.first?.id ?? .todo }

    // MARK: Panes

    var order: [PaneID] { panes.map(\.id) }

    func pane(_ id: PaneID) -> (any NotchPane)? {
        panes.first { $0.id == id }
    }

    var landedContentHeight: CGFloat {
        pane(landed)?.contentHeight ?? Metrics.defaultPaneHeight
    }

    // MARK: Focus

    /// The user landing on a pane is the only thing that moves focus. Landing back on the
    /// pane the notch is already about changes nothing.
    private func focus(_ id: PaneID) {
        guard id != focusedID else { return }
        focusedID = id
        defaults.set(id.rawValue, forKey: Self.focusedKey)
    }

    var panelHeight: CGFloat {
        Metrics.panelHeight(forContent: landedContentHeight) + ShellMetrics.pillBreathingRoom
    }

    // MARK: Idle composition

    var composition: IdleComposition {
        let focused = pane(focusedID)
        let leading: PaneID? = (focused?.idle.count ?? 0) > 0 || focusedID == .drop
            ? focusedID : nil
        let orderedPanes = panes.filter { $0.id == focusedID } + panes.filter { $0.id != focusedID }
        let badges = orderedPanes.compactMap { pane -> IdleBadge? in
            let count = pane.idle.count
            return count > 0 ? IdleBadge(pane: pane.id, count: count) : nil
        }
        return IdleComposition(leading: leading, badges: badges)
    }

    var pulse: Int { panes.reduce(0) { $0 + $1.idle.pulse } }

    // MARK: State

    func setPhase(_ next: NotchPhase) {
        guard next != phase else { return }
        let wasExpanded = phase == .expanded
        if next == .expanded {
            // Opening always lands on the focused pane.
            scrollTarget = focusedID
        }
        phase = next
        if next == .expanded {
            setActive(landed)
        } else if wasExpanded {
            setActive(nil)
        }
    }

    func land(on id: PaneID) {
        scrollTarget = id
    }

    func teardown() {
        setActive(nil)
        phase = .idle
    }

    /// `activate()` and `deactivate()` each fire exactly once per pane visit.
    private func setActive(_ id: PaneID?) {
        guard activated != id else { return }
        if let previous = activated { pane(previous)?.deactivate() }
        activated = id
        if let id { pane(id)?.activate() }
    }

    // MARK: Rotor

    /// Drives the slot machine. Started by the idle bar's `task`, so it stops the moment
    /// the bar leaves the hierarchy and never runs while the panel is open.
    func runRotor(count: Int) async {
        rotorIndex = 0
        guard count > 1 else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: Motion.rotationDwell)
            guard !Task.isCancelled else { return }
            withAnimation(Motion.reduced(Motion.rotate)) {
                rotorIndex = (rotorIndex + 1) % count
            }
        }
    }
}
