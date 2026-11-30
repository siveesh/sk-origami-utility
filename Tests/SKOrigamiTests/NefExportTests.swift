import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import SKOrigami

final class NefExportTests: XCTestCase {
    private var templates: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/NefTemplates")
    }

    func testTemplateLibraryListsModelsWithDatabaseEntries() {
        let lib = NefTemplateLibrary(directory: templates)
        XCTAssertEqual(lib.models, ["Z50II", "Z5II", "Z6", "Z6II", "Z6III", "Z7", "Z7II", "Z8", "Z9", "ZF", "ZR"].sorted())
        XCTAssertNotNil(lib.templateURL(for: "Z9"))
        XCTAssertNil(lib.templateURL(for: "D3"))
    }

    func testInputCollectorFindsImagesRecursivelyAndIgnoresOthers() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appendingPathComponent("sub"), withIntermediateDirectories: true)
        for name in ["b.JPG", "a.png", "sub/c.tiff", "notes.txt"] {
            try Data([0]).write(to: root.appendingPathComponent(name))
        }
        XCTAssertEqual(NefInputCollector.collect(root).map(\.lastPathComponent), ["a.png", "b.JPG", "c.tiff"])
    }

    func testConvertsGeneratedImageIntoValidNEFContainer() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        // 64x48 gradient PNG
        let ctx = CGContext(data: nil, width: 64, height: 48, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.8, green: 0.4, blue: 0.2, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 48))
        let png = dir.appendingPathComponent("in.png")
        let dest = CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil); XCTAssertTrue(CGImageDestinationFinalize(dest))

        let template = try XCTUnwrap(NefTemplateLibrary(directory: templates).templateURL(for: "Z6III"))
        let out = dir.appendingPathComponent("out.NEF")
        try await NefConverter.convert(inputPath: png.path, templatePath: template.path, outputPath: out.path,
                                       cameraModel: "Z6III", wbRed: 2.0, wbBlue: 1.5, progress: { _ in })

        let data = try Data(contentsOf: out)
        XCTAssertEqual(Array(data.prefix(4)), [0x49, 0x49, 0x2A, 0x00], "little-endian TIFF header")
        XCTAssertGreaterThan(data.count, 100_000)
        XCTAssertNotEqual(data, try Data(contentsOf: template))
    }

    func testUnknownCameraModelIsRejected() async {
        do {
            try await NefConverter.convert(inputPath: "/nonexistent", templatePath: "/nonexistent", outputPath: "/tmp/x",
                                           cameraModel: "NoSuchCam", wbRed: 1, wbBlue: 1, progress: { _ in })
            XCTFail("expected error")
        } catch NefError.cameraModelNotFound { } catch { XCTFail("wrong error \(error)") }
    }
}
