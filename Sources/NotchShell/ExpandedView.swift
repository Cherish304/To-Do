import NotchCore
import SwiftUI

/// The open panel: pill row, then the horizontally paging pane host.
struct ExpandedView: View {
    let model: NotchShellModel

    /// `Metrics.paneTop` is measured from the top of the panel, so the gap under the pills
    /// is whatever is left after the pill band.
    private var pillToPaneGap: CGFloat {
        max(Metrics.paneTop - Metrics.pillRowTop - Metrics.pillRowHeight, 0)
    }

    var body: some View {
        VStack(spacing: 0) {
            PillRow(model: model)
                .frame(height: Metrics.pillRowHeight)
                .padding(.top, Metrics.pillRowTop + ShellMetrics.pillBreathingRoom)
                .padding(.bottom, pillToPaneGap)
            PaneHost(model: model)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// The navigation rail keeps all four tabs aligned to the pane content.
struct PillRow: View {
    let model: NotchShellModel

    var body: some View {
        HStack(spacing: 3) {
            ForEach(model.order) { id in
                let selected = model.landed == id
                Button {
                    withAnimation(Motion.reduced(Motion.morph)) { model.land(on: id) }
                } label: {
                    Label(id.title, systemImage: id.glyph)
                        .font(Style.control)
                        .foregroundStyle(selected ? Style.blueAccent : Style.inkMuted)
                        .frame(maxWidth: .infinity)
                        .frame(height: Metrics.pillRowHeight - 6)
                        .background {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selected ? Style.blueAccent.opacity(0.13) : .clear)
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(
                                    selected ? Style.blueAccent.opacity(0.30) : .clear, lineWidth: 1
                                )
                        }
                }
                .buttonStyle(NotchControlStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Style.panel.opacity(0.35), in: RoundedRectangle(cornerRadius: 11))
        .overlay {
            RoundedRectangle(cornerRadius: 11).strokeBorder(Style.hairline, lineWidth: 1)
        }
        .paneInsets()
    }
}

/// The pane strip, offset-driven: every pane sits in one row and the row is translated
/// so the landed pane fills the viewport, with everything else clipped away. This
/// replaced the scroll-view host (owner decision, 2026-08-12): a scroll viewport can be
/// born mispositioned, and however hard the open asserted the position it kept showing
/// the leftmost pane under another pane's selected pill. Offset math cannot be
/// mispositioned - the landed pane is shown, always - and a pane change still reads as
/// the strip sliding, never a swap. Swipes and wheel steps land through the shell's
/// wheel monitor; pills jump directly.
struct PaneHost: View {
    let model: NotchShellModel

    private var index: Int {
        model.order.firstIndex(of: model.landed) ?? 0
    }

    var body: some View {
        // Top alignment so a pane taller than the landed one hangs below the host and
        // is clipped there, never shoved up under the pill row.
        HStack(alignment: .top, spacing: 0) {
            ForEach(model.order, id: \.self) { id in
                PaneSlot(model: model, id: id)
            }
        }
        .offset(x: -CGFloat(index) * Metrics.expandedWidth)
        .frame(
            width: Metrics.expandedWidth,
            height: model.landedContentHeight,
            alignment: .topLeading
        )
        .clipped()
        .notchAnimation(Motion.morph, value: index)
        .notchAnimation(Motion.morph, value: model.landedContentHeight)
    }
}

/// Wraps a pane's own content. The `AnyView` is forced by the `NotchPane` contract and is
/// confined to the expanded path, never the idle bar.
///
/// Each slot is exactly as tall as its own pane's declared content height, not the landed
/// pane's. Squeezing every slot to the landed height centred any taller neighbour and cut
/// it off at the top; at its own height a pane always fits once it lands, and mid-swipe a
/// taller neighbour is clipped only at the bottom until the panel morphs up to meet it.
struct PaneSlot: View {
    let model: NotchShellModel
    let id: PaneID

    private var height: CGFloat {
        model.pane(id)?.contentHeight ?? Metrics.defaultPaneHeight
    }

    var body: some View {
        Group {
            if let pane = model.pane(id) {
                pane.content()
            } else {
                Color.clear
            }
        }
        .frame(width: Metrics.expandedWidth, height: height, alignment: .top)
        .allowsHitTesting(model.landed == id)
        .accessibilityHidden(model.landed != id)
        .notchAnimation(Motion.morph, value: height)
    }
}
