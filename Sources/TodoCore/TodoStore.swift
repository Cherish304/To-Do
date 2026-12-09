import Darwin
import Foundation

public struct TodoItem: Codable, Equatable, Identifiable, Sendable {
  public let id: UUID
  public let title: String
  public let createdAt: Date
  public fileprivate(set) var completedAt: Date?
  public fileprivate(set) var parentID: UUID?
  public fileprivate(set) var archivedAt: Date? = nil
}

public enum TodoChange: Sendable {
  case add([String], parent: UUID? = nil)
  case setCompleted(UUID, Bool)
  case undoCompletion([TodoItem])
  case archiveCompleted(before: Date)
  case remove(UUID)
}

public enum TodoError: LocalizedError {
  case emptyTitle
  case missingTask(UUID)
  case nestedSubtask

  public var errorDescription: String? {
    switch self {
    case .emptyTitle: "Enter a title for each task."
    case .missingTask(let id): "Task \(id.uuidString) was not found."
    case .nestedSubtask: "Add subtasks to a top-level task."
    }
  }
}

/// The CLI and app share this file. Lock the read-modify-write transaction and
/// replace the JSON atomically so readers can open a complete snapshot at any time.
public struct TodoStore: Sendable {
  public let directory: URL

  public init(
    directory: URL = Self.defaultDirectory()
  ) {
    self.directory = directory
  }

  public static func defaultDirectory() -> URL {
    if let path = ProcessInfo.processInfo.environment["TO_DO_DATA_DIR"], !path.isEmpty {
      return URL(fileURLWithPath: path, isDirectory: true)
    }
    return URL.applicationSupportDirectory.appending(
      path: "To-Do/Tasks", directoryHint: .isDirectory)
  }

  public func prepareDirectory() throws {
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700]
    )
  }

  public func list() throws -> [TodoItem] {
    let data: Data
    do {
      data = try Data(contentsOf: archive)
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      return []
    }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try decoder.decode([TodoItem].self, from: data)
  }

  @discardableResult
  public func apply(_ change: TodoChange) throws -> [TodoItem] {
    let result = try applyWithSnapshot(change)
    if result.changed.isEmpty, case .setCompleted(let id, _) = change {
      return result.items.filter { $0.id == id }
    }
    return result.changed
  }

  /// Returns the committed snapshot and the affected items from the same locked transaction.
  public func applyWithSnapshot(
    _ change: TodoChange
  ) throws -> (items: [TodoItem], changed: [TodoItem]) {
    try prepareDirectory()
    let lockPath = directory.appending(path: "tasks.lock").path
    let descriptor = Darwin.open(lockPath, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
    guard descriptor >= 0 else { throw Self.fileError() }
    defer { Darwin.close(descriptor) }
    while flock(descriptor, LOCK_EX) != 0 {
      guard errno == EINTR else { throw Self.fileError() }
    }

    var tasks = try list()
    let changed: [TodoItem]
    switch change {
    case .add(let values, let parent):
      let titles = values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      guard !titles.isEmpty, titles.allSatisfy({ !$0.isEmpty }) else {
        throw TodoError.emptyTitle
      }
      if let parent {
        let index = try Self.index(of: parent, in: tasks)
        guard tasks[index].parentID == nil else { throw TodoError.nestedSubtask }
        tasks[index].completedAt = nil
        tasks[index].archivedAt = nil
      }
      let now = Date()
      changed = titles.map { TodoItem(id: UUID(), title: $0, createdAt: now, parentID: parent) }
      tasks.insert(contentsOf: changed, at: 0)
    case .setCompleted(let id, let completed):
      let index = try Self.index(of: id, in: tasks)
      if (tasks[index].completedAt != nil) == completed { return (tasks, []) }
      // Match the whole-second precision of the JSON so an undo receipt survives a read.
      let completedAt =
        completed ? Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970)) : nil
      tasks[index].completedAt = completedAt
      tasks[index].archivedAt = nil
      var affected = [tasks[index]]
      if completed {
        for child in tasks.indices
        where tasks[child].parentID == id && tasks[child].completedAt == nil {
          tasks[child].completedAt = completedAt
          affected.append(tasks[child])
        }
      } else if let parent = tasks[index].parentID {
        let parentIndex = try Self.index(of: parent, in: tasks)
        if tasks[parentIndex].completedAt != nil {
          tasks[parentIndex].completedAt = nil
          tasks[parentIndex].archivedAt = nil
          affected.append(tasks[parentIndex])
        }
      }
      changed = affected
    case .undoCompletion(let completed):
      guard let target = completed.first,
        let index = tasks.firstIndex(where: { $0.id == target.id }),
        let completedAt = target.completedAt,
        tasks[index].completedAt == completedAt,
        tasks[index].parentID == target.parentID
      else { return (tasks, []) }
      // A parent completed after its child represents a newer action.
      if let parent = target.parentID,
        tasks.contains(where: { $0.id == parent && $0.completedAt != nil })
      {
        return (tasks, [])
      }
      let affectedIDs = Set(completed.dropFirst().map(\.id))
      tasks[index].completedAt = nil
      tasks[index].archivedAt = nil
      var affected = [tasks[index]]
      for child in tasks.indices
      where affectedIDs.contains(tasks[child].id) && tasks[child].parentID == target.id
        && tasks[child].completedAt == completedAt
      {
        tasks[child].completedAt = nil
        tasks[child].archivedAt = nil
        affected.append(tasks[child])
      }
      changed = affected
    case .archiveCompleted(let cutoff):
      let archivedAt = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
      var affected: [TodoItem] = []
      for index in tasks.indices where tasks[index].isDueForArchive(by: cutoff) {
        tasks[index].archivedAt = archivedAt
        affected.append(tasks[index])
      }
      if affected.isEmpty { return (tasks, []) }
      changed = affected
    case .remove(let id):
      let index = try Self.index(of: id, in: tasks)
      changed = [tasks.remove(at: index)]
      for child in tasks.indices where tasks[child].parentID == id {
        tasks[child].parentID = nil
      }
    }
    try Self.encode(tasks).write(to: archive, options: .atomic)
    return (tasks, changed)
  }

  public static func encode(_ tasks: [TodoItem]) throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(tasks)
  }

  private var archive: URL { directory.appending(path: "tasks.json") }

  private static func index(of id: UUID, in tasks: [TodoItem]) throws -> Int {
    guard let index = tasks.firstIndex(where: { $0.id == id }) else {
      throw TodoError.missingTask(id)
    }
    return index
  }

  private static func fileError() -> POSIXError {
    POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
  }
}

extension TodoItem {
  public func isDueForArchive(by cutoff: Date) -> Bool {
    guard let completedAt, archivedAt == nil else { return false }
    return completedAt <= cutoff
  }
}
