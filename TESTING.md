# Testing

## Required Commands

Run the SwiftPM test suite after meaningful changes:

```bash
swift test
```

For app, packaging, helper-tool, or runtime changes, stage and verify the app bundle:

```bash
./script/build_and_run.sh --verify
./script/verify_app_bundle.sh
```

The bundle verifier also confirms embedded NEF templates and that every bundled Mach-O links only system or in-bundle libraries. It checks that the staged app contains the compiled Liquid Glass icon resources (`Assets.car` and `AppIcon.icns`), the source `AppIcon.icon` document, and all bundled helper tools.

Use release packaging verification for distribution changes:

```bash
./script/package_release.sh <version>
```

## Current Automated Coverage

- `ArchiveFormatTests` covers compound extensions, multipart archive family detection, primary archive selection, and password-prompt output detection.
- `DiskImageServiceTests` covers disk-image output-name sanitization and DMG/ISO default detection.
- `DicomDiscScannerTests` covers magic-based DICOM detection, Patient/Study/Series grouping, undefined-length sequences, folder-name sanitization/collisions, and an opt-in scan of a real export.
- `DicomCopyServiceTests` covers verified copy, report writing, no-overwrite, and rejecting a backup folder inside the source.
- `DicomDecoderTests` covers DCMTK decoding (unsigned/signed, rescale, window) and `DicomTiffExporterTests` covers 16-bit TIFF output and ImageDescription.
- `NefExportTests` covers the embedded template list, image collection, a PNG-to-NEF conversion producing a valid TIFF/NEF container, and unknown-camera rejection, replacement of every embedded preview (including the MakerNote preview), default-prefix sanitizing, per-prefix counters, and counter advancement after a conversion.
- Opt-in tests that read `/Users/siveesh/Downloads/2026-10-29 MRI Scan of L Shoulder` skip when it is absent and assert counts only, never patient fields.

## Manual Test Checklist

- Launch the app from the staged `.app`.
- Open a ZIP archive and inspect entries.
- Extract a full archive to the default location.
- Extract selected archive entries.
- Create ZIP and TAR-family archives.
- Create a 7z archive when bundled helpers are present.
- Stage a folder for DMG creation.
- Stage a folder containing `.exe` or `.msi` and confirm ISO is selected by default.
- Confirm optional move-to-Trash settings are off by default and only run when enabled.
- Confirm Finder double-click extraction routes to the transient progress window.
- Confirm Settings displays bundled helper availability.
- Open About (logo 2 is white in Dark Mode) and Help (Contents menu jumps to sections); both come from bundled resources.
- After signing: `codesign --verify --deep --strict` passes and each helper in `Tools/darwin-arm64` shows TeamIdentifier MURZTM33SD.
- Convert Images to NEF: choose an image or folder, camera, output folder; confirm NEF files are written and open in a raw converter (not automated), and the source images are unchanged.
- Import DICOM: choose a disc/folder, confirm counts, pick a backup folder (prompted every time), confirm report, `TIFF/` output, and that eject is off by default and skipped when any file failed verification.
- Confirm file association setup is user-triggered.

## Install Verification

After successful tests and app bundle verification, replace only the same app bundle:

```bash
rm -rf "/Applications/SK Origami.app"
cp -R "dist/SK Origami.app" /Applications/
```

Then verify launch from `/Applications/SK Origami.app`.

## Known Test Gaps

- No automated integration tests currently create and extract real encrypted archives.
- No automated UI tests cover drag-and-drop, Finder-open, or Settings workflows.
- No automated Keychain test exists because password storage currently uses `UserDefaults`.
- No automated release notarization test exists.
