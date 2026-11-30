import XCTest
@testable import SKOrigami

final class DicomCopyServiceTests: XCTestCase {
    private var base: URL!
    private var source: URL!
    private var backup: URL!

    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        source = base.appendingPathComponent("disc")
        backup = base.appendingPathComponent("backup")
        try FileManager.default.createDirectory(at: source.appendingPathComponent("DICOM"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: backup, withIntermediateDirectories: true)
        try DicomFixture.file(patient: "DOE^JOHN", id: "7", study: "1.5", series: "1.5.1", seriesNumber: 1, instance: 1)
            .write(to: source.appendingPathComponent("DICOM/IMAGE0"))
        try DicomFixture.file(patient: "DOE^JOHN", id: "7", study: "1.5", series: "1.5.1", seriesNumber: 1, instance: 2)
            .write(to: source.appendingPathComponent("DICOM/IMAGE1"))
        try Data("note".utf8).write(to: source.appendingPathComponent("readme.txt"))
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: base) }

    func testCopiesVerifiesAndWritesReport() throws {
        let plan = try DicomDiscScanner().scan(source: source)
        let report = try DicomCopyService().copy(plan: plan, to: backup)

        XCTAssertEqual(report.copiedCount, 3)
        XCTAssertTrue(report.isFullyVerified)
        let first = backup.appendingPathComponent("DOE JOHN_7/Study_1/Series_001_T1/0001-IMAGE0")
        XCTAssertEqual(try Data(contentsOf: first), try Data(contentsOf: source.appendingPathComponent("DICOM/IMAGE0")))
        XCTAssertTrue(FileManager.default.fileExists(atPath: backup.appendingPathComponent("Other/readme.txt").path))
        let reports = try FileManager.default.contentsOfDirectory(atPath: backup.path).filter { $0.hasPrefix("import-report-") }
        XCTAssertEqual(reports.count, 1)
        XCTAssertEqual(report.records[0].sha256.count, 64)
    }

    func testNeverOverwritesExistingFiles() throws {
        let plan = try DicomDiscScanner().scan(source: source)
        _ = try DicomCopyService().copy(plan: plan, to: backup)
        let target = backup.appendingPathComponent("DOE JOHN_7/Study_1/Series_001_T1/0001-IMAGE0")
        try Data("mine".utf8).write(to: target)

        let again = try DicomCopyService().copy(plan: plan, to: backup)
        XCTAssertEqual(again.skippedCount, 3)
        XCTAssertFalse(again.isFullyVerified)
        XCTAssertEqual(try Data(contentsOf: target), Data("mine".utf8))
    }

    func testLeavesSourceUntouchedAndRejectsDestinationInsideSource() throws {
        let plan = try DicomDiscScanner().scan(source: source)
        let inside = source.appendingPathComponent("backup")
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
        XCTAssertThrowsError(try DicomCopyService().copy(plan: plan, to: inside))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: inside.path), [])
    }
}
