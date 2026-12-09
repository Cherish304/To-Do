import NotchCore
import SwiftUI

/// The single surface. One frame animates between the idle bar and the open panel; the
/// window itself never resizes, only this.
struct NotchRootView: View {
    let model: NotchShellModel
    let hitBox: NotchHitBox
    /// Rechecks the pointer after the window stops receiving local move events.
    let onHoverExit: () -> Void

    @State private var idleWidth: CGFloat = 0

    private var isExpanded: Bool { model.phase == .expanded }
    private var drawsSyntheticNotch: Bool { model.geometry.cameraFrame == nil }

    private var surfaceWidth: CGFloat {
        if isExpanded { return Metrics.expandedWidth }
        return drawsSyntheticNotch ? max(idleWidth, model.geometry.hardwareWidth)
            : model.geometry.hardwareWidth
    }

    private var surfaceHeight: CGFloat {
        if isExpanded { return model.panelHeight }
        return model.geometry.cameraFrame?.height ?? ShellMetrics.idleHeight
    }

    private var cornerRadius: CGFloat {
        if isExpanded { return Metrics.expandedCornerRadius }
        return drawsSyntheticNotch ? Metrics.idleCornerRadius : 0
    }

    private var flareRadius: CGFloat {
        if isExpanded { return Metrics.expandedFlareRadius }
        return drawsSyntheticNotch ? Metrics.flareRadius : 0
    }

    var body: some View {
        ZStack(alignment: .top) {
            if drawsSyntheticNotch {
                IdleBarView(model: model, composition: model.composition, onWidth: { idleWidth = $0 })
                    .opacity(isExpanded ? 0 : 1)
                    .allowsHitTesting(!isExpanded)
            }

            if isExpanded {
                ExpandedView(model: model)
                    .environment(\.locale, AppLanguage.shared.locale)
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .opacity.animation(Motion.reduced(Motion.tap))
                    ))
            }
        }
        .frame(width: surfaceWidth, height: surfaceHeight, alignment: .top)
        .padding(.horizontal, flareRadius)
        .notchMaterial(
            isExpanded: isExpanded,
            cornerRadius: cornerRadius,
            flareRadius: flareRadius,
            drawsIdleSurface: drawsSyntheticNotch
        )
        // A pane asking the notch to acknowledge a moment. Anchored to the top because the
        // notch hangs off the top edge of the screen, so scaling from the centre would lift
        // it away from the bezel it is supposed to be part of.
        .phaseAnimator([1, ShellMetrics.pulseScale, 1], trigger: model.pulse) { view, scale in
            view.scaleEffect(scale, anchor: .top)
        } animation: { _ in
            Motion.reduced(Motion.tap)
        }
        .contentShape(
            NotchSilhouette(flareRadius: flareRadius, bottomRadius: cornerRadius)
        )
        .onContinuousHover { phase in
            switch phase {
            case .active: NotchPointer.shared.apply()
            case .ended: onHoverExit()
            }
        }
        .notchAnimation(Motion.morph, value: model.phase)
        .notchAnimation(Motion.morph, value: surfaceHeight)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { hitBox.size = $0 }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
