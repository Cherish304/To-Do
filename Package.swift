// swift-tools-version: 6.2
import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "To-Do",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "To-Do", targets: ["TodoApp"]),
        .executable(name: "todo", targets: ["TodoCLI"]),
    ],
    targets: [
        .target(name: "TodoCore", swiftSettings: swiftSettings),
        .target(name: "PaneTodo", dependencies: ["NotchCore", "TodoCore"], swiftSettings: swiftSettings),
        .executableTarget(name: "TodoCLI", dependencies: ["TodoCore"], swiftSettings: swiftSettings),
        // Contracts, design tokens and motion. Owned by the orchestrator.
        // Feature modules read from it and never modify it.
        .target(name: "NotchCore", swiftSettings: swiftSettings),

        // The window, the panel, the idle bar, the pane host.
        .target(name: "NotchShell", dependencies: ["NotchCore"], swiftSettings: swiftSettings),

        .target(name: "PaneDrop",  dependencies: ["NotchCore"], swiftSettings: swiftSettings),
        .target(name: "PaneNotes", dependencies: ["NotchCore"], swiftSettings: swiftSettings),
        .target(name: "PaneRest", dependencies: ["NotchCore"], swiftSettings: swiftSettings),

        .executableTarget(
            name: "TodoApp",
            dependencies: [
                "NotchCore", "NotchShell", "TodoCore", "PaneTodo", "PaneDrop", "PaneNotes", "PaneRest",
            ],
            swiftSettings: swiftSettings
        ),

        // One test target per module that has anything worth testing. Both use `@testable`
        // rather than widening a module's public surface to suit its tests.
        .testTarget(
            name: "PaneNotesTests",
            dependencies: ["PaneNotes"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "PaneDropTests",
            dependencies: ["PaneDrop"],
            swiftSettings: swiftSettings
        ),
    ]
)
