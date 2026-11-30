# SK Origami

SK Origami is a macOS SwiftUI utility for opening, inspecting, creating, modifying, and extracting common archive formats. It can also create DMG and ISO disk images from folders.

## Features

- Choose a toolbar mode to control drag-and-drop behavior.
- Drop archive files to open or extract them.
- Drop files or folders to prefill a new archive.
- Drop folders to stage DMG or ISO disk image creation.
- Default folders containing `.exe` or `.msi` files to ISO; default other folders to DMG.
- View archive contents without extracting.
- Search archive entries.
- Extract an entire archive or selected entries.
- Create ZIP, JAR, DRFX, TAR, tar.gz, tar.xz, tar.bz2, and 7z archives.
- Split new ZIP and 7-Zip archives into user-sized multipart volumes.
- Modify ZIP-style archives by adding files.
- Extract ZIP, JAR, APK, DRFX, TAR variants, Gzip, 7z, RAR/RAR5, and TNEF/winmail.dat when compatible local tools are installed.
- Extract common multipart archive families such as `.7z.001`, `.zip`/`.z01`, `.part1.rar`, and `.r00`.
- Collapse selected multipart archive parts into one Finder extraction job instead of listing each part separately.
- Uses bundled helper tools first, so 7z/RAR/TNEF extraction works without requiring the user to install Homebrew tools separately on supported macOS ARM builds.
- Extracts associated archive files from Finder double-clicks using the saved extraction settings and shows only a transient extraction progress window instead of the main app window.
- Resizes the extraction progress window to match the number of queued archives, then clears successful jobs and quits after all Finder-launched extractions complete.
- Prompts for a password during Finder extraction only when the archive is encrypted.
- Detects password prompts from helper tools so encrypted RAR/RAR5 files proceed to password entry instead of failing during preflight.
- Accepts folders through Finder Open With, Dock drops, and the **Create Disk Image with SK Origami** Finder Service.
- Store archive passwords for later reference.
- Filter `.DS_Store` and `__MACOSX`.
- Move archives to Trash after successful extraction, including all detected parts of multipart archives.
- Move source folders to Trash after successful disk image creation when enabled.
- Use system appearance automatically.

## Drag and Drop Modes

The main toolbar controls what SK Origami does with dropped items:

- **Open**: open dropped archive files.
- **Create**: add dropped files or folders to a new archive.
- **Image**: stage dropped folders for DMG or ISO creation.
- **Extract**: open a dropped archive and show extraction options.

Each toolbar icon has a hover tooltip. The password-key icon opens saved archive passwords and does not change drop behavior.

## Requirements

- macOS 14 or later.
- Swift 5.9 or later.
- RAR/RAR5 extraction is handled by bundled `7zz`/`unar` helpers. RAR creation is intentionally not included.
- DMG/ISO creation uses macOS `/usr/bin/hdiutil`.

## Build and Run

```bash
./script/build_and_run.sh
```

The script builds the SwiftPM app, stages `dist/SK Origami.app`, copies the app icon, and launches the app as a foreground macOS application.

## Install Locally

```bash
rm -rf "/Applications/SK Origami.app"
cp -R "dist/SK Origami.app" /Applications/
```

After installation, open `SK Origami > Settings > File Associations` and use **Set Default** if you want Finder double-clicks for supported archives to open in SK Origami.

## Package Release

```bash
./script/package_release.sh 0.3.3
```

Release artifacts are written to `dist/releases`:

- `SK-Origami-0.3.3-macOS-arm64.zip`
- `SK-Origami-0.3.3-macOS-arm64.dmg`
- `SK-Origami-0.3.3-macOS-arm64.pkg`
- `SHA256SUMS.txt`

The release workflow creates a SwiftPM release build, stages `SK Origami.app`, copies bundled helper tools into the app bundle, verifies no helper links back to the project folder, applies ad-hoc signing, and creates ZIP, DMG, and PKG artifacts. Notarization is not included because it requires Apple Developer signing and notary credentials.

## Tests

```bash
swift test
```

## Icon

The app icon source is stored as an Apple Icon Composer document at `Resources/AppIcon.icon`: a teal folded-paper diamond with a zipper down the centre fold, built from three glass layers (paper sheet, fold facets, zipper). It defines explicit Default (light), Dark and Tinted fills, and the glass layers render correctly in the system Clear styles. Preview any appearance with Icon Composer's `ictool --export-image --rendition <Default|Dark|ClearLight|ClearDark|TintedLight|TintedDark>`.

`script/stage_app_bundle.sh` compiles the `.icon` document with `actool` when the installed Xcode toolchain supports it, copies the layered `AppIcon.icon` document into the app bundle, writes `Assets.car`, and keeps `Resources/AppIcon.icns` as the compatibility fallback.

The flattened marketing/communication export is stored at `Resources/Images/AppIconMarketing.png`. `Resources/Images/AppIconSource.png` and `Resources/AppIcon.icns` are generated from the same Icon Composer document.

## Bundled Tools

Bundled archive helpers live in `Resources/Tools/darwin-arm64`. License and SBOM files live in `Licenses` and are copied into the app bundle by `script/build_and_run.sh`.

Bundled helpers are Apple Silicon only. `script/verify_bundled_tools.sh` rejects Intel-only helper binaries before the app is built, and `script/verify_app_bundle.sh` confirms the staged `.app` contains copied helpers instead of links back to the project folder.

## DICOM Disc Import

**File > Import DICOM Disc...** (Shift-Cmd-D) or the toolbar DICOM button opens an import sheet. Choose a mounted disc or folder; SK Origami finds DICOM files by their Part-10 header (no DICOMDIR or file extension required), then copies them into `Patient/Study/Series` folders in a backup folder you pick every time. Each file is SHA-256 verified against a fresh read of the copy, nothing is overwritten, and a JSON report is written to the backup folder. Non-DICOM extras (PDF, video, viewers) are copied under `Other/`.

Optionally, images are decoded with the bundled DCMTK libraries and written to `TIFF/` as 16-bit grayscale TIFFs; rescale slope/intercept and window center/width are stored in the TIFF ImageDescription. Ejecting the disc afterward is off by default and only happens after a fully verified copy. The feature is local-only: no network, no logging of patient fields, and the source disc is never written to. Only the first frame of single-sample grayscale images is exported.

## Image to NEF

**File > Convert Images to NEF...** (Shift-Cmd-E) or the toolbar NEF button wraps JPG, PNG or TIFF images as Nikon mirrorless NEF (lossless-compressed raw) files. Pick an image or folder, a camera model (11 Z-series donor templates are embedded, or choose your own donor NEF), an output folder, a file-name prefix/counter, and white-balance multipliers. The input images are only read. The file name counter is remembered per prefix and advances after every conversion (type a counter to override it once); the default prefix is set in Settings > General > Image to NEF. Each converted file replaces all embedded JPEG previews, and the sheet logs how many were embedded. It is fully local and based on [img2nef](#license).

## Embedded dependencies

Everything the app needs is inside `SK Origami.app`: the DICOM decoder (DCMTK) and the NEF encoder are statically compiled into the executable, and the archive helpers, NEF templates and licenses are copied into `Contents/Resources`. `script/verify_app_bundle.sh` fails the build if any bundled Mach-O links a library outside the system or the bundle (for example Homebrew paths).

## License

SK Origami is licensed under the GNU General Public License v3.0 (see `LICENSE`) because it includes the GPL-3.0 NEF encoder from img2nef (Copyright (c) 2025, Horshack). Third-party notices and SBOMs for DCMTK, img2nef, 7-Zip, unar and tnef are in `Licenses/`.

## About, Help and signing

**SK Origami > About SK Origami** shows the logos, version and contact links (the portrait logo inverts in Dark Mode). **Help > SK Origami Help** opens `Help.md`, a full guide to every screen and feature; it is bundled in the app and edited in the repository root.

`script/sign_app.sh <app> [identity]` deep-signs a staged bundle with the Developer ID Application certificate (every nested Mach-O first, then the app, with Hardened Runtime and a secure timestamp). It does not notarize. The timestamp step contacts Apple's timestamp server at signing time; the app itself never uses the network.
