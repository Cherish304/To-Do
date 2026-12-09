import Foundation

public enum TodoArchivePolicy: Int, CaseIterable, Identifiable, Sendable {
  case sevenDays = 7
  case fourteenDays = 14
  case thirtyDays = 30
  case sixtyDays = 60
  case ninetyDays = 90
  case never = 0

  public var id: Self { self }

  public var retention: TimeInterval? {
    self == .never ? nil : TimeInterval(rawValue) * 86_400
  }
}
