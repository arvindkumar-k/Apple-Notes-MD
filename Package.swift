// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "NoteMark",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "NoteMark", targets: ["NoteMark"])
    ],
    targets: [
        // Pure Foundation logic: Markdown detection, search matching, templates.
        // Kept free of AppKit so it can be unit tested anywhere.
        .target(name: "NoteMarkCore"),
        .executableTarget(
            name: "NoteMark",
            dependencies: ["NoteMarkCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
                .linkedFramework("EventKit"),
                .linkedFramework("ServiceManagement"),
                .linkedLibrary("sqlite3")
            ]
        ),
        .testTarget(name: "NoteMarkCoreTests", dependencies: ["NoteMarkCore"])
    ]
)
