# SK Origami Architecture

## Product Direction

SK Origami is a macOS SwiftUI utility for local archive workflows: open, inspect, create, modify, extract, and convert common archive formats, plus create DMG and ISO disk images from folders. The app is designed as a normal Dock app with a main archive workspace, Settings scene, Finder open handling, and a transient extraction progress window for Finder-launched extraction.

The product must remain offline-first. Archive contents, folder paths, saved password references, and helper-tool execution stay local unless a future feature is explicitly approved and documented.

## Project Shape

- `Package.swift` is the SwiftPM build entrypoint.
- `Sources/SKOrigami/App` contains the SwiftUI app entrypoint and app delegate.
- `Sources/SKOrigami/Views` contains SwiftUI views for the workspace, sheets, settings, drop targets, password vault, and extraction progress.
- `Sources/SKOrigami/Stores` contains observable app state and workflow coordination.
- `Sources/SKOrigami/Services` contains process-backed archive operations, disk-image creation, password persistence, file associations, and process execution.
- `Sources/SKOrigami/Models` contains archive, disk-image, job, preference, and format models.
- `Sources/SKOrigami/Support` contains small reusable helpers and extensions.
- `Resources` contains app assets and bundled helper tools.
- `Licenses` contains helper-tool license and SBOM material.
- `script` contains build, staging, verification, and release packaging scripts.
- `Tests/SKOrigamiTests` contains SwiftPM tests for core behavior.

## Layering

SwiftUI views render state and trigger user actions. Business workflows belong in stores and services:

- `ArchiveWorkspaceStore` coordinates UI-facing workflow state.
- `ArchiveService` handles archive listing, creation, extraction, multipart family detection, password-required detection, and cleanup options.
- `DiskImageService` handles DMG/ISO creation through `hdiutil` and output-name sanitization.
- `ProcessRunner` handles local executable discovery and subprocess execution.
- `PasswordVault` persists password records locally.
- `FileAssociationService` handles LaunchServices default-app registration.

New features should follow the same pattern: keep command execution, file mutation, path policy, persistence, and format rules outside SwiftUI views.

## Archive Engine

Archive operations are implemented through local command-line tools and bundled helpers:

- ZIP/JAR/APK/DRFX workflows use ZIP-compatible tooling.
- TAR variants use `tar`.
- Gzip extraction uses `gunzip`.
- 7z/RAR/RAR5 extraction uses bundled or installed `7zz`, `unar`, `lsar`, or compatible tools.
- TNEF/winmail.dat extraction uses bundled or installed `tnef`.

Bundled helper tools are preferred from `SK Origami.app/Contents/Resources/Tools/<platform>`. Runtime code must not resolve helpers from the development project folder because an installed app must work after leaving the repository.

RAR/RAR5 are extraction-only formats. DRFX is treated as a ZIP-compatible package with a `.drfx` extension.

## Disk Images

Folder inputs are routed separately from archive files. Disk-image creation uses macOS `hdiutil`:

- DMG uses compressed source-folder output.
- ISO uses hybrid ISO/Joliet output.
- Folders containing `.exe` or `.msi` default to ISO.
- Other folders default to DMG.

Moving source folders to Trash after successful disk-image creation is optional and uses `FileManager.trashItem`.

## File Safety

- Extraction defaults to the archive's containing folder unless the user chooses otherwise.
- Optional cleanup removes `.DS_Store` and `__MACOSX` from extraction destinations.
- Optional post-extraction archive removal moves archives to Trash, including detected multipart family members.
- Disk-image source-folder removal is optional and moves to Trash.
- Bundle verification rejects helper symlinks and literal project paths in the staged app.

## Passwords

`PasswordVault` currently stores password records in `UserDefaults`. This keeps the implementation local, but it is not as strong as Keychain storage. Treat this as a known security limitation and prefer Keychain for future hardening.

## Distribution

`script/stage_app_bundle.sh` stages the SwiftPM executable as a foreground macOS `.app`, compiles the Icon Composer `Resources/AppIcon.icon` document into app icon resources when `actool` is available, copies the layered icon document and `AppIcon.icns` fallback, and then copies bundled helpers and licenses.

`script/package_release.sh` builds a release binary, stages `SK Origami.app`, copies resources, bundled helpers, and licenses, verifies the bundle, applies ad-hoc signing for local distribution testing, and writes ZIP, DMG, PKG, and SHA256 checksum artifacts under `dist/releases`.

Notarization is not part of the current local workflow because it requires Apple Developer signing identity and notary credentials.

## DICOM Disc Import

Code lives in `Sources/SKOrigami/Dicom/`: `DicomHeaderParser` (Part-10 header reader for grouping only), `DicomDiscScanner` (read-only walk, magic-based detection), `DicomImportPlan` (Patient/Study/Series folder plan, sanitized and collision-free), `DicomCopyService` (streamed copy, SHA-256 verify, never overwrites, JSON report), `DicomDecoder` (Swift wrapper), `DicomTiffExporter` (ImageIO 16-bit gray TIFF, decodes from the backup copy rather than the disc). `DicomImportStore` and `DicomImportSheet` provide the UI; a new store instance per sheet means no remembered locations.

Decoding uses DCMTK 3.7.1 (BSD-3-Clause) via the `CDicomDecode` C++ target in `Sources/CDicomDecode`, which links prebuilt arm64 static libraries in `vendor/dcmtk` (rebuild with `script/build_dcmtk.sh`). Licenses: `Licenses/DCMTK-COPYRIGHT.txt` and `Licenses/DCMTK-SBOM.spdx.json`. Signed pixel data is offset by +32768 with the rescale intercept adjusted so `slope * stored + intercept` remains the modality value.

## Image to NEF

`Sources/CNefEncode` is the C NEF lossless encoder from img2nef (GPL-3.0). `Sources/SKOrigami/Nef/` holds `CameraDatabase` (raw dimensions and black levels), `NefConverter` (resample to the sensor grid, RGGB mosaic, encode, merge into a donor template's TIFF structure and swap in a JPEG preview), and `NefTemplateLibrary` (embedded donors in `Contents/Resources/NefTemplates`, sourced from `Resources/NefTemplates`). `NefExportStore` and `NefExportSheet` provide the UI; inputs are read-only and the output folder is chosen per run.

Dependency embedding: no runtime dependency lives outside the bundle. `verify_app_bundle.sh` audits every Mach-O with `otool -L` and rejects non-system, non-bundle libraries.
