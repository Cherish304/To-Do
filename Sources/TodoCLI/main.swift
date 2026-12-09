import Darwin
import Foundation
import TodoCore

private let usage = """
  Usage:
    todo list
    todo add "First task" "Second task"
  todo add --parent <task-id> "First subtask" "Second subtask"
    todo complete <task-id>
    todo reopen <task-id>

  Commands print a JSON array. Add takes one title per argument.
  """

private enum UsageError: Error {
  case invalidArguments
}

private func run(_ arguments: [String], store: TodoStore) throws -> [TodoItem] {
  switch arguments.first {
  case "list" where arguments.count == 1:
    return try store.list()
  case "add" where arguments.count > 1:
    if arguments[1] == "--parent" {
      guard arguments.count > 3, let parent = UUID(uuidString: arguments[2]) else {
        throw UsageError.invalidArguments
      }
      return try store.apply(.add(Array(arguments.dropFirst(3)), parent: parent))
    }
    return try store.apply(.add(Array(arguments.dropFirst())))
  case "complete", "reopen":
    guard arguments.count == 2, let id = UUID(uuidString: arguments[1]) else {
      throw UsageError.invalidArguments
    }
    return try store.apply(.setCompleted(id, arguments[0] == "complete"))
  default:
    throw UsageError.invalidArguments
  }
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.isEmpty || arguments == ["--help"] || arguments == ["-h"] {
  print(usage)
} else {
  do {
    let tasks = try run(arguments, store: TodoStore())
    let output = try TodoStore.encode(tasks)
    try FileHandle.standardOutput.write(contentsOf: output + Data([10]))
  } catch UsageError.invalidArguments {
    try? FileHandle.standardError.write(contentsOf: Data((usage + "\n").utf8))
    exit(2)
  } catch {
    let message = "todo: \(error.localizedDescription)\n"
    try? FileHandle.standardError.write(contentsOf: Data(message.utf8))
    exit(1)
  }
}
