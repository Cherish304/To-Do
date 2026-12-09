import NotchCore
import SwiftUI
import TodoCore

struct TodoPaneView: View {
  let pane: TodoPane
  @State private var draft = ""
  @State private var childDraft = ""
  @State private var parent: TodoItem?
  @State private var showsCompleted = false
  @FocusState private var composerHasFocus: Bool

  private enum ListRow: Identifiable {
    case task(TodoItem)
    case completedHeader(Int)

    enum ID: Hashable {
      case task(UUID, completed: Bool)
      case completedHeader
    }

    var id: ID {
      switch self {
      case .task(let item): .task(item.id, completed: item.completedAt != nil)
      case .completedHeader: .completedHeader
      }
    }
  }

  private var input: Binding<String> { parent == nil ? $draft : $childDraft }
  private var canAdd: Bool {
    !pane.isSaving && !input.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Metrics.spacing) {
      header
      composer
      if let message = pane.errorMessage {
        Label(message, systemImage: "exclamationmark.circle")
          .font(Style.subtitle)
          .foregroundStyle(Style.danger)
          .lineLimit(2)
          .help(message)
      }
      if pane.items.allSatisfy({ $0.archivedAt != nil }) {
        emptyState
      } else {
        tasks
      }
    }
    .paneInsets()
  }

  private var header: some View {
    let openCount = pane.items.lazy.filter { $0.completedAt == nil }.count
    return PaneHeading(appText("Inbox", "待办")) {
      HStack(spacing: Metrics.spacingTight) {
        if pane.canUndoCompletion {
          Button {
            Task { await pane.undoCompletion() }
          } label: {
            Label(appText("Undo", "撤回"), systemImage: "arrow.uturn.backward")
              .font(Style.control)
              .foregroundStyle(Style.blueAccent)
              .padding(.horizontal, 8)
              .frame(minHeight: 24)
          }
          .buttonStyle(NotchControlStyle())
          .disabled(pane.isSaving)
          .help(appText("Undo the last completion", "撤回刚才的完成操作"))
        }
        Text(appText("\(openCount) open", "\(openCount) 项待办"))
          .font(Style.numeric)
          .foregroundStyle(Style.blueAccent)
          .padding(.horizontal, 9)
          .padding(.vertical, 4)
          .background(Style.blueAccent.opacity(0.12), in: Capsule())
      }
    }
  }

  private var composer: some View {
    VStack(alignment: .leading, spacing: Metrics.spacingTight) {
      if let parent {
        HStack {
          Label {
            Text(appText("Subtask of \(parent.title)", "\(parent.title) 的子任务")).lineLimit(1)
          } icon: {
            Image(systemName: "arrow.turn.down.right")
          }
          .font(Style.subtitle)
          .foregroundStyle(Style.blueAccent)
          Spacer(minLength: 0)
          NotchButton("xmark", size: 10) {
            self.parent = nil
            childDraft = ""
          }
          .accessibilityLabel(appText("Cancel adding a subtask", "取消添加子任务"))
        }
      }
      HStack(spacing: Metrics.spacingSnug) {
        ZStack(alignment: .leading) {
          if input.wrappedValue.isEmpty {
            Text(
              parent == nil ? appText("Add a task…", "添加待办…") : appText("Add a subtask…", "添加子任务…")
            )
            .foregroundStyle(Style.inkMuted)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
          }
          TextField("", text: input)
            .accessibilityLabel(
              parent == nil ? appText("Add a task", "添加待办") : appText("Add a subtask", "添加子任务")
            )
            .textFieldStyle(.plain)
            .foregroundStyle(Style.ink)
            .tint(Style.blueAccent)
            .focused($composerHasFocus)
            .onSubmit(add)
        }
        .font(Style.body)
        .environment(\.colorScheme, .dark)
        Button(action: add) {
          Label(appText("Add", "添加"), systemImage: "plus")
            .font(Style.control)
            .padding(.horizontal, 12)
            .frame(height: 30)
        }
        .buttonStyle(NotchControlStyle(.primary))
        .disabled(!canAdd)
      }
      .padding(.leading, 13)
      .padding(.trailing, 6)
      .frame(height: 42)
      .background(Style.panel.opacity(0.42), in: RoundedRectangle(cornerRadius: 11))
      .overlay {
        RoundedRectangle(cornerRadius: 11)
          .strokeBorder(composerHasFocus ? Style.blueAccent.opacity(0.60) : Style.hairline)
          .allowsHitTesting(false)
      }
      .notchAnimation(Motion.tap, value: composerHasFocus)
    }
  }

  private var tasks: some View {
    let roots = pane.items.filter { $0.parentID == nil && $0.archivedAt == nil }
    let children = Dictionary(grouping: pane.items.filter { $0.parentID != nil }, by: \.parentID)
    let completed = roots.filter { $0.completedAt != nil }
    var rows = roots.filter { $0.completedAt == nil }.map(ListRow.task)
    if !completed.isEmpty {
      rows.append(.completedHeader(completed.count))
      if showsCompleted { rows.append(contentsOf: completed.map(ListRow.task)) }
    }
    return ScrollView {
      LazyVStack(alignment: .leading, spacing: Metrics.spacingTight) {
        ForEach(rows) { row in
          switch row {
          case .task(let item):
            VStack(alignment: .leading, spacing: Metrics.spacingTight) {
              taskGroup(item, children: children[item.id] ?? [])
            }
          case .completedHeader(let count):
            Button {
              showsCompleted.toggle()
            } label: {
              Label(
                appText("Completed · \(count)", "已完成 · \(count)"),
                systemImage: showsCompleted ? "chevron.down" : "chevron.right"
              )
              .font(Style.label)
              .padding(.horizontal, 8)
              .frame(minHeight: 29, alignment: .leading)
            }
            .buttonStyle(NotchControlStyle())
          }
        }
      }
    }
    .defaultScrollAnchor(.top)
    .accessibilityLabel(appText("Tasks", "待办"))
  }

  @ViewBuilder
  private func taskGroup(_ item: TodoItem, children: [TodoItem]) -> some View {
    let visibleChildren = children.filter { $0.archivedAt == nil }
    let expanded = pane.expandedParents.contains(item.id)
    HStack(spacing: Metrics.spacingTight) {
      taskRow(item)
      if !children.isEmpty {
        let done = children.lazy.filter { $0.completedAt != nil }.count
        Button {
          pane.toggleSubtasks(of: item.id)
        } label: {
          HStack(spacing: Metrics.spacingTight) {
            Text("\(done)/\(children.count)").font(Style.numeric)
            if !visibleChildren.isEmpty {
              Image(systemName: expanded ? "chevron.down" : "chevron.right")
                .font(.system(size: 8, weight: .semibold))
            }
          }
          .padding(.horizontal, 7)
          .frame(minHeight: 28)
        }
        .buttonStyle(NotchControlStyle())
        .disabled(visibleChildren.isEmpty)
        .accessibilityLabel(
          expanded ? appText("Hide subtasks", "收起子任务") : appText("Show subtasks", "展开子任务")
        )
        .accessibilityValue(
          appText("\(done) of \(children.count) completed", "\(children.count) 个子任务中已完成 \(done) 个"))
      }
      Button {
        if parent?.id != item.id { childDraft = "" }
        parent = item
        composerHasFocus = true
      } label: {
        Image(systemName: "plus")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(Style.blueAccent)
          .frame(width: 29, height: 29)
      }
      .buttonStyle(NotchControlStyle())
      .padding(.trailing, 5)
      .help(appText("Add subtask", "添加子任务"))
      .accessibilityLabel(appText("Add subtask to \(item.title)", "为 \(item.title) 添加子任务"))
    }
    .background(Style.fill, in: RoundedRectangle(cornerRadius: Style.tileRadius))

    if expanded {
      ForEach(visibleChildren) { child in
        taskRow(child)
          .padding(.leading, 28)
          .background(alignment: .leading) {
            Rectangle()
              .fill(Style.blueAccent.opacity(0.22))
              .frame(width: 1)
              .padding(.leading, 17)
              .accessibilityHidden(true)
          }
      }
    }
  }

  private var emptyState: some View {
    VStack(alignment: .leading, spacing: Metrics.spacingTight) {
      Label(appText("No tasks yet", "暂无待办"), systemImage: "checkmark.square")
        .font(Style.title)
        .foregroundStyle(Style.blueAccent)
      Text(
        appText(
          "Add one here or send it from Codex or Claude Code.", "在此添加待办，或通过 Codex、Claude Code 添加。")
      )
      .font(Style.subtitle)
      .foregroundStyle(Style.inkMuted)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(16)
    .background(Style.fill, in: RoundedRectangle(cornerRadius: Style.cardRadius))
  }

  private func taskRow(_ item: TodoItem) -> some View {
    let isDone = item.completedAt != nil
    return Button {
      Task { await pane.commit(.setCompleted(item.id, !isDone)) }
    } label: {
      HStack(spacing: 10) {
        Image(systemName: isDone ? "checkmark.square.fill" : "square")
          .font(.system(size: item.parentID == nil ? 16 : 14, weight: .medium))
          .foregroundStyle(isDone ? Style.blueAccent : Style.inkMuted)
          .accessibilityHidden(true)
        Text(item.title)
          .font(Style.body)
          .foregroundStyle(isDone ? Style.inkMuted : Style.ink)
          .strikethrough(isDone)
          .lineLimit(2)
          .id(isDone)
        Spacer(minLength: 0)
      }
      .padding(.horizontal, 11)
      .padding(.vertical, 6)
      .frame(minHeight: item.parentID == nil ? 38 : 30, alignment: .leading)
    }
    .buttonStyle(NotchControlStyle())
    .disabled(pane.isSaving)
    .accessibilityHint(isDone ? appText("Reopen task", "重新打开任务") : appText("Complete task", "完成任务"))
    .accessibilityAddTraits(isDone ? .isSelected : [])
    .contextMenu {
      Button(appText("Delete task", "删除任务"), role: .destructive) {
        Task {
          if await pane.commit(.remove(item.id)), parent?.id == item.id {
            parent = nil
            childDraft = ""
          }
        }
      }
    }
    .help(item.title)
  }

  private func add() {
    guard canAdd else { return }
    let submitted = input.wrappedValue
    let parentID = parent?.id
    Task {
      guard await pane.commit(.add([submitted], parent: parentID)) else { return }
      if let parentID {
        if parent?.id == parentID, childDraft == submitted { childDraft = "" }
      } else if draft == submitted {
        draft = ""
      }
    }
  }
}
