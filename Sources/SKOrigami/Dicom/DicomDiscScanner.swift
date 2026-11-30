import Foundation

enum DicomDiscScannerError: LocalizedError {
    case notADirectory
    case noDicomFiles

    var errorDescription: String? {
        switch self {
        case .notADirectory: return "The selected source is not a folder or volume."
        case .noDicomFiles: return "No DICOM files were found in the selected source."
        }
    }
}

/// Read-only scan of a disc or folder. Detects DICOM by Part-10 magic, so extensionless
/// files and discs without a DICOMDIR work. Opens files for reading only.
struct DicomDiscScanner {
    func scan(source: URL) throws -> DicomImportPlan {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: source.path, isDirectory: &isDir), isDir.boolValue else {
            throw DicomDiscScannerError.notADirectory
        }
        guard let enumerator = FileManager.default.enumerator(
            at: source,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { throw DicomDiscScannerError.notADirectory }

        var dicom: [DicomFileInfo] = []
        var others: [URL] = []
        let urls = enumerator.compactMap { $0 as? URL }.sorted { $0.path < $1.path }
        for url in urls {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true else { continue }
            let size = Int64(values?.fileSize ?? 0)
            if url.lastPathComponent.uppercased() != "DICOMDIR",
               let head = Self.readPrefix(url, count: DicomHeaderParser.maxHeaderBytes),
               let info = DicomHeaderParser.parse(head, url: url, size: size) {
                dicom.append(info)
            } else {
                others.append(url)
            }
        }
        guard !dicom.isEmpty else { throw DicomDiscScannerError.noDicomFiles }
        return DicomImportPlan.build(sourceRoot: source, files: dicom, otherFiles: others)
    }

    private static func readPrefix(_ url: URL, count: Int) -> Data? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        return try? handle.read(upToCount: count)
    }
}
