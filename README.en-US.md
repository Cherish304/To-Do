# To-Do

[简体中文](README.md) · English (US)

Keep tasks, notes, and files within reach in your Mac’s notch. Hover over the notch or open To-Do from the menu bar. To-Do uses SwiftUI and AppKit and stores your data on your Mac.

**macOS 26+ · MIT**

[Download for macOS](https://github.com/Cherish304/To-Do/releases/download/v0.3.1/To-Do-0.3.1-macOS-universal.dmg) · [Product overview](docs/product.en-US.md)

<img src="docs/screenshots/en-US/tasks.png" alt="To-Do Inbox showing tasks, an expanded subtask group, and the collapsed Completed section" width="560">

## Features

| Feature | What you can do |
| --- | --- |
| **Tasks** | Add tasks and subtasks, keep selected groups expanded, and undo accidental completions. |
| **Completion calendar** | See what you finished by date. Darker shades of blue indicate more completed items. Click a date for details. |
| **Automatic archiving** | Completed tasks leave the board after 14 days by default. Change the interval or reopen items from the archive. |
| **Notes and file shelf** | Edit Markdown notes and keep files on a temporary shelf until you need to drag them into another app. |
| **Eye breaks** | Get a reminder to look away after about 20 minutes of active use. To-Do uses system idle time to count completed breaks. |
| **Command line** | Add tasks and subtasks from Codex, Claude Code, or a local script using `todo`. |

## Screenshots

### Completion calendar

<img src="docs/screenshots/en-US/activity.png" alt="Completion calendar with weekday headings, blue date cells, and a list of tasks completed on the selected date" width="560">

### Eye breaks

<img src="docs/screenshots/en-US/rest.png" alt="Rest panel showing today’s completed breaks, reminders, and current status" width="560">

### Settings

<img src="docs/screenshots/en-US/settings.png" alt="Settings with language and archive controls and a link to the To-Do GitHub repository" width="560">

Screenshots use sample data.

## Install on macOS

Download the `.dmg` from [GitHub Releases](https://github.com/Cherish304/To-Do/releases/tag/v0.3.1). Open it, drag **To-Do** to **Applications**, then launch it from there. The universal build includes Apple Silicon and Intel binaries and requires macOS 26 or later. You can install it without Xcode or the Swift toolchain.

This build is ad hoc signed and has not been notarized by Apple. macOS may report that it cannot verify the developer on first launch. [Apple Support](https://support.apple.com/en-us/102445)

## Build from source

Building requires macOS 26 or later and Swift 6.2 or later.

```sh
git clone https://github.com/Cherish304/To-Do.git
cd To-Do
./Scripts/bundle.sh
open build/To-Do.app
```

The script creates an ad hoc signed app for local use. When updating, quit To-Do from the menu bar before building and opening the new version. Run `swift test` to run the project’s tests.

On a display with a physical notch, the collapsed panel aligns with the notch. On other displays, To-Do shows a small simulated notch. Use the menu bar to open the panel, choose Solid, Gradient, or Liquid Glass, and open **Settings**.

## Tasks and the command line

Click **+** next to a task to add a subtask. Click the progress count to expand or collapse its subtasks. When you complete an item by mistake, click **Undo** next to Inbox. You can also reopen tasks from **Completed**.

See completed tasks under **Settings → Activity**. Automatic archiving can run after 7, 14, 30, 60, or 90 days, or you can turn it off. Opening Tasks or Settings archives items that are due.

Choose **Copy Codex / Claude Code Prompt** from the menu bar to get a prompt with the path to the bundled CLI. You can also use it directly:

```sh
build/To-Do.app/Contents/MacOS/todo add "Prepare the weekly update"
build/To-Do.app/Contents/MacOS/todo list
build/To-Do.app/Contents/MacOS/todo add --parent '<parent-task-uuid>' "Collect progress updates"
```

The CLI returns a JSON array. Use task IDs from the output with `complete <UUID>` or `reopen <UUID>`. Tasks are stored under `~/Library/Application Support/To-Do/Tasks` by default. Set `TO_DO_DATA_DIR` to use a separate directory.

## Local data

Tasks and notes stay on your Mac. Eye-break reminders read system idle time without recording what you type. The project link in Settings opens GitHub in your browser. The developer avatar comes from [Cherish304’s GitHub profile](https://github.com/Cherish304) and is bundled with the app.

## License

To-Do is based on [techuila/top-notch](https://github.com/techuila/top-notch) and is available under the [MIT License](LICENSE), with the upstream copyright notice preserved.
