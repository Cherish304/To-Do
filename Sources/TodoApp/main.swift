import AppKit
import NotchCore
import NotchShell
import PaneDrop
import PaneNotes
import PaneRest
import PaneTodo

/// To-Do lives in the notch and menu bar. Its settings window opens on demand.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: NotchController?
    private var menuBar: MenuBarItem?
    private var settings: SettingsWindowController?
    private let rest = RestPane()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let drop = DropPane()
        let tasks = TodoPane()
        // Order matters: it is the order panes appear when scrolling sideways.
        let panes: [any NotchPane] = [
            tasks,
            NotesPane(),
            drop,
            rest,
        ]
        let controller = NotchController(panes: panes)

        // A file drag has no hover to work with, so the shelf tells the shell to open and
        // the shell holds the panel there for as long as the drag is over it.
        drop.onDragRequestsExpand = { [weak controller] in controller?.present(.drop) }
        controller.setDragCatcher(drop.dragWell()) { drop.isDragTargeted }

        controller.start()
        rest.start()
        self.controller = controller
        settings = SettingsWindowController(tasks: tasks)

        // On by default, applied once. See `LoginItem`.
        LoginItem.applyDefaultOnFirstLaunch()

        menuBar = MenuBarItem(
            onOpen: { [weak controller] in controller?.present(.todo) },
            onPreviewAppearance: { [weak controller] in controller?.present() },
            onSettings: { [weak self] in self?.settings?.present() }
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller?.present(.todo)
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        rest.stop()
        controller?.stop()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
