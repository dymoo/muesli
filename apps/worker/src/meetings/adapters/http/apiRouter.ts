import {
  DeleteMeetingInput,
  DetailInput,
  ForbiddenHost,
  ForgetTopicInput,
  type HostKind,
  ImageInput,
  InvalidRequest,
  MAX_REQUEST_BODY_BYTES,
  type MeetingsError,
  MethodNotAllowed,
  PayloadTooLarge,
  PutFragmentInput,
  RouteNotFound,
  SearchInput,
  classifyHost,
  isApiPathAllowedForHost,
  isDashboardPathAllowed,
  isHealthPath,
} from "@muesli/domain";
import { Effect, Match, Schema } from "effect";

import { checkReadiness } from "../../app/checkReadiness.ts";
import { deleteMeeting } from "../../app/deleteMeeting.ts";
import { forgetTopic } from "../../app/forgetTopic.ts";
import { getMeetingDetail } from "../../app/getMeetingDetail.ts";
import { getSnapshotImage } from "../../app/getSnapshotImage.ts";
import { listMeetings } from "../../app/listMeetings.ts";
import { listMemory } from "../../app/listMemory.ts";
import { TokenVerifier } from "../../app/ports/TokenVerifier.ts";
import { putFragment } from "../../app/putFragment.ts";
import { rebuildMemory } from "../../app/rebuildMemory.ts";
import { searchMeetings } from "../../app/searchMeetings.ts";

const NO_STORE_HEADERS = {
  "cache-control": "no-store",
  "x-content-type-options": "nosniff",
  "referrer-policy": "no-referrer",
} as const;

type JsonPayload =
  | null
  | { readonly ok: true }
  | Readonly<Record<string, never>>
  | ReadonlyArray<Readonly<Record<string, string | number>>>
  | Readonly<Record<string, string | number>>;

function jsonResponse(body: JsonPayload, status = 200): Response {
  return Response.json(body, {
    status,
    headers: NO_STORE_HEADERS,
  });
}

const mapErrorToResponse = Match.type<MeetingsError>().pipe(
  Match.tag("InvalidRequest", () => jsonResponse({}, 400)),
  Match.tag("Unauthorized", () => jsonResponse({}, 401)),
  Match.tag("AuthConfigError", () => jsonResponse({}, 401)),
  Match.tag("ForbiddenHost", () => jsonResponse({}, 404)),
  Match.tag("RouteNotFound", () => jsonResponse({}, 404)),
  Match.tag("MethodNotAllowed", () => jsonResponse({}, 405)),
  Match.tag("PayloadTooLarge", () => jsonResponse({}, 413)),
  Match.tag("StorageError", () => jsonResponse({}, 503)),
  Match.tag("DatabaseUnavailableError", () => jsonResponse({}, 503)),
  Match.exhaustive,
);

function decodeJsonBody<A, E>(schema: Schema.Codec<A, E>, raw: string) {
  return Schema.decodeEffect(Schema.fromJsonString(schema))(raw).pipe(
    Effect.mapError(() => new InvalidRequest({ reason: "Request payload failed schema validation" })),
  );
}

const readBoundedText = Effect.fn("HttpAdapter.readBoundedText")(function* (request: Request) {
  const raw = yield* Effect.tryPromise({
    try: () => request.text(),
    catch: () => new InvalidRequest({ reason: "Could not read request body" }),
  });

  if (raw.length > MAX_REQUEST_BODY_BYTES) {
    return yield* new PayloadTooLarge({ limitBytes: MAX_REQUEST_BODY_BYTES });
  }

  return raw;
});

const parseJsonObjectPresence = Effect.fn("HttpAdapter.parseJsonObjectPresence")(function* (raw: string) {
  yield* Schema.decodeEffect(Schema.fromJsonString(Schema.Unknown))(raw).pipe(
    Effect.mapError(() => new InvalidRequest({ reason: "Malformed JSON body" })),
  );
});

const dispatchApiPost = Effect.fn("HttpAdapter.dispatchApiPost")(function* (pathname: string, raw: string) {
  switch (pathname) {
    case "/meetings": {
      yield* parseJsonObjectPresence(raw);

      return jsonResponse(yield* listMeetings());
    }

    case "/detail": {
      const input = yield* decodeJsonBody(DetailInput, raw);

      return jsonResponse(yield* getMeetingDetail(input));
    }

    case "/image": {
      const input = yield* decodeJsonBody(ImageInput, raw);

      return jsonResponse(yield* getSnapshotImage(input));
    }

    case "/put": {
      const input = yield* decodeJsonBody(PutFragmentInput, raw);

      return jsonResponse(yield* putFragment(input));
    }

    case "/delete": {
      const input = yield* decodeJsonBody(DeleteMeetingInput, raw);

      return jsonResponse(yield* deleteMeeting(input));
    }

    case "/search": {
      const input = yield* decodeJsonBody(SearchInput, raw);

      return jsonResponse(yield* searchMeetings(input));
    }

    case "/dream": {
      yield* parseJsonObjectPresence(raw);

      return jsonResponse(yield* rebuildMemory());
    }

    case "/memory": {
      yield* parseJsonObjectPresence(raw);

      return jsonResponse(yield* listMemory());
    }

    case "/forget": {
      const input = yield* decodeJsonBody(ForgetTopicInput, raw);

      return jsonResponse(yield* forgetTopic(input));
    }

    default: {
      return yield* new RouteNotFound({ path: pathname });
    }
  }
});

const handleHealthRequest = Effect.fn("HttpAdapter.handleHealthRequest")(function* (
  method: string,
  pathname: string,
) {
  if (method !== "GET") {
    return yield* new MethodNotAllowed({ method });
  }

  if (pathname === "/api/health") {
    return jsonResponse({ ok: true });
  }

  return jsonResponse(yield* checkReadiness());
});

const handleAuthenticatedApi = Effect.fn("HttpAdapter.handleAuthenticatedApi")(function* (
  request: Request,
  hostKind: HostKind,
  pathname: string,
) {
  if (!isApiPathAllowedForHost(hostKind, pathname)) {
    return yield* new RouteNotFound({ path: pathname });
  }

  const verifier = yield* TokenVerifier;

  yield* verifier.verifyAuthorizationHeader(request.headers.get("Authorization"));

  if (request.method !== "POST") {
    return yield* new MethodNotAllowed({ method: request.method });
  }

  const raw = yield* readBoundedText(request);

  return yield* dispatchApiPost(pathname, raw);
});

export type DashboardHandler<R = never> = (request: Request) => Effect.Effect<Response, never, R>;

/**
 * Handles an incoming HTTP request across the health, JSON API, and dashboard surfaces.
 * Enforces host isolation (`muesli-api.example.com` vs `muesli.example.com` vs local loopback)
 * and exhaustively maps typed domain/application errors to HTTP responses.
 */
export const routeHttpRequest = Effect.fn("HttpAdapter.routeHttpRequest")(function* <R>(
  request: Request,
  renderDashboard: DashboardHandler<R>,
) {
  const url = new URL(request.url);
  const hostKind = classifyHost(url.hostname);

  const handled = Effect.gen(function* () {
    if (hostKind === "unknown") {
      return yield* new ForbiddenHost({ hostname: url.hostname });
    }

    if (isHealthPath(url.pathname)) {
      return yield* handleHealthRequest(request.method, url.pathname);
    }

    if (isApiPathAllowedForHost(hostKind, url.pathname) || request.method === "POST") {
      return yield* handleAuthenticatedApi(request, hostKind, url.pathname);
    }

    if (isDashboardPathAllowed(hostKind) && (request.method === "GET" || request.method === "HEAD")) {
      return yield* renderDashboard(request);
    }

    return yield* new RouteNotFound({ path: url.pathname });
  });

  return yield* handled.pipe(
    Effect.catch((error) =>
      Effect.logWarning("HTTP request rejected").pipe(
        Effect.annotateLogs({ errorTag: error._tag, pathname: url.pathname }),
        Effect.as(mapErrorToResponse(error)),
      ),
    ),
  );
});
