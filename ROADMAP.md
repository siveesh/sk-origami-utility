# Roadmap

## Near Term

- Keep canonical governance and documentation current.
- Add Keychain-backed password storage with a safe migration path from `UserDefaults`.
- Add integration tests for encrypted ZIP/7z/RAR extraction behavior.
- Improve destination collision handling before extraction overwrites files.
- Expand manual QA notes for Finder integration and file association setup.

## Medium Term

- Add UI tests for drag-and-drop, Finder-open extraction, Settings, and disk-image queue workflows.
- Add a documented release checklist for signing, notarization, and distribution.
- Improve diagnostics for missing or incompatible helper tools.
- Add clearer archive extraction summaries after batch jobs.

## Long Term

- Evaluate universal helper-tool distribution if Intel support becomes necessary.
- Consider native-library replacements for selected helper-tool workflows where licensing, reliability, and maintenance improve.
- Add optional preservation-oriented checksums for extracted output or generated disk images.

