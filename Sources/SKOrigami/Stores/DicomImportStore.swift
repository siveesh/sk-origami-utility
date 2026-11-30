import AppKit
import Foundation

/// State for the DICOM disc import sheet. A fresh instance is created every time the sheet opens,
/// so no source or backup location is remembered. Never log plan or file contents (patient data).
@MainActor
final class DicomImportStore: ObservableObject {
    enum Phase: Equatable {
        case idle
        case scanning
        case ready
        case importing(done: Int, total: Int)
        case finished
        case failed(String)
    }

    @Published var phase: Phase = .idle
    @Published var plan: DicomImportPlan?
    @Published var exportTIFF = true
    @Published var ejectAfterImport = false      // off by default
    @Published var report: DicomCopyReport?
    @Published var tiffSummary: DicomTiffExportSummary?
    @Published var ejectMessage: String?

    var isBusy: Bool {
        switch phase {
        case .scanning, .importing: return true
        default: return false
        }
    }

    func chooseSource() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Volumes")
        panel.message = "Choose the DICOM disc or folder to import."
        panel.prompt = "Scan"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        scan(url)
    }

    func scan(_ source: URL) {
        phase = .scanning
        plan = nil; report = nil; tiffSummary = nil; ejectMessage = nil
        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try DicomDiscScanner().scan(source: source)
                }.value
                plan = result
                phase = .ready
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    /// Asks for the backup folder every time, then copies, verifies, and optionally exports TIFFs.
    func startImport() {
        guard let plan, !isBusy else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose the backup folder for this import."
        panel.prompt = "Import Here"
        guard panel.runModal() == .OK, let backup = panel.url else { return }

        let exportTIFF = exportTIFF
        phase = .importing(done: 0, total: plan.dicomFileCount + plan.otherFiles.count)
        Task {
            do {
                let (copyReport, summary) = try await Task.detached(priority: .userInitiated) { [weak self] () -> (DicomCopyReport, DicomTiffExportSummary?) in
                    let report = try DicomCopyService().copy(plan: plan, to: backup) { done, total in
                        Task { @MainActor in self?.phase = .importing(done: done, total: total) }
                    }
                    let tiffs = exportTIFF ? DicomTiffExporter.exportAll(report: report, backupRoot: backup) : nil
                    return (report, tiffs)
                }.value
                report = copyReport
                tiffSummary = summary
                phase = .finished
                if ejectAfterImport { eject(plan.sourceRoot, verified: copyReport.isFullyVerified) }
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private func eject(_ source: URL, verified: Bool) {
        guard verified else {
            ejectMessage = "Not ejected: some files were skipped or failed verification."
            return
        }
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: source)
            ejectMessage = "Disc ejected."
        } catch {
            ejectMessage = "Could not eject: \(error.localizedDescription)"
        }
    }
}
