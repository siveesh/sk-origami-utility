# Security

## Security Model

SK Origami is a local macOS utility. It should not upload archives, folder paths, passwords, extracted files, disk images, diagnostics, or helper-tool output without explicit user approval and updated documentation.

The primary security goals are user-data safety, predictable local execution, recoverability, and transparent helper-tool distribution.

## Sensitive Data

- Archive files and extracted contents.
- Source folders used to create disk images.
- Saved password records.
- File paths received from Finder, drag-and-drop, and open panels.
- Helper-tool stderr/stdout, which may contain file names or paths.

## Current Password Storage

`PasswordVault` stores password records in `UserDefaults`. This is local but not ideal for secrets. Treat this as a known risk. Future hardening should migrate saved passwords to Keychain while preserving user control and migration recoverability.

## File Mutation Policy

- Deleting user files is prohibited.
- Optional archive removal uses Trash only after successful extraction.
- Optional source-folder removal uses Trash only after successful disk-image creation.
- Install scripts should replace only `/Applications/SK Origami.app`, never unrelated applications.
- Build cleanup must not remove archives, databases, release artifacts marked for retention, or user files.

## Helper Tools

Bundled helper tools must be copied into the app bundle and verified:

- No symlinks inside the staged bundle.
- No helper path resolving outside the staged bundle.
- No literal project-folder path embedded in the staged bundle.
- Licenses and SBOM files must stay with distributed helper binaries.

## Network and AI Policy

SK Origami currently has no AI model layer and should not require network access for core workflows. Any future AI or network feature must be opt-in, documented in `AI_USAGE.md`, and preserve offline behavior for existing archive workflows.

## Known Risks

- Password records are stored in `UserDefaults` rather than Keychain.
- Archive extraction relies on external tools; malicious archives may trigger parser bugs in those tools.
- Extracted files can overwrite files in the chosen destination when extraction tools run with overwrite options.
- File names and paths can appear in local process output and error messages.

## Recommended Hardening

- Migrate password records to Keychain.
- Add integration tests for encrypted archives and overwrite handling.
- Add clearer destination collision behavior before extraction.
- Consider quarantine-aware handling for extracted files.

