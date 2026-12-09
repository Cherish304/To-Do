import AppKit
import NotchCore
import PaneTodo
import SwiftUI
import TodoCore

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let tasks: TodoPane
    private var window: NSWindow?

    init(tasks: TodoPane) {
        self.tasks = tasks
    }

    func present() {
        let window = window ?? makeWindow()
        tasks.setSettingsVisible(true)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        tasks.setSettingsVisible(false)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 752, height: 516),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false
        )
        window.title = title
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 680, height: 476)
        window.delegate = self
        window.contentView = NSHostingView(
            rootView: SettingsView(tasks: tasks) { [weak self] in
                self?.window?.title = self?.title ?? "To-Do"
            }
        )
        window.center()
        self.window = window
        return window
    }

    private var title: String { appText("To-Do Settings", "To-Do 设置") }
}

private struct SettingsView: View {
    let tasks: TodoPane
    let updateTitle: () -> Void

    @State private var tab = Tab.general
    @Bindable private var language = AppLanguage.shared

    private enum Tab: CaseIterable {
        case general, activity, archive

        @MainActor var title: String {
            switch self {
            case .general: appText("General", "通用")
            case .activity: appText("Activity", "完成日历")
            case .archive: appText("Archive", "归档")
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker(appText("Settings", "设置"), selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { tab in Text(tab.title).tag(tab) }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(maxWidth: 372)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            Divider()
            switch tab {
            case .general:
                general
            case .activity:
                CompletionCalendar(items: tasks.items)
            case .archive:
                archive
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.background)
        .environment(\.locale, language.locale)
        .onChange(of: language.selection) { _, _ in updateTitle() }
    }

    private var general: some View {
        @Bindable var tasks = tasks
        return Form {
            Picker(appText("Interface language", "界面语言"), selection: $language.selection) {
                ForEach(InterfaceLanguage.allCases) { Text($0.title).tag($0) }
            }
            Section {
                Picker(
                    appText("Archive completed tasks", "自动归档已完成的任务"),
                    selection: $tasks.archivePolicy
                ) {
                    ForEach(TodoArchivePolicy.allCases) { policy in
                        Text(
                            policy == .never
                                ? appText("Never", "从不")
                                : appText("After \(policy.rawValue) days", "\(policy.rawValue) 天后")
                        ).tag(policy)
                    }
                }
            } footer: {
                Text(
                    appText(
                        "Archived tasks stay in history and can be reopened from Archive.",
                        "归档后的任务仍保留在历史中，可以从「归档」重新打开。"
                    ))
            }
            Section(appText("Developer", "开发者")) {
                ProjectLink()
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: 600, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity)
    }

    private var archive: some View {
        let archived = tasks.items.filter { $0.archivedAt != nil }.sorted {
            ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
        }
        return VStack(alignment: .leading, spacing: 12) {
            if let error = tasks.errorMessage {
                Label(error, systemImage: "exclamationmark.circle").foregroundStyle(.red)
            }
            if archived.isEmpty {
                ContentUnavailableView(
                    appText("No archived tasks", "暂无归档任务"),
                    systemImage: "archivebox",
                    description: Text(
                        appText(
                            "Tasks appear here after their archive period ends.",
                            "已完成的任务到达归档期限后，会显示在这里。"
                        ))
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(appText("\(archived.count) archived", "\(archived.count) 项已归档"))
                    .font(.headline)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(archived) { item in
                            HStack(spacing: 14) {
                                CompletionEntry(item: item, dateStyle: .abbreviated)
                                Spacer(minLength: 8)
                                Button(appText("Reopen", "重新打开")) {
                                    Task { await tasks.reopenArchivedTask(item.id) }
                                }
                                .disabled(tasks.isSaving)
                                .accessibilityLabel(
                                    appText("Reopen \(item.title)", "重新打开 \(item.title)")
                                )
                            }
                            .padding(.vertical, 9)
                            Divider()
                        }
                    }
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct ProjectLink: View {
    private static let destination = URL(string: "https://github.com/Cherish304/To-Do")!
    private static let avatar = Bundle.main.url(
        forResource: "DeveloperAvatar", withExtension: "png"
    )
    .flatMap(NSImage.init(contentsOf:))

    var body: some View {
        Link(destination: Self.destination) {
            HStack(spacing: 13) {
                Group {
                    if let avatar = Self.avatar {
                        Image(nsImage: avatar).resizable().scaledToFill()
                    } else {
                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                            .foregroundStyle(Color.accentColor)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.accentColor.opacity(0.12))
                    }
                }
                .frame(width: 44, height: 44)
                .clipShape(.rect(cornerRadius: 10))
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Cherish304").font(.headline)
                    Text("GitHub").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Label(
                    appText("View To-Do on GitHub", "查看 To-Do 项目"),
                    systemImage: "arrow.up.right"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 7))
            }
            .padding(.vertical, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(appText("View To-Do on GitHub", "在 GitHub 查看 To-Do 项目"))
    }
}
