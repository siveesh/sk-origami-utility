# SK Origami Project Skill

## Purpose

Use this skill when modifying, testing, documenting, packaging, or reviewing SK Origami.

SK Origami is a local/offline-first macOS SwiftUI archive utility. It opens, inspects, creates, modifies, and extracts archive formats through native macOS tools and bundled helper binaries, and it creates DMG/ISO disk images through `hdiutil`.

## Required Reading

Before making changes, read the smallest relevant set from:

1. `AGENTS.md`
2. `skill.md`
3. `ARCHITECTURE.md`
4. `PROJECT_CONTEXT.md`
5. `TESTING.md`
6. `SECURITY.md` when touching passwords, file paths, helper tools, extraction, disk images, packaging, or distribution
7. The Siveesh Agentic Governance Framework source of truth:
   - `/Users/siveesh/Documents/My Backups/Codex Projects/SK_Agentic_Governance_Framework`
   - `/Applications/SK Project Prestager.app/Contents/Resources/GovernanceFramework`

## Project Rules

- Preserve local/offline-first behavior.
- Keep archive, disk-image, file-association, password, and process execution behavior in services or stores, not SwiftUI views.
- Treat user archives, folders, passwords, and generated disk images as user data.
- Do not delete, overwrite, move to Trash, or replace user files unless the existing UI option or user instruction explicitly asks for it.
- Prefer native Apple frameworks and Swift Package Manager.
- Do not add cloud services, telemetry, network calls, or AI model usage without explicit approval and documentation.
- Keep bundled helper tools inside the staged app bundle; runtime code must not depend on project-folder helper paths.
- Keep RAR/RAR5 extraction-only unless licensing and capability documentation are updated.
- Preserve Apple Silicon helper verification unless the architecture support plan changes.

## Validation

After meaningful changes:

1. Run `swift test`.
2. Run `./script/build_and_run.sh --verify` when app changes or packaging/runtime behavior changes.
3. Run `./script/verify_app_bundle.sh` after staging an app bundle.
4. If validation succeeds and an app build was produced, replace only `/Applications/SK Origami.app` with the verified staged bundle.
5. Report changed files, commands run, install path, failures, known issues, and residual risks.

