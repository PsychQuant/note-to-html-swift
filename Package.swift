// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NoteToHTML",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NoteToHTML", targets: ["NoteToHTML"]),
    ],
    dependencies: [
        .package(url: "https://github.com/PsychQuant/common-converter-swift.git", from: "0.4.0"),
        .package(url: "https://github.com/PsychQuant/note-core-swift.git", from: "0.1.0"),
    ],
    targets: [
        .target(
            name: "NoteToHTML",
            dependencies: [
                .product(name: "CommonConverterSwift", package: "common-converter-swift"),
                .product(name: "NoteCore", package: "note-core-swift"),
            ],
            path: "Sources/NoteToHTML"
        ),
        .testTarget(
            name: "NoteToHTMLTests",
            dependencies: [
                "NoteToHTML",
                .product(name: "CommonConverterSwift", package: "common-converter-swift"),
            ],
            path: "Tests/NoteToHTMLTests"
        ),
    ]
)
