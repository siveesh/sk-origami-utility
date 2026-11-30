import AppKit
import Foundation
import SwiftUI

@MainActor
final class ArchiveWorkspaceStore: ObservableObject {
    @Published var archives: [ArchiveDocument] = []
    @Published var selectedArchiveID: ArchiveDocument.ID?
    @Published var selectedEntryIDs: Set<ArchiveEntry.ID> = []
    @Published var searchText = ""
    @Published var jobMessage = "Drop archives here or open one from the File menu."
    @Published var isWorking = false
    @Published var isShowingCreateSheet = false
    @Published var isShowingExtractSheet = false
    @Published var isShowingPasswordVault = false
    @Published var isShowingDicomImport = false
    @Published var isShowingNefExport = false
    @Published var diskImageJobs: [DiskImageJob] = []
    @Published var passwordRecords: [PasswordRecord] = []
    @Published var lastError: String?
    @Published var dropBehavior: DropBehavior = .createDiskImage
    @Published var pendingCreateSources: [URL] = []
    @Published var extractionJobs: [ExtractionJob] = []
    @Published var isShowingExtractionPasswordPrompt = false

    let archiveService = ArchiveService()
    let diskImageService = DiskImageService()
    private let passwordVault = PasswordVault()
    private var isCreatingDiskImage = false
    private var isProcessingExtractionQueue = false
    private var isTransientExtractionSession = false
    private var pendingPasswordJobID: ExtractionJob.ID?
    private var extractionProgressWindowController: NSWindowController?

    var extractionProgressWindowHeight: CGFloat {
        let rowHeight: CGFloat = 62
        let chromeHeight: CGFloat = 118
        let emptyHeight: CGFloat = 180
        guard !extractionJobs.isEmpty else { return emptyHeight }
        return min(max(chromeHeight + CGFloat(extractionJobs.count) * rowHeight, 190), 620)
    }

    var selectedArchive: ArchiveDocument? {
        archives.first { $0.id == selectedArchiveID }
    }

    var filteredEntries: [ArchiveEntry] {
        guard let archive = selectedArchive else { return [] }
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return archive.entries
        }
        return archive.entries.filter { $0.path.localizedCaseInsensitiveContains(searchText) }
    }

    var isExtractingArchives: Bool {
        extractionJobs.contains {
            switch $0.state {
            case .queued, .checkingEncryption, .waitingForPassword, .extracting:
                true
            case .done, .failed:
                false
            }
        }
    }

    var pendingPasswordArchiveName: String {
        pendingPasswordJob?.archive.displayName ?? ""
    }

    var savedPasswordForPendingExtraction: String {
        guard let path = pendingPasswordJob?.archive.url.path else { return "" }
        return passwordRecords.first { $0.archivePath == path }?.password ?? ""
    }

    private var pendingPasswordJob: ExtractionJob? {
        guard let pendingPasswordJobID else { return nil }
        return extractionJobs.first { $0.id == pendingPasswordJobID }
    }

    init() {
        passwordRecords = passwordVault.load()
        registerDefaultPreferences()
        AppDelegate.finderOpenHandler = { [weak self] urls in
            Task { @MainActor in
                self?.handleFinderOpenURLs(urls)
            }
        }
        AppDelegate.incomingURLHandler = { [weak self] urls in
            Task { @MainActor in
                self?.handleIncomingURLs(urls)
            }
        }
        if !AppDelegate.pendingOpenURLs.isEmpty {
            let urls = AppDelegate.pendingOpenURLs
            AppDelegate.pendingOpenURLs.removeAll()
            handleFinderOpenURLs(urls)
        }
    }

    func registerDefaultPreferences() {
        UserDefaults.standard.register(defaults: [
            PreferenceKeys.defaultExtractSameLocation: true,
            PreferenceKeys.filterUnnecessaryFiles: true,
            PreferenceKeys.moveArchiveToTrashAfterExtraction: false,
            PreferenceKeys.moveFolderToTrashAfterDiskImageCreation: false,
            PreferenceKeys.quitAfterLastWindowCloses: false
        ])
    }

    func presentOpenPanel() {
        setDropBehavior(.openArchives)
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.title = "Open Archives"
        if panel.runModal() == .OK {
            openArchives(panel.urls)
        }
    }

    func setDropBehavior(_ behavior: DropBehavior) {
        dropBehavior = behavior
        jobMessage = behavior.statusMessage
    }

    func openArchives(_ urls: [URL]) {
        for url in urls {
            let document = ArchiveDocument(url: url, format: ArchiveFormat.infer(from: url), status: .loading)
            archives.insert(document, at: 0)
            selectedArchiveID = document.id
            loadEntries(for: document.id)
        }
    }

    func handleIncomingURLs(_ urls: [URL]) {
        let folders = urls.filter(\.isExistingDirectory)
        let files = urls.filter { !$0.isExistingDirectory }

        switch dropBehavior {
        case .openArchives:
            if !files.isEmpty {
                openArchives(files)
            }
            if !folders.isEmpty {
                lastError = "Open mode accepts archive files. Switch to Disk Image or Create mode for folders."
            }
        case .createArchive:
            presentCreateArchive(sources: urls)
        case .createDiskImage:
            guard !folders.isEmpty else {
                lastError = "Disk Image mode accepts folders. Switch to Open or Create mode for files."
                return
            }
            stageDiskImageFolders(folders)
            if !files.isEmpty {
                lastError = "Disk Image mode ignored file drops. Switch to Create mode to archive files."
            }
        case .extractArchive:
            guard let archiveURL = files.first else {
                lastError = "Extract mode accepts archive files."
                return
            }
            openArchives([archiveURL])
            isShowingExtractSheet = true
        }
    }

    func handleFinderOpenURLs(_ urls: [URL]) {
        let folders = urls.filter(\.isExistingDirectory)
        let files = urls.filter { !$0.isExistingDirectory }

        if !files.isEmpty {
            queueQuickExtractions(files, transient: true)
        }
        if !folders.isEmpty {
            stageDiskImageFolders(folders)
        }
    }

    func queueQuickExtractions(_ urls: [URL], transient: Bool = false) {
        isTransientExtractionSession = isTransientExtractionSession || transient
        var queuedArchivePaths = Set(extractionJobs.map { $0.archive.url.path })
        for url in urls {
            let primaryURL = archiveService.primaryArchiveURL(containing: url)
            guard queuedArchivePaths.insert(primaryURL.path).inserted else { continue }

            let archive = ArchiveDocument(url: primaryURL, format: ArchiveFormat.infer(from: primaryURL))
            extractionJobs.append(ExtractionJob(archive: archive))
        }
        showExtractionProgressWindow()
        if transient {
            closePrimaryAppWindows()
        }
        updateExtractionProgressWindowSize(animated: false)
        processNextExtractionJob()
    }

    func clearFinishedExtractionJobs() {
        extractionJobs.removeAll {
            switch $0.state {
            case .done, .failed:
                true
            default:
                false
            }
        }
        updateExtractionProgressWindowSize()
    }

    func submitQuickExtractionPassword(_ password: String) {
        guard let job = pendingPasswordJob else { return }
        isShowingExtractionPasswordPrompt = false
        pendingPasswordJobID = nil
        performQuickExtraction(job, password: password)
    }

    func cancelQuickExtractionPassword() {
        guard let job = pendingPasswordJob else { return }
        job.state = .failed("Password entry cancelled.")
        isShowingExtractionPasswordPrompt = false
        pendingPasswordJobID = nil
        isProcessingExtractionQueue = false
        processNextExtractionJob()
    }

    private func showExtractionProgressWindow() {
        if extractionProgressWindowController == nil {
            let rootView = ExtractionProgressView().environmentObject(self)
            let window = NSWindow(contentViewController: NSHostingController(rootView: rootView))
            window.title = "Archive Extraction"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 560, height: extractionProgressWindowHeight))
            window.center()
            extractionProgressWindowController = NSWindowController(window: window)
        }
        extractionProgressWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func updateExtractionProgressWindowSize(animated: Bool = true) {
        guard let window = extractionProgressWindowController?.window else { return }
        let contentSize = NSSize(width: 560, height: extractionProgressWindowHeight)
        var frame = window.frame
        let delta = contentSize.height - window.contentLayoutRect.height
        frame.origin.y -= delta
        frame.size.height += delta

        if animated {
            window.animator().setFrame(frame, display: true)
        } else {
            window.setContentSize(contentSize)
        }
    }

    private func closePrimaryAppWindows() {
        let progressWindow = extractionProgressWindowController?.window
        for window in NSApp.windows where window !== progressWindow && !window.isSheet {
            window.close()
        }
    }

    private func processNextExtractionJob() {
        guard !isProcessingExtractionQueue,
              let job = extractionJobs.first(where: { $0.state == .queued }) else { return }
        isProcessingExtractionQueue = true
        job.state = .checkingEncryption

        Task {
            do {
                if try await archiveService.isEncrypted(job.archive.url) {
                    job.state = .waitingForPassword
                    pendingPasswordJobID = job.id
                    isShowingExtractionPasswordPrompt = true
                } else {
                    performQuickExtraction(job, password: "")
                }
            } catch {
                job.state = .failed(error.localizedDescription)
                isProcessingExtractionQueue = false
                finishTransientExtractionSessionIfNeeded()
                processNextExtractionJob()
            }
        }
    }

    private func performQuickExtraction(_ job: ExtractionJob, password: String) {
        job.state = .extracting
        let defaults = UserDefaults.standard
        let destination = defaults.bool(forKey: PreferenceKeys.defaultExtractSameLocation)
            ? job.archive.containingFolder
            : FileManager.default.homeDirectoryForCurrentUser
        let request = ExtractArchiveRequest(
            archive: job.archive,
            selectedEntries: [],
            destination: destination,
            password: password,
            filterUnnecessaryFiles: defaults.bool(forKey: PreferenceKeys.filterUnnecessaryFiles),
            moveArchiveToTrash: defaults.bool(forKey: PreferenceKeys.moveArchiveToTrashAfterExtraction)
        )

        Task {
            do {
                try await archiveService.extractArchive(request)
                if !password.isEmpty {
                    rememberPassword(for: job.archive.url, format: job.archive.format, password: password)
                }
                job.state = .done
            } catch {
                job.state = .failed(error.localizedDescription)
            }
            isProcessingExtractionQueue = false
            updateExtractionProgressWindowSize()
            finishTransientExtractionSessionIfNeeded()
            processNextExtractionJob()
        }
    }

    private func finishTransientExtractionSessionIfNeeded() {
        guard isTransientExtractionSession,
              !isProcessingExtractionQueue,
              !isExtractingArchives,
              !extractionJobs.isEmpty else { return }

        let completedSuccessfully = extractionJobs.allSatisfy { $0.state == .done }
        guard completedSuccessfully else { return }

        isTransientExtractionSession = false
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard let self,
                  !self.isExtractingArchives,
                  self.extractionJobs.allSatisfy({ $0.state == .done }) else { return }

            self.extractionJobs.removeAll()
            self.extractionProgressWindowController?.close()
            self.extractionProgressWindowController = nil
            NSApp.terminate(nil)
        }
    }

    func presentCreateArchive(sources: [URL] = []) {
        setDropBehavior(.createArchive)
        pendingCreateSources = sources
        isShowingCreateSheet = true
    }

    func consumePendingCreateSources() -> [URL] {
        let sources = pendingCreateSources
        pendingCreateSources = []
        return sources
    }

    func presentFolderImagePanel() {
        setDropBehavior(.createDiskImage)
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.title = "Choose Folders"
        panel.prompt = "Add"
        if panel.runModal() == .OK {
            stageDiskImageFolders(panel.urls)
        }
    }

    func stageDiskImageFolders(_ urls: [URL]) {
        for url in urls where url.isExistingDirectory {
            let job = DiskImageJob(
                sourceURL: url,
                outputName: DiskImageService.sanitize(url.lastPathComponent),
                format: .dmg
            )
            diskImageJobs.insert(job, at: 0)
            selectedArchiveID = nil
            jobMessage = "Folder staged for disk image creation."

            Task {
                let detected = await Task.detached(priority: .utility) {
                    DiskImageService.detectFormat(for: url)
                }.value
                job.format = detected
                job.windowsContent = detected == .iso
                job.note = detected == .iso ? "Windows content detected" : ""
            }
        }
    }

    func removeDiskImageJob(_ job: DiskImageJob) {
        diskImageJobs.removeAll { $0.id == job.id && $0.state == .staged }
    }

    func setAllStagedDiskImageJobs(to format: DiskImageFormat) {
        diskImageJobs
            .filter { $0.state == .staged }
            .forEach { job in
                job.format = format
                job.note = format == .iso && job.windowsContent ? "Windows content detected" : ""
            }
    }

    func startDiskImageJobs() {
        let staged = diskImageJobs.filter { $0.state == .staged }
        guard !staged.isEmpty else { return }

        staged.forEach {
            $0.outputName = DiskImageService.sanitize($0.outputName)
            $0.state = .queued
            $0.note = ""
        }
        processNextDiskImageJob()
    }

    func clearFinishedDiskImageJobs() {
        diskImageJobs.removeAll { job in
            switch job.state {
            case .done, .failed:
                true
            default:
                false
            }
        }
    }

    private func processNextDiskImageJob() {
        guard !isCreatingDiskImage, let job = diskImageJobs.first(where: { $0.state == .queued }) else { return }
        isCreatingDiskImage = true
        isWorking = true
        job.state = .creating
        jobMessage = "Creating \(job.outputFileName)..."

        Task {
            do {
                let url = try await diskImageService.createDiskImage(CreateDiskImageRequest(
                    sourceFolder: job.sourceURL,
                    outputName: job.outputName,
                    format: job.format,
                    moveSourceFolderToTrash: UserDefaults.standard.bool(forKey: PreferenceKeys.moveFolderToTrashAfterDiskImageCreation)
                ))
                job.outputURL = url
                job.state = .done
                job.note = ""
                jobMessage = "Created \(url.lastPathComponent)."
            } catch {
                job.state = .failed(error.localizedDescription)
                job.note = error.localizedDescription
                lastError = error.localizedDescription
                jobMessage = "Could not create disk image."
            }
            isCreatingDiskImage = false
            isWorking = diskImageJobs.contains { $0.state == .queued || $0.state == .creating }
            processNextDiskImageJob()
        }
    }

    func loadEntries(for archiveID: ArchiveDocument.ID) {
        guard let index = archives.firstIndex(where: { $0.id == archiveID }) else { return }
        let url = archives[index].url
        isWorking = true
        jobMessage = "Reading \(url.lastPathComponent)..."

        Task {
            do {
                let entries = try await archiveService.listEntries(for: url)
                if let index = archives.firstIndex(where: { $0.id == archiveID }) {
                    archives[index].entries = entries
                    archives[index].status = .ready
                    selectedArchiveID = archiveID
                    jobMessage = "Loaded \(entries.count) item\(entries.count == 1 ? "" : "s")."
                }
            } catch {
                if let index = archives.firstIndex(where: { $0.id == archiveID }) {
                    archives[index].status = .failed(error.localizedDescription)
                }
                lastError = error.localizedDescription
                jobMessage = "Could not read archive."
            }
            isWorking = false
        }
    }

    func createArchive(_ request: CreateArchiveRequest) {
        isWorking = true
        jobMessage = "Creating archive..."
        Task {
            do {
                let url = try await archiveService.createArchive(request)
                if !request.password.isEmpty {
                    rememberPassword(for: url, format: request.format, password: request.password)
                }
                openArchives([url])
                jobMessage = "Created \(url.lastPathComponent)."
                isShowingCreateSheet = false
            } catch {
                lastError = error.localizedDescription
                jobMessage = "Could not create archive."
            }
            isWorking = false
        }
    }

    func extractSelectedArchive(destination: URL, password: String, filter: Bool, moveToTrash: Bool) {
        guard let archive = selectedArchive else { return }
        isWorking = true
        jobMessage = "Extracting \(archive.displayName)..."
        let request = ExtractArchiveRequest(
            archive: archive,
            selectedEntries: selectedEntryIDs,
            destination: destination,
            password: password,
            filterUnnecessaryFiles: filter,
            moveArchiveToTrash: moveToTrash
        )

        Task {
            do {
                try await archiveService.extractArchive(request)
                if !password.isEmpty {
                    rememberPassword(for: archive.url, format: archive.format, password: password)
                }
                jobMessage = "Extraction complete."
                isShowingExtractSheet = false
            } catch {
                lastError = error.localizedDescription
                jobMessage = "Could not extract archive."
            }
            isWorking = false
        }
    }

    func addFilesToSelectedArchive(_ files: [URL]) {
        guard let archive = selectedArchive else { return }
        isWorking = true
        jobMessage = "Adding files to \(archive.displayName)..."
        Task {
            do {
                try await archiveService.addFiles(files, to: archive)
                loadEntries(for: archive.id)
                jobMessage = "Archive updated."
            } catch {
                lastError = error.localizedDescription
                jobMessage = "Could not update archive."
                isWorking = false
            }
        }
    }

    func rememberPassword(for url: URL, format: ArchiveFormat, password: String) {
        let record = PasswordRecord(
            archiveName: url.lastPathComponent,
            archivePath: url.path,
            format: format,
            password: password,
            createdAt: Date()
        )
        passwordRecords.removeAll { $0.archivePath == record.archivePath }
        passwordRecords.insert(record, at: 0)
        passwordVault.save(passwordRecords)
    }

    func deletePasswordRecords(at offsets: IndexSet) {
        passwordRecords.remove(atOffsets: offsets)
        passwordVault.save(passwordRecords)
    }
}
