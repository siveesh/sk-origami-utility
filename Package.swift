// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "SKOrigami",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SK Origami", targets: ["SKOrigami"])
    ],
    targets: [
        // Thin C shim over prebuilt DCMTK static libs in vendor/dcmtk (see script/build_dcmtk.sh).
        .target(
            name: "CDicomDecode",
            cxxSettings: [
                .headerSearchPath("../../vendor/dcmtk/include")
            ],
            linkerSettings: [
                .unsafeFlags(["-Lvendor/dcmtk/lib"]),
                .linkedLibrary("dcmjpls"), .linkedLibrary("dcmtkcharls"),
                .linkedLibrary("dcmjpeg"), .linkedLibrary("ijg8"),
                .linkedLibrary("ijg12"), .linkedLibrary("ijg16"),
                .linkedLibrary("dcmimage"), .linkedLibrary("dcmimgle"),
                .linkedLibrary("dcmdata"), .linkedLibrary("oflog"),
                .linkedLibrary("ofstd"), .linkedLibrary("oficonv"),
                .linkedLibrary("z"), .linkedLibrary("c++")
            ]
        ),
        // Nikon NEF lossless encoder from img2nef (GPL-3.0), see Licenses/IMG2NEF-NOTICE.txt.
        .target(name: "CNefEncode"),
        .executableTarget(
            name: "SKOrigami",
            dependencies: ["CDicomDecode", "CNefEncode"],
            resources: [
                .process("../../Resources")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "SKOrigamiTests",
            dependencies: ["SKOrigami"]
        )
    ]
)
