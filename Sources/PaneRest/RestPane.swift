import AppKit
import CoreGraphics
import NotchCore
import SwiftUI

@MainActor
@Observable
public final class RestPane: NotchPane {
  public let id: PaneID = .rest
  public let contentHeight: CGFloat = 188
  public let idle = IdleSignal.inactive

  private(set) var reminders = 0
  private(set) var completed = 0
  private(set) var phase = RestSession.Phase.waiting

  // kCGAnyInputEventType is a CF_ENUM sentinel without a named Swift case.
  private static let allInputEvents = CGEventType(rawValue: UInt32.max)
  private static let totalsKey = "rest.dailyTotals"
  @ObservationIgnored private var session = RestSession()
  @ObservationIgnored private var day: DateInterval?
  @ObservationIgnored private var timer: Timer?
  @ObservationIgnored private var sleepObservers: [NSObjectProtocol] = []
  @ObservationIgnored private var suspended = false
  @ObservationIgnored private var reminderWindow = RestReminderWindow()
  @ObservationIgnored private var reminderDeadline: TimeInterval?
  @ObservationIgnored private var reminderDismissal: Timer?

  public init() {}

  public func content() -> AnyView { AnyView(RestPaneView(pane: self)) }

  public func start() {
    guard timer == nil else { return }
    observeSleep()
    let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
    timer.tolerance = 0.1
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
    tick()
  }

  public func stop() {
    timer?.invalidate()
    timer = nil
    suspended = false
    let center = NSWorkspace.shared.notificationCenter
    for observer in sleepObservers { center.removeObserver(observer) }
    sleepObservers.removeAll()
    resetSession()
  }

  private func tick() {
    guard !suspended else { return }
    refreshDay()
    if let eventType = Self.allInputEvents {
      let idle = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: eventType)
      let now = ProcessInfo.processInfo.systemUptime
      if idle.isFinite, idle >= 0 {
        switch session.sample(now: now, idle: idle) {
        case .none: break
        case .reminder:
          reminders += 1
          saveDay()
          beginReminder(now: now)
        case .completed:
          completed += 1
          saveDay()
        }
        if phase != session.phase { phase = session.phase }
      }
      updateReminder(now: now)
    }
  }

  private func beginReminder(now: TimeInterval) {
    reminderDeadline = now + RestSession.restDuration
    let dismissal = Timer(timeInterval: RestSession.restDuration, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.hideReminder() }
    }
    RunLoop.main.add(dismissal, forMode: .common)
    reminderDismissal = dismissal
  }

  private func updateReminder(now: TimeInterval) {
    guard let deadline = reminderDeadline else { return }
    if now >= deadline {
      hideReminder()
    } else {
      reminderWindow.show(seconds: Int((deadline - now).rounded(.up)))
    }
  }

  private func observeSleep() {
    let center = NSWorkspace.shared.notificationCenter
    sleepObservers = [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification].map {
      name in
      center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated {
          self?.suspended = name == NSWorkspace.willSleepNotification
          self?.resetSession()
        }
      }
    }
  }

  private func resetSession() {
    session = RestSession()
    phase = .waiting
    hideReminder()
  }

  private func hideReminder() {
    reminderDismissal?.invalidate()
    reminderDismissal = nil
    reminderDeadline = nil
    reminderWindow.hide()
  }

  private func refreshDay() {
    let now = Date()
    if let day, now >= day.start, now < day.end { return }
    day = Calendar.autoupdatingCurrent.dateInterval(of: .day, for: now)
    let saved = UserDefaults.standard.dictionary(forKey: Self.totalsKey)
    if let previousDay = saved?["date"] as? Date, previousDay == day?.start {
      reminders = saved?["reminders"] as? Int ?? 0
      completed = saved?["completed"] as? Int ?? 0
    } else {
      reminders = 0
      completed = 0
    }
  }

  private func saveDay() {
    guard let start = day?.start else { return }
    UserDefaults.standard.set(
      ["date": start, "reminders": reminders, "completed": completed],
      forKey: Self.totalsKey
    )
  }
}
