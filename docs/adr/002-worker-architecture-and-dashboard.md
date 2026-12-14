# ADR 002: Effect 4 Worker hexagon, React Router 7 Nightlight dashboard, and offline local bundle

## Status

Accepted

## Context

The initial Cloudflare Worker (`worker/index.ts` and `worker/page.ts`) placed all routing, authentication, SQL queries, vector ranking, and an inline HTML/JS viewer into two flat files wrapped in a thin `Effect.tryPromise` layer. It lacked the repository's `build-app` hexagonal boundaries (`domain`/`app`/`adapters`/`runtime`), TypeScript 7 + `@effect/tsgo` diagnostics, Oxlint + anti-slop rules, `dependency-cruiser` enforcement, `knip`, Vitest unit/Miniflare suites, and React Router 7 + shadcn/ui Nightlight dashboard.

At the same time, Muesli must preserve:

- Wire-format compatibility with the native macOS sync client, Keychain verifier (`TOKEN_SHA256`), D1 schema (`removed`, `fragments`, `hidden`, `memory`, `images`), quantized 512-dimension vectors, and scheduled daily memory (`15 3 * * *`).
- Strict surface isolation between `muesli-api.example.com` (API only, `/` returns 404), `muesli.example.com` (read-only dashboard and `/meetings`, `/detail`, `/image`), and local loopback.
- A zero-network offline loopback web experience served by `bridge/web.mjs` and packaged inside `Muesli.app/Contents/Resources/web/`.

## Decision

1. Move pure domain schemas, branded IDs, `Schema.TaggedError` definitions, vector quantization, topic extraction, search reranking, and host-surface policy into `packages/domain` (`@muesli/domain`), importing `effect` only.
2. Implement the Cloudflare Worker in `apps/worker` (`@muesli/worker`) with explicit hexagonal rings:
   - `src/meetings/app/ports/` (`MeetingRepository`, `TokenVerifier`) and single-file `Effect.fn` use cases in `src/meetings/app/`.
   - `src/meetings/adapters/{d1,crypto,http}/` implementing D1 persistence, constant-time SHA-256 verification, and exhaustive `Match` error-to-HTTP mapping.
   - `src/runtime/` wiring `AppLive` once with `effect-cf`'s `Worker.make`, `CloudflareTracer.layer` per event, structured leveled console logging, and a `scheduled()` cron handler.
3. Render the web dashboard using React Router 7 framework mode on `@cloudflare/vite-plugin`, styled with Tailwind v4, shadcn/ui primitives, and the Nightlight dark theme, with `assets.run_worker_first: true` so the Worker enforces host isolation before serving static assets.
4. Build a companion standalone offline bundle (`apps/worker/build/local`) from the exact same `<MuesliDashboard />` component tree using `vite.local.config.ts`. `bridge/web.mjs` serves those static assets over `127.0.0.1` with a strict `script-src 'self'` CSP and no inline scripts, and `scripts/build.sh` copies them into `Muesli.app/Contents/Resources/web/`.

## Consequences

- `pnpm check-worker` enforces `wrangler types`, `react-router typegen`, `oxfmt`, TypeScript 7 + `@effect/tsgo`, type-aware Oxlint + anti-slop, `dependency-cruiser`, `knip`, Vitest (domain, Effect Test-Layer use cases, React UI, and real Miniflare D1 integration), MCP/loopback bridge tests, and `wrangler deploy --dry-run`.
- Local macOS builds (`scripts/build.sh`) rebuild the offline web assets with `pnpm build:worker` on every run to keep the app bundle current.
