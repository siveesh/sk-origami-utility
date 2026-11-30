import SwiftUI

struct NefExportSheet: View {
    private static let redTip = "Red multiplier (default 2.0, typical 1.0 to 3.0). Higher values make the raw file open cooler (less red), lower values warmer. If images look too orange in Lightroom, raise R; if too blue, lower it."
    private static let blueTip = "Blue multiplier (default 1.5, typical 1.0 to 3.0). Higher values make the raw file open warmer (less blue), lower values cooler. If images look too blue, raise B; if too orange, lower it."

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
                        TextField("Start", text: Binding(get: { store.counter },
                                                         set: { store.counter = $0; store.counterEdited = true }))
                            .frame(width: 70)
                        Text("e.g. \(store.prefix)_\(store.counter).NEF").foregroundStyle(.secondary)
                    }
                }
                GridRow {
                    Text("White balance")
                    HStack {
                        Text("R"); TextField("R", text: $store.wbRed).frame(width: 60)
                            .help(Self.redTip)
                        Text("B"); TextField("B", text: $store.wbBlue).frame(width: 60)
                            .help(Self.blueTip)
                        Toggle("Fill frame (crop)", isOn: $store.fillFrame)
                            .help("On: the image fills the whole sensor frame and the edges are cropped. Off: the whole image is kept and black bars are added.")
                    }
                }
            }
            .disabled(store.isRunning)

            Text("White balance tips: these are the camera's red and blue multipliers that your raw converter will undo, so the picture opens looking like the source. Start with R 2.0 and B 1.5. If the result looks too warm (orange), lower R or raise B; if too cool (blue), raise R or lower B. Change by 0.1 at a time, typical range 1.0 to 3.0. Hover over a field for more.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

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
