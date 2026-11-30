import AppKit
import Foundation

/// State for the Image to NEF sheet. A new instance is created each time the sheet opens.
@MainActor
final class NefExportStore: ObservableObject {
    static let customName = "Custom..."

    @Published var inputs: [URL] = []
    @Published var inputLabel = "No images chosen"
    @Published var models: [String] = NefTemplateLibrary.bundled.models
    @Published var selectedModel: String = ""
    @Published var customTemplate: URL?
    @Published var outputDir: URL?
    @Published var prefix: String {
        didSet {
            // Switching prefix loads that prefix's remembered counter, unless the user typed one.
            if !counterEdited { counter = Self.format(naming.nextCounter(for: prefix)) }
        }
    }
    @Published var counter: String
    /// True once the user has typed a counter; their value is kept until the next conversion.
    var counterEdited = false
    private let naming: NefNaming
    @Published var wbRed = "2.0"
    @Published var wbBlue = "1.5"
    @Published var fillFrame = true           // true = fill (crop), false = fit (black bars)
    @Published var isRunning = false
    @Published var completed = 0
    @Published var log: [String] = []

    init(naming: NefNaming = NefNaming()) {
        self.naming = naming
        let start = naming.defaultPrefix
        prefix = start
        counter = Self.format(naming.nextCounter(for: start))
        selectedModel = models.contains("Z9") ? "Z9" : (models.first ?? Self.customName)
    }

    private static func format(_ n: Int) -> String { String(format: "%04d", n) }

    var canConvert: Bool {
        !isRunning && !inputs.isEmpty && outputDir != nil
            && (selectedModel != Self.customName || customTemplate != nil)
    }

    func chooseInputs() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose an image (JPG, PNG, TIFF) or a folder of images."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        setInput(url)
    }

    func setInput(_ url: URL) {
        inputs = NefInputCollector.collect(url)
        inputLabel = inputs.isEmpty ? "No supported images found" : "\(inputs.count) image(s) from \(url.lastPathComponent)"
    }

    func chooseOutput() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.message = "Choose where the NEF files are written."
        panel.prompt = "Choose"
        guard panel.runModal() == .OK else { return }
        outputDir = panel.url
    }

    func chooseCustomTemplate() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.message = "Choose a donor NEF from the target camera."
        guard panel.runModal() == .OK else { return }
        customTemplate = panel.url
    }

    func convert() {
        guard canConvert, let outputDir else { return }
        let templateURL: URL
        let model: String
        if selectedModel == Self.customName {
            guard let custom = customTemplate else { return }
            templateURL = custom
            model = custom.deletingPathExtension().lastPathComponent
        } else {
            guard let url = NefTemplateLibrary.bundled.templateURL(for: selectedModel) else {
                log = ["Missing bundled template for \(selectedModel)."]
                return
            }
            templateURL = url
            model = selectedModel
        }
        let job = (files: inputs, red: Double(wbRed) ?? 2.0, blue: Double(wbBlue) ?? 1.5,
                   mode: fillFrame ? ResizeMode.full : .minimum, prefix: NefNaming.sanitize(prefix).isEmpty ? NefNaming.fallbackPrefix : NefNaming.sanitize(prefix),
                   start: Int(counter) ?? 0)
        isRunning = true
        completed = 0
        log = []
        Task {
            var ok = 0, failed = 0
            for (i, file) in job.files.enumerated() {
                let out = outputDir.appendingPathComponent(NefNaming.fileName(prefix: job.prefix, counter: job.start + i))
                do {
                    try await NefConverter.convert(
                        inputPath: file.path, templatePath: templateURL.path, outputPath: out.path,
                        cameraModel: model, wbRed: job.red, wbBlue: job.blue, resizeMode: job.mode,
                        progress: { [weak self] message in
                            if message.hasPrefix("Embedded") { Task { @MainActor in self?.log.append(message) } }
                        })
                    ok += 1
                    log.append("OK  \(file.lastPathComponent) -> \(out.lastPathComponent)")
                } catch {
                    failed += 1
                    log.append("FAILED  \(file.lastPathComponent): \(error)")
                }
                completed = i + 1
            }
            // Advance the remembered counter past every number this run used.
            let next = job.start + job.files.count
            naming.record(prefix: job.prefix, next: next)
            counterEdited = false
            if prefix == job.prefix { counter = Self.format(next) }
            log.append("Done: \(ok) converted, \(failed) failed. Next file: \(NefNaming.fileName(prefix: job.prefix, counter: next)).")
            isRunning = false
        }
    }
}
