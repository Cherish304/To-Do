import Darwin
import Dispatch
import NotchCore
import SwiftUI
import TodoCore

/// Keep decoding, writes and any wait on another process's lock off the UI thread.
private actor TodoDisk {
  let store = TodoStore()

  func list(archiveBefore cutoff: Date?) throws -> [TodoItem] {
    let items = try store.list()
    guard let cutoff, items.contains(where: { $0.isDueForArchive(by: cutoff) }) else {
      return items
    }
    try Task.checkCancellation()
    return try store.applyWithSnapshot(.archiveCompleted(before: cutoff)).items
  }
  func apply(_ change: TodoChange) throws -> (items: [TodoItem], changed: [TodoItem]) {
    try store.applyWithSnapshot(change)
  }

  func prepareWatch() throws -> Int32 {
    try store.prepareDirectory()
    let descriptor = Darwin.open(store.directory.path, O_EVTONLY | O_CLOEXEC)
    guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    return descriptor
  }
}

@MainActor
@Observable
public final class TodoPane: NotchPane {
  private static let expandedParentsKey = "tasks.expandedParents"
  private static let archivePolicyKey = "tasks.archivePolicy"

  public let id: PaneID = .todo
  public let contentHeight: CGFloat = 276
  public let idle = IdleSignal.inactive

  private let disk = TodoDisk()
  @ObservationIgnored private var isActive = false
  @ObservationIgnored private var settingsVisible = false
  @ObservationIgnored private var watcher: (any DispatchSourceFileSystemObject)?
  @ObservationIgnored private var watchTask: Task<Void, Never>?
  @ObservationIgnored private var refreshTask: Task<Void, Never>?
  @ObservationIgnored private var archiveTimer: Timer?

  public private(set) var items: [TodoItem] = []
  public private(set) var isSaving = false
  public var archivePolicy: TodoArchivePolicy {
    didSet {
      UserDefaults.standard.set(archivePolicy.rawValue, forKey: Self.archivePolicyKey)
      archiveTimer?.invalidate()
      if shouldWatch { refresh() }
    }
  }
  private(set) var expandedParents: Set<UUID>
  private var lastCompletion: [TodoItem] = []
  private var readError: String?
  private var writeError: String?
  public var errorMessage: String? { writeError ?? readError }
  var canUndoCompletion: Bool { !lastCompletion.isEmpty }
  private var shouldWatch: Bool { isActive || settingsVisible }

  public init() {
    let saved = UserDefaults.standard.stringArray(forKey: Self.expandedParentsKey) ?? []
    expandedParents = Set(saved.compactMap(UUID.init(uuidString:)))
    let policy = UserDefaults.standard.object(forKey: Self.archivePolicyKey) as? Int
    archivePolicy = policy.flatMap(TodoArchivePolicy.init(rawValue:)) ?? .fourteenDays
  }

  public func content() -> AnyView { AnyView(TodoPaneView(pane: self)) }

  func toggleSubtasks(of id: UUID) {
    if expandedParents.remove(id) == nil { expandedParents.insert(id) }
    saveExpandedParents()
  }

  func undoCompletion() async {
    guard canUndoCompletion else { return }
    await commit(.undoCompletion(lastCompletion))
  }

  public func activate() {
    isActive = true
    startWatching()
  }

  public func setSettingsVisible(_ visible: Bool) {
    settingsVisible = visible
    if visible {
      startWatching()
    } else {
      stopWatchingIfUnused()
    }
  }

  public func reopenArchivedTask(_ id: UUID) async {
    await commit(.setCompleted(id, false))
  }

  private func startWatching() {
    guard watcher == nil, watchTask == nil else { return }
    watchTask = Task { [weak self, disk] in
      do {
        let descriptor = try await disk.prepareWatch()
        guard !Task.isCancelled, let self else {
          Darwin.close(descriptor)
          return
        }
        self.watchTask = nil
        let source = DispatchSource.makeFileSystemObjectSource(
          fileDescriptor: descriptor, eventMask: .write, queue: .main
        )
        source.setEventHandler { [weak self] in
          Task { @MainActor in
            if self?.shouldWatch == true { self?.refresh() }
          }
        }
        source.setCancelHandler { Darwin.close(descriptor) }
        self.watcher = source
        source.activate()
        self.refresh()
      } catch {
        guard !Task.isCancelled else { return }
        self?.watchTask = nil
        self?.readError = error.localizedDescription
        self?.refresh()
      }
    }
  }

  public func deactivate() {
    isActive = false
    stopWatchingIfUnused()
  }

  private func stopWatchingIfUnused() {
    guard !shouldWatch else { return }
    watchTask?.cancel()
    watchTask = nil
    refreshTask?.cancel()
    refreshTask = nil
    watcher?.cancel()
    watcher = nil
    archiveTimer?.invalidate()
    archiveTimer = nil
  }

  @discardableResult
  func commit(_ change: TodoChange) async -> Bool {
    guard !isSaving else { return false }
    isSaving = true
    refreshTask?.cancel()
    writeError = nil
    defer {
      isSaving = false
      if shouldWatch {
        if watcher == nil, watchTask == nil { startWatching() } else { refresh() }
      }
    }
    do {
      let result = try await disk.apply(change)
      updateItems(result.items)
      switch change {
      case .setCompleted(_, true) where !result.changed.isEmpty:
        lastCompletion = result.changed
      case .undoCompletion:
        lastCompletion = []
      default:
        break
      }
      return true
    } catch {
      writeError = error.localizedDescription
      return false
    }
  }

  private func refresh() {
    guard shouldWatch, !isSaving else { return }
    refreshTask?.cancel()
    let cutoff = archivePolicy.retention.map { Date().addingTimeInterval(-$0) }
    refreshTask = Task { [weak self, disk] in
      do {
        guard !Task.isCancelled else { return }
        let items = try await disk.list(archiveBefore: cutoff)
        guard !Task.isCancelled, let self else { return }
        self.updateItems(items)
        self.scheduleArchive()
        if self.watcher != nil { self.readError = nil }
      } catch {
        guard !Task.isCancelled else { return }
        self?.readError = error.localizedDescription
      }
    }
  }

  private func scheduleArchive() {
    archiveTimer?.invalidate()
    archiveTimer = nil
    guard shouldWatch, let retention = archivePolicy.retention,
      let oldest = items.lazy.filter({ $0.archivedAt == nil }).compactMap(\.completedAt).min()
    else { return }
    let delay = max(0.05, oldest.addingTimeInterval(retention).timeIntervalSinceNow)
    let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.refresh() }
    }
    timer.tolerance = 1
    RunLoop.main.add(timer, forMode: .common)
    archiveTimer = timer
  }

  private func updateItems(_ snapshot: [TodoItem]) {
    if items != snapshot { items = snapshot }
    if let target = lastCompletion.first {
      let stillCompleted = snapshot.contains {
        $0.id == target.id && $0.completedAt == target.completedAt && $0.parentID == target.parentID
      }
      let parentCompleted = snapshot.contains { $0.id == target.parentID && $0.completedAt != nil }
      if !stillCompleted || parentCompleted { lastCompletion = [] }
    }
    if !expandedParents.isEmpty {
      let retained = expandedParents.intersection(
        snapshot.lazy.filter { $0.parentID == nil }.map(\.id))
      if expandedParents != retained {
        expandedParents = retained
        saveExpandedParents()
      }
    }
  }

  private func saveExpandedParents() {
    UserDefaults.standard.set(
      expandedParents.map(\.uuidString).sorted(), forKey: Self.expandedParentsKey)
  }
}
