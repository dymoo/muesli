# Native meeting client and local verification

The native client uses SwiftUI and FluidAudio. SwiftPM supplies the native app and XCTest. ScreenCaptureKit, Vision, EventKit, speech recognition, sentence embeddings and Foundation Models use Apple system frameworks. FluidAudio supplies streaming Sortformer. The local MCP bridge uses Node built-ins and stdio so it can run independently of the app's UI.

The optional Worker uses strict TypeScript, Effect, effect-cf, native D1 statements and a shared read-only HTML viewer. A local Node process serves that same viewer over loopback when requested. This keeps the offline viewer usable without a separate deployed frontend. A disposable Wrangler process exercises the actual Worker runtime and SQLite bindings. The repository gate covers formatting, typechecking, XCTest, bridge tests, Worker integration and deployment dry-run.

See [ADR 002](002-worker-architecture-and-dashboard.md) for the current web architecture.
