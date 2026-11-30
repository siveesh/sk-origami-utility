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

        // Every embedded JPEG (thumbnail, preview, full-size) must now show the source image,
        // keep the template slot's dimensions, and fit its slot.
        let templateSlots = NefConverter.findPreviewSlots(in: try Data(contentsOf: template))
        let outSlots = NefConverter.findPreviewSlots(in: data)
        XCTAssertGreaterThanOrEqual(outSlots.count, 4, "IFD0 thumbnail, SubIFD previews and MakerNote PreviewIFD")
        XCTAssertEqual(outSlots.map { [$0.width, $0.height] }, templateSlots.map { [$0.width, $0.height] })
        for slot in outSlots {
            let jpg = data.subdata(in: slot.offset..<slot.offset + slot.length)
            let src = try XCTUnwrap(CGImageSourceCreateWithData(jpg as CFData, nil))
            let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(src, 0, nil))
            let px = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                               space: CGColorSpace(name: CGColorSpace.sRGB)!,
                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            px.draw(img, in: CGRect(x: -img.width / 2, y: -img.height / 2, width: img.width, height: img.height))
            let p = px.data!.bindMemory(to: UInt8.self, capacity: 4)
            XCTAssertEqual(Int(p[0]), 204, accuracy: 25, "red at \(slot.width)x\(slot.height)")
            XCTAssertEqual(Int(p[2]), 51, accuracy: 25, "blue at \(slot.width)x\(slot.height)")
        }
    }

    func testUnknownCameraModelIsRejected() async {
        do {
            try await NefConverter.convert(inputPath: "/nonexistent", templatePath: "/nonexistent", outputPath: "/tmp/x",
                                           cameraModel: "NoSuchCam", wbRed: 1, wbBlue: 1, progress: { _ in })
            XCTFail("expected error")
        } catch NefError.cameraModelNotFound { } catch { XCTFail("wrong error \(error)") }
    }
}

final class NefNamingTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let name = "NefNamingTests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        addTeardownBlock { d.removePersistentDomain(forName: name) }
        return d
    }

    func testDefaultPrefixFallsBackAndIsSanitized() {
        let naming = NefNaming(defaults: makeDefaults())
        XCTAssertEqual(naming.defaultPrefix, "SK9")
        naming.defaultPrefix = "Z9 shoot/1"
        XCTAssertEqual(naming.defaultPrefix, "Z9shoot1")
        naming.defaultPrefix = "///"
        XCTAssertEqual(naming.defaultPrefix, "SK9")
    }

    func testCountersAreRememberedPerPrefix() {
        let naming = NefNaming(defaults: makeDefaults())
        XCTAssertEqual(naming.nextCounter(for: "A"), 0)
        naming.record(prefix: "A", next: 7)
        naming.record(prefix: "B", next: 100)
        XCTAssertEqual(naming.nextCounter(for: "A"), 7)
        XCTAssertEqual(naming.nextCounter(for: "B"), 100)
        XCTAssertEqual(NefNaming.fileName(prefix: "A", counter: 7), "A_0007.NEF")
    }

    @MainActor
    func testStoreStartsFromDefaultPrefixAndAdvancesCounterAfterConversion() async throws {
        let defaults = makeDefaults()
        let naming = NefNaming(defaults: defaults)
        naming.defaultPrefix = "TST"
        naming.record(prefix: "TST", next: 12)

        let store = NefExportStore(naming: naming)
        XCTAssertEqual(store.prefix, "TST")
        XCTAssertEqual(store.counter, "0012")

        // Switching prefix loads that prefix's counter unless the user typed one.
        store.prefix = "OTHER"
        XCTAssertEqual(store.counter, "0000")
        store.prefix = "TST"
        XCTAssertEqual(store.counter, "0012")

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let ctx = CGContext(data: nil, width: 32, height: 24, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let png = dir.appendingPathComponent("a.png")
        let dest = CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil); XCTAssertTrue(CGImageDestinationFinalize(dest))
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

        store.inputs = [png, png]
        store.selectedModel = NefExportStore.customName
        store.customTemplate = root.appendingPathComponent("Resources/NefTemplates/Z9.NEF")
        store.outputDir = dir
        store.convert()
        while store.isRunning { try await Task.sleep(nanoseconds: 50_000_000) }

        XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("TST_0012.NEF").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("TST_0013.NEF").path))
        XCTAssertEqual(store.counter, "0014")
        XCTAssertEqual(naming.nextCounter(for: "TST"), 14)
        XCTAssertTrue(store.log.contains { $0.hasPrefix("Embedded 4 of 4") }, "\(store.log)")

        // A manually typed counter is used as-is, then recorded after the run.
        store.counter = "0100"; store.counterEdited = true
        store.prefix = "OTHER"
        XCTAssertEqual(store.counter, "0100")
    }
}
