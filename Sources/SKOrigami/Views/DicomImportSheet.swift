import SwiftUI

struct DicomImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = DicomImportStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Import DICOM Disc")
                .font(.title2).fontWeight(.semibold)
            Text("Copies a DICOM disc into Patient / Study / Series folders with checksum verification. Everything stays on this Mac; the disc is only read.")
                .font(.callout).foregroundStyle(.secondary)

            content

            Divider()
            HStack {
                Toggle("Export 16-bit grayscale TIFFs", isOn: $store.exportTIFF)
                Spacer()
                Toggle("Eject disc after import", isOn: $store.ejectAfterImport)
            }
            .disabled(store.isBusy)

            HStack {
                Spacer()
                Button("Choose Disc or Folder...") { store.chooseSource() }
                    .disabled(store.isBusy)
                Button("Import...") { store.startImport() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(store.plan == nil || store.isBusy || store.phase == .finished)
                Button("Done") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(store.isBusy)
            }
        }
        .padding(20)
        .frame(width: 560)
    }

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .idle:
            Text("Choose the mounted disc (usually under /Volumes) or a folder.")
        case .scanning:
            ProgressView("Scanning...")
        case .ready, .finished, .importing:
            if let plan = store.plan {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                    GridRow { Text("Patients"); Text("\(plan.patients.count)") }
                    GridRow { Text("Studies"); Text("\(plan.studyCount)") }
                    GridRow { Text("Series"); Text("\(plan.seriesCount)") }
                    GridRow { Text("DICOM files"); Text("\(plan.dicomFileCount)") }
                    GridRow { Text("Other files"); Text("\(plan.otherFiles.count)") }
                }
            }
            if case let .importing(done, total) = store.phase {
                ProgressView(value: Double(done), total: Double(max(total, 1)))
            }
            if let report = store.report {
                Text("Copied \(report.copiedCount), skipped \(report.skippedCount), failed \(report.failedCount). "
                     + (report.isFullyVerified ? "All files verified." : "Review the report in the backup folder."))
                    .foregroundStyle(report.isFullyVerified ? Color.primary : Color.orange)
                if let tiff = store.tiffSummary {
                    Text("TIFF export: \(tiff.exported) written, \(tiff.failed) failed.")
                }
                if let eject = store.ejectMessage { Text(eject) }
            }
        case .failed(let message):
            Text(message).foregroundStyle(.red)
        }
    }
}
