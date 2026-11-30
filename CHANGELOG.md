# Changelog

## 0.4.0

- Added DICOM disc import: read-only scan, checksum-verified Patient/Study/Series backup with JSON report, optional DCMTK-decoded 16-bit grayscale TIFF export, optional eject.
- Added Image to NEF: converts JPG/PNG/TIFF to Nikon Z-series NEF using embedded donor templates; replaces all embedded previews; per-prefix file counter and a default prefix setting.
- Added About window and a bundled Help guide (Help > SK Origami Help).
- New app icon with Default, Dark, Clear and Tinted appearances.
- Licensing: the app is now GPL-3.0 (img2nef encoder). DCMTK 3.7.1 added (BSD-3-Clause).
- Bundle verification now audits every Mach-O for non-embedded dependencies. Release builds are deep-signed with Developer ID (not notarized).

## 2026-06-06

- Added project-specific root governance in `skill.md`.
- Added canonical root documentation expected by SK Project Prestager: `ARCHITECTURE.md`, `PROJECT_CONTEXT.md`, `ROADMAP.md`, `AI_USAGE.md`, `TESTING.md`, `SECURITY.md`, and `CONTRIBUTING.md`.
- Documented local/offline-first behavior, service-layer architecture, test commands, install verification, AI usage policy, and known password-storage risk.
- Cleaned ignored/generated project-folder artifacts: `.DS_Store` files and the SwiftPM `.build` cache. Retained source, documentation, app assets, licenses, Prestager scan metadata, the staged app bundle, and release artifacts.

## Earlier

See `Context.md` for chronological implementation history and `README.md` for current user-facing capabilities.
