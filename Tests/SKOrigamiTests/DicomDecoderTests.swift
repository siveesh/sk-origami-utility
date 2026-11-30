import XCTest
@testable import SKOrigami

final class DicomDecoderTests: XCTestCase {
    /// Appends an explicit-VR element with a 16-bit value.
    private func us(_ g: UInt16, _ e: UInt16, _ v: UInt16) -> Data {
        var d = Data([UInt8(g & 0xFF), UInt8(g >> 8), UInt8(e & 0xFF), UInt8(e >> 8)])
        d.append(Data("US".utf8)); d.append(contentsOf: [2, 0, UInt8(v & 0xFF), UInt8(v >> 8)])
        return d
    }

    private func fixture(pixelRepresentation: UInt16, values: [UInt16]) -> Data {
        var d = Data(count: 128); d.append(Data("DICM".utf8))
        d.append(DicomFixture.element(0x0002, 0x0010, vr: "UI", "1.2.840.10008.1.2.1"))
        d.append(DicomFixture.element(0x0008, 0x0060, vr: "CS", "MR"))
        d.append(us(0x0028, 0x0002, 1))
        d.append(DicomFixture.element(0x0028, 0x0004, vr: "CS", "MONOCHROME2"))
        d.append(us(0x0028, 0x0010, 2))
        d.append(us(0x0028, 0x0011, 2))
        d.append(us(0x0028, 0x0100, 16))
        d.append(us(0x0028, 0x0101, 12))
        d.append(us(0x0028, 0x0102, 11))
        d.append(us(0x0028, 0x0103, pixelRepresentation))
        d.append(DicomFixture.element(0x0028, 0x1050, vr: "DS", "300"))
        d.append(DicomFixture.element(0x0028, 0x1051, vr: "DS", "600"))
        d.append(DicomFixture.element(0x0028, 0x1052, vr: "DS", "-10"))
        d.append(DicomFixture.element(0x0028, 0x1053, vr: "DS", "2"))
        d.append(contentsOf: [0xE0, 0x7F, 0x10, 0x00]); d.append(Data("OW".utf8))
        d.append(contentsOf: [0, 0, 8, 0, 0, 0])
        for v in values { d.append(contentsOf: [UInt8(v & 0xFF), UInt8(v >> 8)]) }
        return d
    }

    func testDecodesUnsignedUncompressedImageWithRescaleAndWindow() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fixture(pixelRepresentation: 0, values: [0, 100, 2000, 4095]).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let image = try DicomDecoder.decode(url: url)
        XCTAssertEqual(image.pixels, [0, 100, 2000, 4095])
        XCTAssertEqual(image.rows, 2); XCTAssertEqual(image.columns, 2)
        XCTAssertEqual(image.rescaleSlope, 2); XCTAssertEqual(image.rescaleIntercept, -10)
        XCTAssertEqual(image.windowCenter, 300); XCTAssertEqual(image.windowWidth, 600)
        XCTAssertFalse(image.isMonochrome1)
    }

    func testSignedValuesAreOffsetAndInterceptAdjusted() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        // 12-bit signed: 0xFFF = -1
        try fixture(pixelRepresentation: 1, values: [0xFFF, 0, 5, 0x7FF]).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let image = try DicomDecoder.decode(url: url)
        XCTAssertEqual(image.pixels, [32767, 32768, 32773, 32768 + 2047])
        // value = slope * stored + intercept must equal 2 * (-1) - 10 for the first pixel.
        XCTAssertEqual(image.rescaleSlope * Double(image.pixels[0]) + image.rescaleIntercept, -12)
    }

    func testRejectsNonDicom() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? Data("nope".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertThrowsError(try DicomDecoder.decode(url: url))
    }

    /// Opt-in check on a real export (counts/sizes only, no patient fields).
    func testDecodesRealDiscImageIfPresent() throws {
        let path = "/Users/siveesh/Downloads/2026-10-29 MRI Scan of L Shoulder/DICOM/PN0/STUDY0/SERIES0/IMAGE0"
        try XCTSkipUnless(FileManager.default.fileExists(atPath: path))
        let image = try DicomDecoder.decode(url: URL(fileURLWithPath: path))
        XCTAssertGreaterThan(image.rows, 0)
        XCTAssertEqual(image.pixels.count, image.rows * image.columns)
    }
}

import ImageIO

final class DicomTiffExporterTests: XCTestCase {
    func testWritesSixteenBitGrayTiffWithDescription() throws {
        let image = DicomImage(rows: 2, columns: 3, bitsStored: 12, isMonochrome1: false,
                               rescaleSlope: 2, rescaleIntercept: -10, windowCenter: 300, windowWidth: 600,
                               pixels: [0, 100, 2000, 4095, 65535, 7])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".tif")
        defer { try? FileManager.default.removeItem(at: url) }
        try DicomTiffExporter.write(image, to: url)

        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let props = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        XCTAssertEqual(props[kCGImagePropertyDepth] as? Int, 16)
        XCTAssertEqual(props[kCGImagePropertyPixelWidth] as? Int, 3)
        let tiff = try XCTUnwrap(props[kCGImagePropertyTIFFDictionary] as? [CFString: Any])
        XCTAssertEqual(tiff[kCGImagePropertyTIFFImageDescription] as? String,
                       "RescaleSlope=2;RescaleIntercept=-10;WindowCenter=300;WindowWidth=600;BitsStored=12;Photometric=MONOCHROME2")
    }

    func testExportAllReadsFromBackupCopies() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appendingPathComponent("P/S/R"), withIntermediateDirectories: true)
        let path = "/Users/siveesh/Downloads/2026-10-29 MRI Scan of L Shoulder/DICOM/PN0/STUDY0/SERIES0/IMAGE0"
        try XCTSkipUnless(FileManager.default.fileExists(atPath: path))
        try FileManager.default.copyItem(atPath: path, toPath: root.appendingPathComponent("P/S/R/0001-IMAGE0").path)
        let report = DicomCopyReport(createdAt: Date(), records: [
            DicomCopyRecord(relativePath: "P/S/R/0001-IMAGE0", size: 1, sha256: "x", status: .copied, detail: nil),
            DicomCopyRecord(relativePath: "Other/a.pdf", size: 1, sha256: "x", status: .copied, detail: nil)
        ])
        let summary = DicomTiffExporter.exportAll(report: report, backupRoot: root)
        XCTAssertEqual(summary, DicomTiffExportSummary(exported: 1, failed: 0))
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("TIFF/P/S/R/0001-IMAGE0.tif").path))
    }
}
