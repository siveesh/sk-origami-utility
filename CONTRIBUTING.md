# Contributing

## Ground Rules

- Read `AGENTS.md`, `skill.md`, `ARCHITECTURE.md`, `PROJECT_CONTEXT.md`, and `TESTING.md` before making changes.
- Preserve local/offline-first app behavior.
- Keep business logic outside SwiftUI views.
- Treat archives, extracted files, source folders, passwords, and generated disk images as user data.
- Avoid new dependencies unless the benefit, license, maintenance status, and replacement option are documented.
- Do not add cloud services, telemetry, or AI model usage without explicit approval.

## Development Workflow

1. Inspect the existing implementation and documentation.
2. Make the smallest coherent change.
3. Add or update focused tests when touching core logic.
4. Run `swift test`.
5. For app or packaging changes, run `./script/build_and_run.sh --verify`.
6. Update affected documentation and `CHANGELOG.md`.
7. Report changed files, commands run, results, and remaining risks.

## App Installation

Only after successful validation, replace the local test app with the same app name:

```bash
rm -rf "/Applications/SK Origami.app"
cp -R "dist/SK Origami.app" /Applications/
```

Do not overwrite unrelated applications or remove user data.

## Security and Privacy

Review `SECURITY.md` before changing password storage, archive extraction, helper-tool lookup, process execution, file associations, Finder handling, disk-image creation, packaging, or install behavior.

