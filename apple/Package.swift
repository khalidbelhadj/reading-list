// swift-tools-version: 6.2
import PackageDescription

// Reading List for Mac and iPhone. Everything except the two app shells lives
// in this package; the apps themselves are thin targets in project.yml
// (XcodeGen), because an iPhone app needs an Xcode project.
//
// Dependency direction (lint-enforced, see AGENTS.md):
//   ReadingAPI  <- ReadingCore <- NoteEditor <- Features <- Apps
//   DesignKit   <---------------- NoteEditor, Features, Apps
// DesignKit knows nothing about data; ReadingCore knows nothing about views.
let package = Package(
    name: "ReadingList",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "ReadingCore", targets: ["ReadingCore"]),
        .library(name: "DesignKit", targets: ["DesignKit"]),
        .library(name: "NoteEditor", targets: ["NoteEditor"]),
        .library(name: "Features", targets: ["Features"]),
        .library(name: "ReadingIntents", targets: ["ReadingIntents"]),
        .library(name: "ReadingWidgets", targets: ["ReadingWidgets"]),
    ],
    dependencies: [
        // Local database and full-text search.
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0"),
        // Auth and Realtime.
        .package(url: "https://github.com/supabase/supabase-swift.git", from: "2.0.0"),
        // The HTTP API client, generated at build time from openapi.json.
        .package(url: "https://github.com/apple/swift-openapi-generator", from: "1.0.0"),
        .package(url: "https://github.com/apple/swift-openapi-runtime", from: "1.0.0"),
        .package(url: "https://github.com/apple/swift-openapi-urlsession", from: "1.0.0"),
        .package(url: "https://github.com/apple/swift-http-types", from: "1.0.0"),
        // LaTeX math, typeset natively (CoreText, no web view). Pinned to a minor: it is young, and
        // only DesignKit/Base/MathFormula.swift may touch it (docs/decisions.md, Math).
        .package(url: "https://github.com/PhraseHQ/SwaTex.git", .upToNextMinor(from: "0.6.0")),
    ],
    targets: [
        // The server's HTTP API. openapi.json is a link to server/http/openapi.json,
        // which `bun run gen:openapi` writes from server/http/contract.ts.
        .target(
            name: "ReadingAPI",
            dependencies: [
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
                .product(name: "OpenAPIURLSession", package: "swift-openapi-urlsession"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
            ],
            plugins: [.plugin(name: "OpenAPIGenerator", package: "swift-openapi-generator")]
        ),
        // Models, the local database, search, sync, the session, the card
        // format and the scheduler. No SwiftUI.
        .target(
            name: "ReadingCore",
            dependencies: [
                "ReadingAPI",
                .product(name: "GRDB", package: "GRDB.swift"),
                .product(name: "Supabase", package: "supabase-swift"),
            ]
        ),
        // Tokens, type, icons, sounds and the base and app components, plus
        // their demos for the design board. Presentation only.
        .target(
            name: "DesignKit",
            dependencies: [.product(name: "SwaTexRender", package: "SwaTex")],
            // Not `.copy("Resources")`: a folder named Resources inside an iOS bundle
            // makes codesign reject the bundle.
            resources: [.copy("Resources/Fonts"), .copy("Resources/Icons")]
        ),
        // The native notes editor (TextKit 2) with card blocks.
        .target(
            name: "NoteEditor",
            dependencies: ["ReadingCore", "DesignKit"]
        ),
        // The screens both apps share: setup, item, flashcards, review,
        // settings and connections, the design board.
        .target(
            name: "Features",
            dependencies: ["ReadingCore", "DesignKit", "NoteEditor"]
        ),
        // App Intents (Shortcuts, Siri, Spotlight, widget buttons). Runs in the
        // app and in the widget extension, so it reads and writes through
        // ReadingCore only.
        .target(
            name: "ReadingIntents",
            dependencies: ["ReadingCore"]
        ),
        // The widgets and the Control Center controls, as views over local data.
        // The widget extension in Apps/Widgets is a thin bundle around this.
        .target(
            name: "ReadingWidgets",
            dependencies: ["ReadingCore", "DesignKit", "ReadingIntents"]
        ),
        .testTarget(
            name: "ReadingCoreTests",
            dependencies: ["ReadingCore"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "NoteEditorTests",
            dependencies: ["NoteEditor"]
        ),
        .testTarget(
            name: "FeaturesTests",
            dependencies: ["Features", "ReadingCore", "DesignKit"]
        ),
    ]
)
