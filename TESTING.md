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

The bundle verifier checks that the staged app contains the compiled Liquid Glass icon resources (`Assets.car` and `AppIcon.icns`), the source `AppIcon.icon` document, and all bundled helper tools.

Use release packaging verification for distribution changes:

```bash
./script/package_release.sh <version>
```

## Current Automated Coverage

- `ArchiveFormatTests` covers compound extensions, multipart archive family detection, primary archive selection, and password-prompt output detection.
- `DiskImageServiceTests` covers disk-image output-name sanitization and DMG/ISO default detection.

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
