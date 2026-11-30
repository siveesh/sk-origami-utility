# AI Usage

## Current App Behavior

SK Origami does not use AI models, cloud inference, telemetry, or network-backed automation in the application runtime.

Core workflows are local:

- Archive inspection, creation, modification, and extraction.
- DMG/ISO creation.
- Finder open handling.
- File association registration.
- Password record storage.

## Development Transparency

AI coding agents may assist with development when they follow `AGENTS.md`, `skill.md`, and the Siveesh Agentic Governance Framework. Agent changes must be validated with the commands in `TESTING.md` and documented in `CHANGELOG.md` when user-facing, architectural, security, or workflow behavior changes.

## Future AI Policy

Any future AI capability must be explicitly approved before implementation and must document:

- Purpose and user benefit.
- Local model versus cloud service behavior.
- Data sent to any model or service.
- Model storage location and user controls.
- Offline fallback behavior.
- Privacy and security risks.

Existing archive workflows must remain usable offline.

