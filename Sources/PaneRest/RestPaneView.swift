import AppKit
import NotchCore
import SwiftUI

struct RestPaneView: View {
  let pane: RestPane

  private var status: String {
    switch pane.phase {
    case .waiting: appText("Waiting for input", "等待键鼠操作")
    case .working: appText("Tracking active time", "正在计时")
    case .awaitingRest: appText("Waiting for 20 seconds without input", "等待连续 20 秒无操作")
    case .rested: appText("Break complete. Activity starts a new session.", "休息已完成，下一次操作开始计时")
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Metrics.spacing) {
      PaneHeading(appText("Rest", "休息")) {
        Text(appText("Today", "今天")).font(Style.label).foregroundStyle(Style.inkMuted)
      }
      HStack(spacing: 0) {
        counter(
          appText("Breaks completed", "完成休息"), value: pane.completed, symbol: "checkmark.circle",
          color: Style.blueAccent)
        Rectangle()
          .fill(Style.hairline)
          .frame(width: 1, height: 44)
          .accessibilityHidden(true)
        counter(
          appText("Reminders", "提醒次数"), value: pane.reminders, symbol: "bell", color: Style.ink)
      }
      .background(Style.fill, in: RoundedRectangle(cornerRadius: Style.cardRadius))
      .overlay {
        RoundedRectangle(cornerRadius: Style.cardRadius).strokeBorder(Style.hairline)
      }
      Label(status, systemImage: "eye")
        .font(Style.control)
        .foregroundStyle(Style.blueAccent)
      Text(
        appText(
          "Look away for 20 seconds after 20 minutes of use. A minute without input resets the timer.",
          "使用 20 分钟后提醒远眺 20 秒。连续 60 秒无操作会结束本轮计时。")
      )
      .font(Style.caption)
      .foregroundStyle(Style.inkMuted)
    }
    .paneInsets()
  }

  private func counter(_ title: String, value: Int, symbol: String, color: Color) -> some View {
    VStack(alignment: .leading, spacing: Metrics.spacingTight) {
      Text(value, format: .number)
        .font(.system(size: 28, weight: .semibold).monospacedDigit())
        .foregroundStyle(color)
      Label(title, systemImage: symbol)
        .font(Style.label)
        .foregroundStyle(Style.inkMuted)
    }
    .padding(.vertical, 10)
    .padding(.horizontal, 15)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

/// A passive corner alert. It can be seen while working in another app
/// without changing focus or interrupting a click.
@MainActor
final class RestReminderWindow {
  private static let size = CGSize(width: 276, height: 82)
  fileprivate static let cornerRadius: CGFloat = 17
  private var panel: NSPanel?
  private var countdown: RestCountdown?

  func show(seconds: Int) {
    if let countdown {
      if countdown.seconds != seconds { countdown.seconds = seconds }
      return
    }

    guard let screen = NSScreen.main else { return }
    let area = screen.visibleFrame
    let frame = CGRect(
      x: area.maxX - Self.size.width - 16, y: area.maxY - Self.size.height - 12,
      width: Self.size.width, height: Self.size.height
    )
    let panel = NSPanel(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false
    )
    panel.level = .statusBar
    panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
    panel.appearance = NSAppearance(named: .darkAqua)
    panel.backgroundColor = .clear
    panel.isOpaque = false
    panel.hasShadow = true
    panel.ignoresMouseEvents = true
    panel.hidesOnDeactivate = false

    let countdown = RestCountdown(seconds: seconds)
    let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    let content = NSHostingView(
      rootView: RestReminderView(countdown: countdown, reduceTransparency: reduceTransparency)
    )
    if reduceTransparency {
      panel.contentView = content
    } else {
      let glass = NSGlassEffectView()
      glass.style = .clear
      glass.cornerRadius = Self.cornerRadius
      glass.contentView = content
      panel.contentView = glass
    }
    self.countdown = countdown
    self.panel = panel
    panel.orderFrontRegardless()
  }

  func hide() {
    panel?.orderOut(nil)
    panel = nil
    countdown = nil
  }
}

@MainActor
@Observable
private final class RestCountdown {
  var seconds: Int

  init(seconds: Int) {
    self.seconds = seconds
  }
}

private struct RestReminderView: View {
  let countdown: RestCountdown
  let reduceTransparency: Bool

  var body: some View {
    HStack(spacing: 12) {
      ZStack {
        Circle().fill(Style.blueAccent.opacity(0.13))
        Image(systemName: "eye")
          .font(.system(size: 17, weight: .medium))
          .foregroundStyle(Style.blueAccent)
      }
      .frame(width: 38, height: 38)
      .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 3) {
        Text(appText("Time to look away", "该远眺了"))
          .font(.system(size: 16, weight: .semibold))
          .foregroundStyle(.primary)
        Text(appText("Look into the distance\nGive your eyes a break", "看向远处\n让眼睛休息一下"))
          .font(Style.caption)
          .foregroundStyle(.secondary)
      }
      .shadow(color: .black.opacity(0.65), radius: 2, y: 1)
      Spacer(minLength: 0)
      RestCountdownView(countdown: countdown)
    }
    .padding(.horizontal, 16)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background {
      if reduceTransparency {
        RoundedRectangle(cornerRadius: RestReminderWindow.cornerRadius).fill(Style.panel)
      }
    }
  }
}

private struct RestCountdownView: View {
  let countdown: RestCountdown

  var body: some View {
    let seconds = countdown.seconds
    ZStack {
      NotchRing(
        value: Double(seconds) / RestSession.restDuration, size: 39, lineWidth: 2
      )
      Text(seconds, format: .number)
        .font(Style.numeric)
        .foregroundStyle(Style.blueAccent)
        .shadow(color: .black.opacity(0.65), radius: 2, y: 1)
    }
    .accessibilityLabel(appText("\(seconds) seconds left", "剩余 \(seconds) 秒"))
  }
}
