import Foundation

/// Pure state for one awake session. Input timestamps are inferred from the
/// system's idle duration and never persisted.
struct RestSession {
  static let workDuration: TimeInterval = 20 * 60
  static let idleLimit: TimeInterval = 60
  static let restDuration: TimeInterval = 20

  enum Phase: Equatable {
    case waiting
    case working(since: TimeInterval)
    case awaitingRest(remindedAt: TimeInterval)
    case rested
  }

  enum Event: Equatable {
    case none
    case reminder
    case completed
  }

  private(set) var phase = Phase.waiting
  private var lastInput: TimeInterval?

  mutating func sample(now: TimeInterval, idle: TimeInterval) -> Event {
    let input = now - idle
    let previous = lastInput
    // Allow for the small time between the system idle query and the uptime read.
    let newInput = previous.map { input > $0 + 0.05 } ?? (idle < 1)
    if previous == nil || newInput { lastInput = input }

    switch phase {
    case .waiting, .rested:
      if newInput, idle < Self.idleLimit { phase = .working(since: input) }
    case .working(let start):
      if idle >= Self.idleLimit {
        phase = .waiting
      } else if newInput, let previous, input - previous >= Self.idleLimit {
        // An event may land after the idle cutoff but before our next sample.
        phase = .working(since: input)
      } else if now - start >= Self.workDuration {
        phase = .awaitingRest(remindedAt: now)
        return .reminder
      }
    case .awaitingRest(let remindedAt):
      let quietBeforeInput =
        newInput && input - max(remindedAt, previous ?? input) >= Self.restDuration
      let quietNow = now - max(remindedAt, lastInput ?? input) >= Self.restDuration
      if quietBeforeInput || quietNow {
        phase = quietBeforeInput ? .working(since: input) : .rested
        return .completed
      }
    }
    return .none
  }
}
