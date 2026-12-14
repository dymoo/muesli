import { Effect } from "effect";
import { Worker, type WorkerEnvironment } from "effect-cf";

import { type DashboardHandler, routeHttpRequest } from "../meetings/adapters/http/apiRouter.ts";
import { rebuildMemory } from "../meetings/index.ts";
import { reportUnhandledCause } from "../platform/logger.ts";
import { AppLive, EventLive } from "./layers.ts";

const DASHBOARD_SECURITY_HEADERS = [
  ["x-content-type-options", "nosniff"],
  ["x-frame-options", "DENY"],
  ["referrer-policy", "no-referrer"],
  [
    "content-security-policy",
    "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'",
  ],
] as const;

export function withDashboardSecurityHeaders(response: Response): Response {
  const secured = new Response(response.body, response);

  for (const [name, value] of DASHBOARD_SECURITY_HEADERS) {
    if (!secured.headers.has(name)) {
      secured.headers.set(name, value);
    }
  }

  return secured;
}

const scheduledRebuildMemory = rebuildMemory().pipe(
  Effect.tap(() => Effect.logInfo("Scheduled memory rebuild finished")),
  Effect.tapError((error) =>
    Effect.logError("Scheduled memory rebuild failed").pipe(
      Effect.annotateLogs({ errorTag: error._tag, operation: error.operation }),
    ),
  ),
  Effect.asVoid,
);

/**
 * Builds the `effect-cf` Worker entrypoint class with `AppLive` wired once and
 * `CloudflareTracer.layer` installed per invocation. Kept separate from the React Router
 * virtual server build import so Miniflare integration tests can exercise the real Worker.
 */
export function createMuesliWorker(renderDashboard: DashboardHandler<WorkerEnvironment>) {
  const fetchEffect = Effect.gen(function* () {
    const request = yield* Worker.NativeRequest;

    return yield* routeHttpRequest(request, renderDashboard);
  }).pipe(Effect.withSpan("MuesliWorker.fetch"));

  return class MuesliWorker extends Worker.make(AppLive, {
    eventLayer: EventLive,
    fetch: fetchEffect,
  }) {
    override scheduled(): Promise<void> {
      return this[Worker.RunSymbol](scheduledRebuildMemory, {
        onFailure: (cause) => reportUnhandledCause("scheduled", cause),
      });
    }
  };
}
