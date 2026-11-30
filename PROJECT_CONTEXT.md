# SK Origami Project Context

## Current Status

SK Origami is an existing SwiftPM macOS app. The current implemented scope includes archive opening, inspection, creation, modification for ZIP-style archives, extraction, multipart archive family handling, bundled helper-tool support, Finder double-click extraction, folder-to-DMG/ISO creation, Settings, password records, local release packaging, and an Icon Composer layered Liquid Glass app icon with a flattened marketing export.

The app has release artifacts under `dist/releases` and has previously installed a validated local copy to `/Applications/SK Origami.app`.

## Product Goals

- Provide a focused macOS archive utility with fast drag-and-drop workflows.
- Keep archive and disk-image work local by default.
- Make common archive cleanup options explicit and reversible where practical.
- Support Finder integration without requiring users to install Homebrew tools.
- Keep helper-tool licensing visible through repository license/SBOM files.

## Important Constraints

- Preserve local/offline-first behavior.
- Keep user archives, folders, saved passwords, and generated images under user control.
- Keep business logic outside SwiftUI views.
- Do not add cloud AI, telemetry, or network workflows without explicit approval.
- Do not weaken bundle verification for helper tools.
- Do not overwrite unrelated apps or user files during local install.

## Existing Knowledge Sources

- `README.md` documents user-facing features and commands.
- `ARCHITECTURE.md` is the canonical architecture reference.
- `architecture.md` is older lowercase architecture context retained for continuity.
- `Context.md` is older chronological implementation context retained for continuity.
- `.project-prestager/scan-report.md` records the readiness gap that led to this documentation pass.

## Privacy-Sensitive Areas

- `Sources/SKOrigami/Services/PasswordVault.swift`
- `Sources/SKOrigami/Views/PasswordVaultView.swift`
- Archive extraction and post-extraction Trash behavior.
- Disk-image creation and optional source-folder Trash behavior.
- Finder-open handling and file association behavior.
