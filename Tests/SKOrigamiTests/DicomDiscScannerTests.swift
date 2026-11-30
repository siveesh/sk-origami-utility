import XCTest
@testable import SKOrigami

/// Builds synthetic Part-10 files. No real patient data.
enum DicomFixture {
    static func element(_ group: UInt16, _ elem: UInt16, vr: String, _ value: String, explicit: Bool = true) -> Data {
        var v = Data(value.utf8)
        if v.count % 2 == 1 { v.append(vr == "UI" ? 0 : 0x20) }
        var d = Data()
        d.append(contentsOf: [UInt8(group & 0xFF), UInt8(group >> 8), UInt8(elem & 0xFF), UInt8(elem >> 8)])
        if explicit {
            d.append(Data(vr.utf8))
            let n = UInt16(v.count)
            d.append(contentsOf: [UInt8(n & 0xFF), UInt8(n >> 8)])
        } else {
            let n = UInt32(v.count)
            d.append(contentsOf: [UInt8(n & 0xFF), UInt8((n >> 8) & 0xFF), UInt8((n >> 16) & 0xFF), UInt8(n >> 24)])
        }
        d.append(v)
        return d
    }

    static func file(patient: String, id: String, study: String, studyID: String = "1",
                     series: String, seriesNumber: Int, instance: Int,
                     seriesDescription: String = "T1", explicit: Bool = true,
                     withSequence: Bool = false) -> Data {
        var d = Data(count: 128)
        d.append(Data("DICM".utf8))
        let ts = explicit ? "1.2.840.10008.1.2.1" : "1.2.840.10008.1.2"
        d.append(element(0x0002, 0x0010, vr: "UI", ts))
        let e = explicit
        if withSequence {
            // (0008,1111) SQ undefined length with one undefined-length item.
            d.append(contentsOf: [0x08, 0x00, 0x11, 0x11])
            if e { d.append(Data("SQ".utf8)); d.append(contentsOf: [0, 0]) }
            d.append(contentsOf: [0xFF, 0xFF, 0xFF, 0xFF])
            d.append(contentsOf: [0xFE, 0xFF, 0x00, 0xE0, 0xFF, 0xFF, 0xFF, 0xFF])
            d.append(element(0x0008, 0x1150, vr: "UI", "1.2.3", explicit: e))
            d.append(contentsOf: [0xFE, 0xFF, 0x0D, 0xE0, 0, 0, 0, 0])
            d.append(contentsOf: [0xFE, 0xFF, 0xDD, 0xE0, 0, 0, 0, 0])
        }
        d.append(element(0x0008, 0x103E, vr: "LO", seriesDescription, explicit: e))
        d.append(element(0x0010, 0x0010, vr: "PN", patient, explicit: e))
        d.append(element(0x0010, 0x0020, vr: "LO", id, explicit: e))
        d.append(element(0x0020, 0x000D, vr: "UI", study, explicit: e))
        d.append(element(0x0020, 0x000E, vr: "UI", series, explicit: e))
        d.append(element(0x0020, 0x0010, vr: "SH", studyID, explicit: e))
        d.append(element(0x0020, 0x0011, vr: "IS", String(seriesNumber), explicit: e))
        d.append(element(0x0020, 0x0013, vr: "IS", String(instance), explicit: e))
        d.append(Data(repeating: 0, count: 64)) // stand-in for pixel payload
        return d
    }
}

final class DicomDiscScannerTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func write(_ data: Data, _ path: String) throws {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    func testGroupsExtensionlessFilesByPatientStudySeries() throws {
        try write(DicomFixture.file(patient: "DOE^JANE", id: "P1", study: "1.1", series: "1.1.2", seriesNumber: 2, instance: 2), "DICOM/PN0/STUDY0/SERIES1/IMAGE1")
        try write(DicomFixture.file(patient: "DOE^JANE", id: "P1", study: "1.1", series: "1.1.2", seriesNumber: 2, instance: 1), "DICOM/PN0/STUDY0/SERIES1/IMAGE0")
        try write(DicomFixture.file(patient: "DOE^JANE", id: "P1", study: "1.1", series: "1.1.1", seriesNumber: 1, instance: 1, explicit: false), "DICOM/PN0/STUDY0/SERIES0/IMAGE0")
        try write(Data("pdf".utf8), "report.pdf")
        try write(Data("x".utf8), ".hidden")

        let plan = try DicomDiscScanner().scan(source: root)

        XCTAssertEqual(plan.dicomFileCount, 3)
        XCTAssertEqual(plan.patients.count, 1)
        XCTAssertEqual(plan.studyCount, 1)
        XCTAssertEqual(plan.seriesCount, 2)
        XCTAssertEqual(plan.patients[0].folderName, "DOE JANE_P1")
        let series = plan.patients[0].studies[0].series
        XCTAssertEqual(series.map(\.folderName), ["Series_001_T1", "Series_002_T1"])
        XCTAssertEqual(series[1].files.map(\.instanceNumber), [1, 2])
        XCTAssertEqual(plan.otherFiles.map(\.lastPathComponent), ["report.pdf"])
    }

    func testSkipsUndefinedLengthSequencesBeforeSeriesTags() throws {
        for explicit in [true, false] {
            let data = DicomFixture.file(patient: "A", id: "1", study: "9.9", series: "9.9.1", seriesNumber: 7, instance: 3, explicit: explicit, withSequence: true)
            let info = DicomHeaderParser.parse(data, url: root, size: Int64(data.count))
            XCTAssertEqual(info?.seriesNumber, 7, "explicit=\(explicit)")
            XCTAssertEqual(info?.instanceNumber, 3)
            XCTAssertEqual(info?.studyUID, "9.9")
        }
    }

    func testDuplicateFolderNamesGetSuffix() throws {
        try write(DicomFixture.file(patient: "A", id: "1", study: "s1", series: "a", seriesNumber: 1, instance: 1), "a")
        try write(DicomFixture.file(patient: "A", id: "1", study: "s1", series: "b", seriesNumber: 1, instance: 1), "b")
        let plan = try DicomDiscScanner().scan(source: root)
        XCTAssertEqual(plan.patients[0].studies[0].series.map(\.folderName), ["Series_001_T1", "Series_001_T1-2"])
    }

    func testSanitizeComponentRemovesPathCharacters() {
        XCTAssertEqual(DicomImportPlan.sanitizeComponent("../a/b:c", fallback: "x"), "a_b_c")
        XCTAssertEqual(DicomImportPlan.sanitizeComponent("  ", fallback: "Patient"), "Patient")
    }

    func testEmptyFolderThrowsNoDicomFiles() throws {
        try write(Data("x".utf8), "notes.txt")
        XCTAssertThrowsError(try DicomDiscScanner().scan(source: root))
    }

    /// Opt-in check against a real disc export; skipped when the folder is absent.
    /// Asserts counts only, never patient fields.
    func testRealDiscExportIfPresent() throws {
        let path = "/Users/siveesh/Downloads/2026-10-29 MRI Scan of L Shoulder"
        try XCTSkipUnless(FileManager.default.fileExists(atPath: path))
        let plan = try DicomDiscScanner().scan(source: URL(fileURLWithPath: path))
        XCTAssertEqual(plan.dicomFileCount, 168)
        XCTAssertEqual(plan.seriesCount, 7)
        XCTAssertEqual(plan.studyCount, 1)
    }
}
