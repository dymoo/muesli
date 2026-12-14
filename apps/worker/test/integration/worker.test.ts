import { FragmentDetailRow, ImageRow, MeetingSummaryRow, MemoryEvidenceRow, SearchHit } from "@muesli/domain";
import { createExecutionContext } from "cloudflare:test";
import { env } from "cloudflare:workers";
import { Effect, Schema } from "effect";
import { beforeAll, describe, expect, it } from "vitest";

import { createMuesliWorker, withDashboardSecurityHeaders } from "../../src/runtime/workerFactory.ts";

const TEST_TOKEN = "test-muesli-token-0123456789abcdef0123456789";

const TestSchemaBinding = Schema.Struct({
  TEST_SCHEMA_SQL: Schema.String,
});

const TestWorker = createMuesliWorker(() =>
  Effect.succeed(
    withDashboardSecurityHeaders(
      new Response('<!doctype html><html class="dark"><body>Muesli Dashboard</body></html>', {
        headers: { "content-type": "text/html; charset=utf-8" },
      }),
    ),
  ),
);

function makeWorkerInstance() {
  const ctx = createExecutionContext();

  return new TestWorker(ctx, env);
}

function makeVector(hotIndex: number): Array<number> {
  const values = Array.from({ length: 512 }, () => 0);

  values[hotIndex] = 1;

  return values;
}

function decodeResponse<A, E>(response: Response, schema: Schema.Codec<A, E>): Promise<A> {
  return response.text().then((raw) => Schema.decodeSync(Schema.fromJsonString(schema))(raw));
}

describe("Muesli Worker D1 integration", () => {
  beforeAll(() => {
    const { TEST_SCHEMA_SQL } = Schema.decodeUnknownSync(TestSchemaBinding)(env);
    const rawStatements = TEST_SCHEMA_SQL.split(";");
    const prepared: Array<D1PreparedStatement> = [];

    for (const raw of rawStatements) {
      const trimmed = raw.trim();

      if (trimmed.length > 0) {
        prepared.push(env.DB.prepare(trimmed));
      }
    }

    return env.DB.batch(prepared).then(() => null);
  });

  it("enforces host isolation, health/ready, auth, sync revisions, tombstones, search, and scheduled memory", () => {
    const worker = makeWorkerInstance();

    const send = (request: Request): Promise<Response> => Promise.resolve(worker.fetch(request));

    const post = (
      origin: string,
      path: string,
      body: Readonly<Record<string, string | number | ReadonlyArray<number>>> = {},
      token = TEST_TOKEN,
    ): Promise<Response> =>
      send(
        new Request(`${origin}/${path}`, {
          method: "POST",
          headers: {
            Authorization: `Bearer ${token}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify(body),
        }),
      );

    const vector = makeVector(0);

    return send(new Request("https://muesli-api.example.com/api/health"))
      .then((health) => {
        expect(health.status).toBe(200);

        return send(new Request("https://muesli-api.example.com/api/ready"));
      })
      .then((ready) => {
        expect(ready.status).toBe(200);

        return send(new Request("https://muesli-api.example.com/"));
      })
      .then((apiRoot) => {
        expect(apiRoot.status).toBe(404);

        return send(new Request("https://muesli.example.com/"));
      })
      .then((dashRoot) => {
        expect(dashRoot.status).toBe(200);
        expect(dashRoot.headers.get("x-frame-options")).toBe("DENY");

        return post("https://muesli.example.com", "put", {});
      })
      .then((dashWrite) => {
        expect(dashWrite.status).toBe(404);

        return post("https://muesli-api.example.com", "put", {}, "wrong-token-0123456789abcdef0123456789");
      })
      .then((unauth) => {
        expect(unauth.status).toBe(401);

        return post("https://muesli-api.example.com", "put", {});
      })
      .then((invalid) => {
        expect(invalid.status).toBe(400);

        return post("https://muesli-api.example.com", "put", {
          meeting: "meeting-a",
          id: "one",
          revision: 2,
          body: "Cobalt launch Friday",
          vector,
        });
      })
      .then((putA) => {
        expect(putA.status).toBe(200);

        return post("https://muesli-api.example.com", "put", {
          meeting: "meeting-a",
          id: "one",
          revision: 1,
          body: "stale",
          vector,
        });
      })
      .then((stale) => {
        expect(stale.status).toBe(200);

        return post("https://muesli-api.example.com", "put", {
          meeting: "meeting-b",
          id: "one",
          revision: 2,
          body: "Cobalt launch approved",
          vector,
        });
      })
      .then((putB) => {
        expect(putB.status).toBe(200);

        return post("https://muesli-api.example.com", "search", {
          body: "deadline",
          vector,
        });
      })
      .then((searchResp) => {
        expect(searchResp.status).toBe(200);

        return decodeResponse(searchResp, Schema.Array(SearchHit));
      })
      .then((hits) => {
        expect(hits).toHaveLength(2);
        expect(hits.some((hit) => hit.body === "stale")).toBe(false);

        return worker.scheduled();
      })
      .then(() => post("https://muesli-api.example.com", "memory"))
      .then((memResp) => decodeResponse(memResp, Schema.Array(MemoryEvidenceRow)))
      .then((rows) => {
        expect(rows.filter((row) => row.topic === "cobalt")).toHaveLength(2);

        return post("https://muesli-api.example.com", "forget", { topic: "cobalt" });
      })
      .then(() => post("https://muesli-api.example.com", "dream"))
      .then(() => post("https://muesli-api.example.com", "memory"))
      .then((memResp) => decodeResponse(memResp, Schema.Array(MemoryEvidenceRow)))
      .then((rows) => {
        expect(rows.every((row) => row.topic !== "cobalt")).toBe(true);

        return post("https://muesli-api.example.com", "delete", { meeting: "meeting-b" });
      })
      .then(() =>
        post("https://muesli-api.example.com", "put", {
          meeting: "meeting-b",
          id: "one",
          revision: 5,
          body: "replayed",
          vector,
        }),
      )
      .then(() => post("https://muesli-api.example.com", "memory"))
      .then((memResp) => decodeResponse(memResp, Schema.Array(MemoryEvidenceRow)))
      .then((rows) => {
        expect(rows).toEqual([]);

        return post("https://muesli-api.example.com", "put", {
          meeting: "meeting-a",
          id: "title",
          revision: 6,
          body: "Discovery review",
          vector,
        });
      })
      .then(() =>
        post("https://muesli-api.example.com", "put", {
          meeting: "meeting-a",
          id: "shot-1",
          revision: 7,
          body: "00:01:00  Browser\nSprint board",
          jpeg: "YWJj",
          vector,
        }),
      )
      .then(() => post("https://muesli.example.com", "meetings"))
      .then((meetingsResp) => decodeResponse(meetingsResp, Schema.Array(MeetingSummaryRow)))
      .then((meetings) => {
        expect(meetings[0]?.body).toBe("Discovery review");

        return post("https://muesli.example.com", "detail", { meeting: "meeting-a", since: 6 });
      })
      .then((detailResp) => decodeResponse(detailResp, Schema.Array(FragmentDetailRow)))
      .then((details) => {
        expect(details.map((row) => row.id)).toEqual(["shot-1"]);

        return post("https://muesli.example.com", "image", {
          meeting: "meeting-a",
          id: "shot-1",
        });
      })
      .then((imgResp) => decodeResponse(imgResp, Schema.NullOr(ImageRow)))
      .then((img) => {
        expect(img?.jpeg).toBe("YWJj");

        return post("https://muesli-api.example.com", "delete", { meeting: "meeting-a" });
      })
      .then(() => post("https://muesli.example.com", "meetings"))
      .then((meetingsResp) => decodeResponse(meetingsResp, Schema.Array(MeetingSummaryRow)))
      .then((meetings) => {
        expect(meetings).toEqual([]);

        return null;
      });
  });
});
