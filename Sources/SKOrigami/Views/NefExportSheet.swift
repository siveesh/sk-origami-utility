import SwiftUI

struct NefExportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = NefExportStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Image to NEF").font(.title2).fontWeight(.semibold)
            Text("Wraps JPG, PNG or TIFF images as Nikon mirrorless NEF files using a built-in donor template. Fully local; your images are only read.")
                .font(.callout).foregroundStyle(.secondary)

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text("Images")
                    HStack {
                        Text(store.inputLabel).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button("Choose...") { store.chooseInputs() }
                    }
                }
                GridRow {
                    Text("Camera")
                    HStack {
                        Picker("", selection: $store.selectedModel) {
                            ForEach(store.models, id: \.self) { Text($0).tag($0) }
                            Text(NefExportStore.customName).tag(NefExportStore.customName)
                        }
                        .labelsHidden().frame(width: 140)
                        if store.selectedModel == NefExportStore.customName {
                            Text(store.customTemplate?.lastPathComponent ?? "No template").lineLimit(1)
                            Button("Template...") { store.chooseCustomTemplate() }
                        }
                    }
                }
                GridRow {
                    Text("Output folder")
                    HStack {
                        Text(store.outputDir?.path ?? "Not chosen").lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button("Choose...") { store.chooseOutput() }
                    }
                }
                GridRow {
                    Text("File name")
                    HStack {
                        TextField("Prefix", text: $store.prefix).frame(width: 90)
                        TextField("Start", text: $store.counter).frame(width: 70)
                        Text("e.g. \(store.prefix)_\(store.counter).NEF").foregroundStyle(.secondary)
                    }
                }
                GridRow {
                    Text("White balance")
                    HStack {
                        Text("R"); TextField("R", text: $store.wbRed).frame(width: 60)
                        Text("B"); TextField("B", text: $store.wbBlue).frame(width: 60)
                        Toggle("Fill frame (crop)", isOn: $store.fillFrame)
                    }
                }
            }
            .disabled(store.isRunning)

            if store.isRunning || !store.log.isEmpty {
                ProgressView(value: Double(store.completed), total: Double(max(store.inputs.count, 1)))
                ScrollView {
                    Text(store.log.joined(separator: "\n"))
                        .font(.caption.monospaced())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(height: 110)
            }

            HStack {
                Spacer()
                Button("Convert") { store.convert() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!store.canConvert)
                Button("Done") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(store.isRunning)
            }
        }
        .padding(20)
        .frame(width: 600)
    }
}
