import CryptoKit
import Foundation

enum DicomCopyError: LocalizedError {
    case destinationInsideSource
    case destinationNotFolder

    var errorDescription: String? {
        switch self {
        case .destinationInsideSource: return "The backup folder cannot be inside the source disc."
        case .destinationNotFolder: return "The backup destination is not a folder."
        }
    }
}

struct DicomCopyRecord: Codable, Equatable {
    enum Status: String, Codable { case copied, skippedExisting, failed }
    var relativePath: String      // path inside the backup folder
    var size: Int64
    var sha256: String            // hash of the source bytes; empty if unreadable
    var status: Status
    var detail: String?
}

struct DicomCopyReport: Codable, Equatable {
    var createdAt: Date
    var records: [DicomCopyRecord]
    var copiedCount: Int { records.filter { $0.status == .copied }.count }
    var skippedCount: Int { records.filter { $0.status == .skippedExisting }.count }
    var failedCount: Int { records.filter { $0.status == .failed }.count }
    /// True only when every file was copied and verified (nothing failed or was skipped).
    var isFullyVerified: Bool { !records.isEmpty && failedCount == 0 && skippedCount == 0 }
}

/// Copies a plan into Patient/Study/Series folders, verifying each file by SHA-256
/// (source hash vs. a fresh read of the destination). Never overwrites, never writes to the source.
struct DicomCopyService {
    static let otherFolderName = "Other"

    func copy(plan: DicomImportPlan, to backupRoot: URL,
              progress: ((Int, Int) -> Void)? = nil) throws -> DicomCopyReport {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: backupRoot.path, isDirectory: &isDir), isDir.boolValue else {
            throw DicomCopyError.destinationNotFolder
        }
        let src = plan.sourceRoot.resolvingSymlinksInPath().standardizedFileURL.path + "/"
        let dst = backupRoot.resolvingSymlinksInPath().standardizedFileURL.path + "/"
        if dst.hasPrefix(src) { throw DicomCopyError.destinationInsideSource }

        var jobs: [(from: URL, rel: String)] = []
        for p in plan.patients {
            for s in p.studies {
                for series in s.series {
                    for (i, f) in series.files.enumerated() {
                        let name = String(format: "%04d", i + 1) + "-" + f.url.lastPathComponent
                        jobs.append((f.url, [p.folderName, s.folderName, series.folderName, name].joined(separator: "/")))
                    }
                }
            }
        }
        let rootPath = plan.sourceRoot.standardizedFileURL.path + "/"
        for other in plan.otherFiles {
            let full = other.standardizedFileURL.path
            let rel = full.hasPrefix(rootPath) ? String(full.dropFirst(rootPath.count)) : other.lastPathComponent
            jobs.append((other, Self.otherFolderName + "/" + rel))
        }

        var records: [DicomCopyRecord] = []
        for (index, job) in jobs.enumerated() {
            records.append(copyOne(from: job.from, relativePath: job.rel, root: backupRoot))
            progress?(index + 1, jobs.count)
        }
        let report = DicomCopyReport(createdAt: Date(), records: records)
        try writeReport(report, to: backupRoot)
        return report
    }

    private func copyOne(from source: URL, relativePath: String, root: URL) -> DicomCopyRecord {
        let fm = FileManager.default
        let dest = root.appendingPathComponent(relativePath)
        var record = DicomCopyRecord(relativePath: relativePath, size: 0, sha256: "", status: .failed, detail: nil)
        do {
            try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: dest.path) {
                record.status = .skippedExisting
                record.detail = "Destination already exists; not overwritten."
                return record
            }
            guard fm.createFile(atPath: dest.path, contents: nil) else {
                record.detail = "Could not create destination file."
                return record
            }
            let (hash, size) = try streamCopy(from: source, to: dest)
            record.sha256 = hash
            record.size = size
            let verify = try Self.hashFile(dest)
            if verify.hash == hash && verify.size == size {
                record.status = .copied
            } else {
                try? fm.removeItem(at: dest)   // remove our own bad copy only
                record.detail = "Checksum mismatch after copy; destination copy removed."
            }
        } catch {
            try? fm.removeItem(at: dest)
            record.detail = "I/O error: \(error.localizedDescription)"
        }
        return record
    }

    private func streamCopy(from source: URL, to dest: URL) throws -> (String, Int64) {
        let input = try FileHandle(forReadingFrom: source)
        let output = try FileHandle(forWritingTo: dest)
        defer { try? input.close(); try? output.close() }
        var hasher = SHA256()
        var total: Int64 = 0
        while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
            try output.write(contentsOf: chunk)
            total += Int64(chunk.count)
        }
        try output.synchronize()
        return (Self.hex(hasher.finalize()), total)
    }

    static func hashFile(_ url: URL) throws -> (hash: String, size: Int64) {
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        var hasher = SHA256()
        var total: Int64 = 0
        while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
            total += Int64(chunk.count)
        }
        return (hex(hasher.finalize()), total)
    }

    private static func hex(_ digest: SHA256.Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }

    private func writeReport(_ report: DicomCopyReport, to root: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let stamp = ISO8601DateFormatter().string(from: report.createdAt).replacingOccurrences(of: ":", with: "-")
        var url = root.appendingPathComponent("import-report-\(stamp).json")
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = root.appendingPathComponent("import-report-\(stamp)-\(n).json")
            n += 1
        }
        try encoder.encode(report).write(to: url, options: .withoutOverwriting)
    }
}
