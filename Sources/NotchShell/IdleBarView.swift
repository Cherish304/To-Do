import NotchCore
import SwiftUI

/// Keep the camera housing clear and show note and shelf counts on the shoulder.
struct IdleBarView: View {
    let model: NotchShellModel
    let composition: IdleComposition
    let onWidth: (CGFloat) -> Void

    var body: some View {
        HStack(spacing: 0) {
            if let pane = composition.leading {
                Image(systemName: pane.glyph)
                    .font(Style.numeric)
                    .foregroundStyle(Style.accent(for: pane))
                    .frame(width: Metrics.idleGlyphSize, height: Metrics.idleGlyphSize)
                    .padding(.horizontal, ShellMetrics.idleShoulderPadding)
            }
            Color.clear.frame(width: model.geometry.hardwareWidth)
            if !composition.badges.isEmpty {
                rotor
                    .padding(.horizontal, ShellMetrics.idleShoulderPadding)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxHeight: .infinity)
        .notchAnimation(Motion.slot, value: composition)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { onWidth($0) }
        .task(id: model.phase == .expanded ? 0 : composition.badges.count) {
            guard model.phase != .expanded else { return }
            await model.runRotor(count: composition.badges.count)
        }
    }

    private var rotor: some View {
        let index = min(model.rotorIndex, composition.badges.count - 1)
        return ZStack {
            ForEach(Array(composition.badges.enumerated()), id: \.element.pane) { offset, badge in
                HStack(spacing: ShellMetrics.itemSpacing) {
                    Image(systemName: badge.pane.glyph)
                        .foregroundStyle(Style.accent(for: badge.pane))
                    Text(badge.count, format: .number)
                        .foregroundStyle(Style.ink)
                        .lineLimit(1)
                }
                .font(Style.numeric)
                .frame(width: Metrics.rotorWidth, height: Metrics.rotorHeight)
                .offset(y: CGFloat(offset - index) * Metrics.rotorHeight)
            }
        }
        .frame(width: Metrics.rotorWidth, height: Metrics.rotorHeight)
        .clipped()
        .notchAnimation(Motion.rotate, value: index)
    }
}
