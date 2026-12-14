# Muesli

Read docs/CONTEXT.md and docs/runbook.md for architecture, privacy and operations. Use synthetic data for development and testing. The release build is scripts/build.sh. Never check in local meeting data or credentials.

## Development

Run `pnpm format` and `pnpm check-all` on macOS before submitting changes. The Worker-only gate is `pnpm check-worker`. Follow the domain, app, adapter and runtime boundaries described in [ADR 002](docs/adr/002-worker-architecture-and-dashboard.md). Read the installed Effect documentation before changing Effect code.
