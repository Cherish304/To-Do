import AppKit
import NotchCore

/// The status item, and the only chrome To-Do has outside the notch itself.
///
/// It exists because settings need somewhere to live: the app has no dock icon and no
/// window, so without this there is nowhere to turn launch-at-login off, and an app that
/// starts itself with no visible way to stop it is the kind people delete.
///
/// The menu is rebuilt from the real state every time it opens rather than kept in sync,
/// because the login-item registration can change behind our back in System Settings.
@MainActor
final class MenuBarItem: NSObject, NSMenuDelegate {

    private let item: NSStatusItem
    private let menu = NSMenu()
    private let onOpen: () -> Void
    private let onPreviewAppearance: () -> Void
    private let onSettings: () -> Void

    private let versionItem = NSMenuItem()
    private let openItem = NSMenuItem()
    private let launchItem = NSMenuItem()
    private let appearanceItem = NSMenuItem()
    private let appearanceMenu = NSMenu()
    private let hapticsItem = NSMenuItem()
    private let settingsItem = NSMenuItem()
    private let agentItem = NSMenuItem()
    private let quitItem = NSMenuItem()

    init(
        onOpen: @escaping () -> Void,
        onPreviewAppearance: @escaping () -> Void,
        onSettings: @escaping () -> Void
    ) {
        self.item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.onOpen = onOpen
        self.onPreviewAppearance = onPreviewAppearance
        self.onSettings = onSettings
        super.init()

        item.button?.image = Self.makeStatusIcon()

        openItem.target = self
        openItem.action = #selector(open)

        agentItem.target = self
        agentItem.action = #selector(copyAgentPrompt)

        for mode in MaterialMode.allCases {
            let item = NSMenuItem(
                title: mode.title, action: #selector(pickAppearance(_:)), keyEquivalent: ""
            )
            item.target = self
            item.representedObject = mode.rawValue
            appearanceMenu.addItem(item)
        }
        appearanceItem.submenu = appearanceMenu

        launchItem.target = self
        launchItem.action = #selector(toggleLaunchAtLogin)

        hapticsItem.target = self
        hapticsItem.action = #selector(toggleHaptics)

        settingsItem.target = self
        settingsItem.action = #selector(openSettings)
        settingsItem.keyEquivalent = ","

        quitItem.keyEquivalent = "q"
        quitItem.target = self
        quitItem.action = #selector(quit)

        menu.delegate = self
        menu.addItem(versionItem)
        menu.addItem(.separator())
        menu.addItem(openItem)
        menu.addItem(agentItem)
        menu.addItem(.separator())
        menu.addItem(launchItem)
        menu.addItem(appearanceItem)
        menu.addItem(hapticsItem)
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)
        menuNeedsUpdate(menu)
        item.menu = menu
    }

    private static func makeStatusIcon() -> NSImage {
        let icon = NSImage(size: NSSize(width: 14, height: 14), flipped: true) { bounds in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            defer { context.restoreGState() }
            context.translateBy(x: bounds.minX, y: bounds.minY)
            context.scaleBy(x: bounds.width / 24, y: bounds.height / 24)
            context.setStrokeColor(NSColor.black.cgColor)
            context.setFillColor(NSColor.black.cgColor)
            context.setLineCap(.round)
            context.setLineJoin(.round)

            // Flared shoulders echo the expanded notch. The two rows fit inside it.
            context.move(to: CGPoint(x: 1.8, y: 5.1))
            context.addLine(to: CGPoint(x: 22.2, y: 5.1))
            context.addCurve(
                to: CGPoint(x: 19.8, y: 8.7),
                control1: CGPoint(x: 20.1, y: 5.1), control2: CGPoint(x: 19.8, y: 6.9)
            )
            context.addLine(to: CGPoint(x: 19.8, y: 15.7))
            context.addQuadCurve(to: CGPoint(x: 16.5, y: 19), control: CGPoint(x: 19.8, y: 19))
            context.addLine(to: CGPoint(x: 7.5, y: 19))
            context.addQuadCurve(to: CGPoint(x: 4.2, y: 15.7), control: CGPoint(x: 4.2, y: 19))
            context.addLine(to: CGPoint(x: 4.2, y: 8.7))
            context.addCurve(
                to: CGPoint(x: 1.8, y: 5.1),
                control1: CGPoint(x: 4.2, y: 6.9), control2: CGPoint(x: 3.9, y: 5.1)
            )
            context.closePath()
            context.setLineWidth(1.65)
            context.strokePath()

            context.addLines(between: [
                CGPoint(x: 7.4, y: 10.65), CGPoint(x: 8.55, y: 11.85), CGPoint(x: 10.45, y: 9.65),
            ])
            context.addLines(between: [CGPoint(x: 12.7, y: 10.7), CGPoint(x: 16.2, y: 10.7)])
            context.addLines(between: [CGPoint(x: 12.7, y: 15), CGPoint(x: 16.2, y: 15)])
            context.setLineWidth(1.35)
            context.strokePath()
            context.fillEllipse(in: CGRect(x: 7.92, y: 14.27, width: 1.46, height: 1.46))
            return true
        }
        icon.accessibilityDescription = "To-Do"
        icon.isTemplate = true
        return icon
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        let version =
            Bundle.main.object(
                forInfoDictionaryKey: "CFBundleShortVersionString"
            ) as? String ?? "dev"
        versionItem.title = appText("Version \(version)", "版本 \(version)")
        openItem.title = appText("Open To-Do", "打开 To-Do")
        agentItem.title = appText("Copy Codex / Claude Code Prompt", "复制 Codex / Claude Code 提示词")
        appearanceItem.title = appText("Appearance", "外观")
        hapticsItem.title = appText("Haptics", "触感反馈")
        settingsItem.title = appText("Settings…", "设置…")
        quitItem.title = appText("Quit To-Do", "退出 To-Do")
        agentItem.isEnabled = cliURL != nil
        hapticsItem.state = NotchHaptics.isEnabled ? .on : .off
        for item in appearanceMenu.items {
            guard let raw = item.representedObject as? String,
                let mode = MaterialMode(rawValue: raw)
            else { continue }
            item.title = mode.title
            item.state = mode == Appearance.shared.material ? .on : .off
        }
        if LoginItem.needsApproval {
            // Registered, but macOS is holding it until the user says yes. Saying "on"
            // here would be a lie, and an unchecked box would invite a click that does
            // nothing, so the item says what is actually needed instead.
            launchItem.title = appText("Approve Launch at Login…", "允许登录时启动…")
            launchItem.state = .off
        } else {
            launchItem.title = appText("Launch at Login", "登录时启动")
            launchItem.state = LoginItem.isEnabled ? .on : .off
        }
    }

    // MARK: Actions

    @objc private func open() {
        onOpen()
    }

    @objc private func openSettings() {
        onSettings()
    }

    private var cliURL: URL? {
        guard let executable = Bundle.main.executableURL else { return nil }
        let url = executable.deletingLastPathComponent().appending(path: "todo")
        return FileManager.default.isExecutableFile(atPath: url.path) ? url : nil
    }

    @objc private func copyAgentPrompt() {
        guard let cliURL else { return }
        let executable = "'" + cliURL.path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let prompt = """
        Put the tasks I describe into my local To-Do app. Use the shell tool on this Mac.
        Run \(executable) add "first task" "second task" with one argument per task.
        For subtasks, use \(executable) add --parent <task-id> "first subtask" "second subtask".
        Preserve my wording and language. Use \(executable) list to inspect existing tasks if needed.
        The command prints JSON. Report the tasks actually added after the command succeeds.

        Tasks to add:
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt + "\n", forType: .string)
    }

    @objc private func toggleLaunchAtLogin() {
        if LoginItem.needsApproval {
            LoginItem.openSystemSettings()
        } else {
            LoginItem.toggle()
        }
    }

    @objc private func toggleHaptics() {
        NotchHaptics.isEnabled.toggle()
    }

    @objc private func pickAppearance(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = MaterialMode(rawValue: raw) else { return }
        Appearance.shared.material = mode
        DispatchQueue.main.async { [weak self] in self?.onPreviewAppearance() }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
