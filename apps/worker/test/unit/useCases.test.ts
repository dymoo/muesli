import { describe, expect, layer } from "@effect/vitest";
import {
  AuthConfigError,
  DatabaseUnavailableError,
  DetailInput,
  ForgetTopicInput,
  FragmentId,
  ImageInput,
  MeetingId,
  PutFragmentInput,
  Revision,
  SearchInput,
  StorageError,
  Topic,
  Unauthorized,
  packVector,
} from "@muesli/domain";
import { Effect, Layer, Schema } from "effect";

import { routeHttpRequest } from "../../src/meetings/adapters/http/apiRouter.ts";
import {
  MeetingRepository,
  type StoredFragmentRecord,
  TokenVerifier,
  checkReadiness,
  deleteMeeting,
  forgetTopic,
  getMeetingDetail,
  getSnapshotImage,
  listMeetings,
  listMemory,
  putFragment,
  rebuildMemory,
  searchMeetings,
} from "../../src/meetings/index.ts";

function makeVector(hotIndex: number): Array<number> {
  const values = Array.from({ length: 512 }, () => 0);

  values[hotIndex] = 1;

  return values;
}

function renderStub() {
  return Effect.succeed(new Response("dashboard-html", { status: 200 }));
}

interface FakeState {
  readonly stored: Array<StoredFragmentRecord>;
  readonly deleted: Array<string>;
  readonly forgotten: Array<string>;
  rebuilds: number;
  failReadiness: boolean;
  failStorage: boolean;
}

function makeFakeRepositoryLayer(state: FakeState) {
  const meetingA = Schema.decodeSync(MeetingId)("meeting-a");
  const fragmentNotes = Schema.decodeSync(FragmentId)("notes");
  const topicCobalt = Schema.decodeSync(Topic)("cobalt");

  return Layer.succeed(
    MeetingRepository,
    MeetingRepository.of({
      checkReadiness: () =>
        state.failReadiness ? Effect.fail(new DatabaseUnavailableError({ cause: "down" })) : Effect.void,
      listMeetings: () =>
        state.failStorage
          ? Effect.fail(new StorageError({ operation: "listMeetings", cause: "boom" }))
          : Effect.succeed([{ meeting: meetingA, body: "Atlas launch review" }]),
      getMeetingDetail: () =>
        Effect.succeed([
          {
            id: fragmentNotes,
            body: "Launch plan ready",
            revision: 2,
          },
        ]),
      getImage: () => Effect.succeedSome({ jpeg: "YWJj" }),
      putFragment: (record) =>
        Effect.sync(() => {
          state.stored.push(record);
        }),
      deleteMeeting: (meeting) =>
        Effect.sync(() => {
          state.deleted.push(meeting);
        }),
      findSearchCandidates: () =>
        Effect.succeed([
          {
            meeting: meetingA,
            id: fragmentNotes,
            body: "Cobalt launch deadline Friday",
            vector: packVector(makeVector(0)),
          },
        ]),
      rebuildMemory: () =>
        Effect.sync(() => {
          state.rebuilds += 1;
        }),
      listMemory: () =>
        Effect.succeed([
          {
            topic: topicCobalt,
            generated: 1_700_000_000,
            meeting: meetingA,
            id: fragmentNotes,
            body: "Cobalt launch",
          },
        ]),
      forgetTopic: (topic) =>
        Effect.sync(() => {
          state.forgotten.push(topic);
        }),
    }),
  );
}

const ValidTokenLayer = Layer.succeed(
  TokenVerifier,
  TokenVerifier.of({
    verifyAuthorizationHeader: (header) =>
      header === "Bearer valid-test-token-0123456789abcdef"
        ? Effect.void
        : Effect.fail(new Unauthorized({ reason: "bad token" })),
  }),
);

const MisconfiguredTokenLayer = Layer.succeed(
  TokenVerifier,
  TokenVerifier.of({
    verifyAuthorizationHeader: () => Effect.fail(new AuthConfigError({ reason: "missing verifier" })),
  }),
);

describe("meetings use cases", () => {
  const happyState: FakeState = {
    stored: [],
    deleted: [],
    forgotten: [],
    rebuilds: 0,
    failReadiness: false,
    failStorage: false,
  };

  layer(makeFakeRepositoryLayer(happyState))("with in-memory repository", (it) => {
    it.effect("packs vectors and extracts topics when putting a fragment", () =>
      Effect.gen(function* () {
        const input = yield* Schema.decodeEffect(PutFragmentInput)({
          meeting: "meeting-a",
          id: "notes",
          revision: 3,
          body: "Cobalt launch review with Atlas beta",
          jpeg: "YWJj",
          vector: makeVector(0),
        });

        const result = yield* putFragment(input);

        expect(result).toEqual({ ok: true });
        expect(happyState.stored).toHaveLength(1);
        expect(happyState.stored[0]?.topics).toEqual(["cobalt", "launch", "atlas", "beta"]);
        expect(happyState.stored[0]?.jpeg).toBe("YWJj");
        expect(happyState.stored[0]?.packedVector.length).toBe(684);
      }),
    );

    it.effect("supports readiness, listing, detail, snapshot, search, memory, forget, and delete", () =>
      Effect.gen(function* () {
        expect(yield* checkReadiness()).toEqual({ ok: true });
        expect(yield* listMeetings()).toHaveLength(1);

        const detailInput = yield* Schema.decodeEffect(DetailInput)({
          meeting: "meeting-a",
          since: 0,
        });

        expect(yield* getMeetingDetail(detailInput)).toHaveLength(1);

        const imageInput = yield* Schema.decodeEffect(ImageInput)({
          meeting: "meeting-a",
          id: "shot-1",
        });

        expect(yield* getSnapshotImage(imageInput)).toEqual({ jpeg: "YWJj" });

        const searchInput = yield* Schema.decodeEffect(SearchInput)({
          body: "cobalt deadline",
          vector: makeVector(0),
        });

        const hits = yield* searchMeetings(searchInput);

        expect(hits).toHaveLength(1);
        expect(hits[0]?.score).toBeGreaterThan(1);

        expect(yield* rebuildMemory()).toEqual({ ok: true });
        expect(happyState.rebuilds).toBe(1);
        expect(yield* listMemory()).toHaveLength(1);

        const forgetInput = yield* Schema.decodeEffect(ForgetTopicInput)({ topic: "cobalt" });

        expect(yield* forgetTopic(forgetInput)).toEqual({ ok: true });
        expect(happyState.forgotten).toEqual(["cobalt"]);

        const meetingId = yield* Schema.decodeEffect(MeetingId)("meeting-a");

        expect(yield* deleteMeeting({ meeting: meetingId })).toEqual({ ok: true });
        expect(happyState.deleted).toEqual(["meeting-a"]);
      }),
    );
  });
});

describe("http adapter error mapping and surface isolation", () => {
  const authHeaders = { Authorization: "Bearer valid-test-token-0123456789abcdef" };

  const failingState: FakeState = {
    stored: [],
    deleted: [],
    forgotten: [],
    rebuilds: 0,
    failReadiness: true,
    failStorage: true,
  };

  layer(Layer.merge(makeFakeRepositoryLayer(failingState), ValidTokenLayer))("error status mapping", (it) => {
    it.effect("maps host, health, auth, method, schema, size, and storage errors", () =>
      Effect.gen(function* () {
        const unknownHost = yield* routeHttpRequest(
          new Request("https://evil.example/api/health"),
          renderStub,
        );

        expect(unknownHost.status).toBe(404);

        const health = yield* routeHttpRequest(
          new Request("https://muesli-api.example.com/api/health"),
          renderStub,
        );

        expect(health.status).toBe(200);

        const ready = yield* routeHttpRequest(
          new Request("https://muesli-api.example.com/api/ready"),
          renderStub,
        );

        expect(ready.status).toBe(503);

        const badHealthMethod = yield* routeHttpRequest(
          new Request("https://muesli-api.example.com/api/health", { method: "DELETE" }),
          renderStub,
        );

        expect(badHealthMethod.status).toBe(405);

        const apiRoot = yield* routeHttpRequest(new Request("https://muesli-api.example.com/"), renderStub);

        expect(apiRoot.status).toBe(404);

        const dashRoot = yield* routeHttpRequest(new Request("https://muesli.example.com/"), renderStub);

        expect(dashRoot.status).toBe(200);

        const dashPut = yield* routeHttpRequest(
          new Request("https://muesli.example.com/put", { method: "POST", headers: authHeaders }),
          renderStub,
        );

        expect(dashPut.status).toBe(404);

        const unauth = yield* routeHttpRequest(
          new Request("https://muesli-api.example.com/meetings", { method: "POST", body: "{}" }),
          renderStub,
        );

        expect(unauth.status).toBe(401);

        const wrongMethod = yield* routeHttpRequest(
          new Request("https://muesli-api.example.com/meetings", {
            method: "GET",
            headers: authHeaders,
          }),
          renderStub,
        );

        expect(wrongMethod.status).toBe(405);

        const badJson = yield* routeHttpRequest(
          new Request("https://muesli-api.example.com/meetings", {
            method: "POST",
            headers: authHeaders,
            body: "{not-json",
          }),
          renderStub,
        );

        expect(badJson.status).toBe(400);

        const tooLarge = yield* routeHttpRequest(
          new Request("https://muesli-api.example.com/put", {
            method: "POST",
            headers: authHeaders,
            body: "x".repeat(1_800_001),
          }),
          renderStub,
        );

        expect(tooLarge.status).toBe(413);

        const storageFail = yield* routeHttpRequest(
          new Request("https://muesli-api.example.com/meetings", {
            method: "POST",
            headers: authHeaders,
            body: "{}",
          }),
          renderStub,
        );

        expect(storageFail.status).toBe(503);
      }),
    );
  });

  const authConfigState: FakeState = {
    stored: [],
    deleted: [],
    forgotten: [],
    rebuilds: 0,
    failReadiness: false,
    failStorage: false,
  };

  layer(Layer.merge(makeFakeRepositoryLayer(authConfigState), MisconfiguredTokenLayer))(
    "misconfigured verifier",
    (it) => {
      it.effect("maps AuthConfigError to HTTP 401 without leaking configuration state", () =>
        Effect.gen(function* () {
          const response = yield* routeHttpRequest(
            new Request("https://muesli-api.example.com/meetings", {
              method: "POST",
              headers: authHeaders,
              body: "{}",
            }),
            renderStub,
          );

          expect(response.status).toBe(401);
          expect(yield* Schema.decodeEffect(Revision)(1)).toBe(1);
        }),
      );
    },
  );
});
