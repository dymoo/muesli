import { Effect } from "effect";
import { WorkerEnvironment } from "effect-cf";
import { type ServerBuild, createRequestHandler } from "react-router";
import * as virtualBuild from "virtual:react-router/server-build";

import { createMuesliWorker, withDashboardSecurityHeaders } from "./workerFactory.ts";

const { basename, allowedActionOrigins, unstable_getCriticalCss, ...required } = virtualBuild;

const serverBuild: ServerBuild = {
  ...required,
  ...(basename === undefined ? undefined : { basename }),
  ...(allowedActionOrigins === undefined ? undefined : { allowedActionOrigins }),
  ...(unstable_getCriticalCss === undefined ? undefined : { unstable_getCriticalCss }),
};

const reactRouterHandler = createRequestHandler(serverBuild, import.meta.env.MODE);

const renderDashboard = Effect.fn("MuesliWorker.renderDashboard")(function* (request: Request) {
  const env = yield* WorkerEnvironment;

  if ("ASSETS" in env && env.ASSETS !== undefined) {
    const assetResponse = yield* Effect.promise(() => env.ASSETS.fetch(request));

    if (assetResponse.status !== 404) {
      return withDashboardSecurityHeaders(assetResponse);
    }
  }

  const pageResponse = yield* Effect.promise(() => reactRouterHandler(request));

  return withDashboardSecurityHeaders(pageResponse);
});

export default class Muesli extends createMuesliWorker(renderDashboard) {}
