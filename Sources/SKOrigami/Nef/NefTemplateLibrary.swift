import Foundation

/// Donor NEF templates embedded in the app bundle (Contents/Resources/NefTemplates).
struct NefTemplateLibrary {
    var directory: URL?

    static let bundled = NefTemplateLibrary(
        directory: Bundle.main.resourceURL?.appendingPathComponent("NefTemplates")
    )

    /// Camera models that have a template and a camera-database entry, sorted.
    var models: [String] {
        guard let directory,
              let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return [] }
        return files
            .filter { $0.lowercased().hasSuffix(".nef") }
            .map { ($0 as NSString).deletingPathExtension }
            .filter { CameraDatabase.getCamera(model: $0) != nil }
            .sorted()
    }

    func templateURL(for model: String) -> URL? {
        guard let url = directory?.appendingPathComponent(model + ".NEF"),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }
}

enum NefInputCollector {
    static let extensions: Set<String> = ["jpg", "jpeg", "png", "tif", "tiff"]

    /// Returns image files for a file or folder (recursive), sorted by path. Read-only.
    static func collect(_ url: URL) -> [URL] {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return [] }
        if !isDir.boolValue { return extensions.contains(url.pathExtension.lowercased()) ? [url] : [] }
        guard let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return [] }
        return e.compactMap { $0 as? URL }
            .filter { extensions.contains($0.pathExtension.lowercased()) }
            .sorted { $0.path < $1.path }
    }
}
