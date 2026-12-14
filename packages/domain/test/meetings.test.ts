import { describe, expect, it } from "@effect/vitest";
import { Option, Schema } from "effect";

import {
  API_HOST,
  DASHBOARD_HOST,
  DeleteMeetingInput,
  DetailInput,
  ForgetTopicInput,
  FragmentId,
  ImageInput,
  MeetingId,
  PutFragmentInput,
  SearchInput,
  Topic,
  classifyHost,
  cosineSimilarity,
  extractTopics,
  isApiPathAllowedForHost,
  isDashboardPathAllowed,
  packVector,
  quantizeVector,
  rankSearchCandidates,
  unpackVector,
} from "../src/meetings/index.ts";

function makeUnitVector(hotIndex: number): Array<number> {
  const vector = Array.from({ length: 512 }, () => 0);

  vector[hotIndex] = 1;

  return vector;
}

describe("meetings domain schemas", () => {
  it("decodes valid sync fragment payloads and rejects malformed IDs or vectors", () => {
    const decodePut = Schema.decodeOption(PutFragmentInput);

    const parsed = decodePut({
      meeting: "meeting_1",
      id: "shot-abc",
      revision: 3,
      body: "Cobalt launch approved for Friday.",
      jpeg: "YWJj",
      vector: makeUnitVector(0),
    });

    expect(Option.isSome(parsed)).toBe(true);
    expect(Option.getOrUndefined(parsed)?.meeting).toBe("meeting_1");
    expect(Option.getOrUndefined(parsed)?.revision).toBe(3);

    expect(
      Option.isNone(
        decodePut({
          meeting: "bad meeting!",
          id: "notes",
          revision: 1,
          body: "text",
          vector: makeUnitVector(0),
        }),
      ),
    ).toBe(true);

    expect(
      Option.isNone(
        decodePut({
          meeting: "ok",
          id: "notes",
          revision: 0,
          body: "text",
          vector: makeUnitVector(0),
        }),
      ),
    ).toBe(true);

    expect(
      Option.isNone(
        decodePut({
          meeting: "ok",
          id: "notes",
          revision: 1,
          body: "text",
          vector: [1, 2, 3],
        }),
      ),
    ).toBe(true);
  });

  it("validates detail, image, delete, search, and forget payloads", () => {
    expect(Schema.decodeSync(DetailInput)({ meeting: "a", since: 0 }).since).toBe(0);
    expect(Schema.decodeSync(ImageInput)({ meeting: "a", id: "shot-1" }).id).toBe("shot-1");
    expect(Schema.decodeSync(DeleteMeetingInput)({ meeting: "a" }).meeting).toBe("a");
    expect(Schema.decodeSync(ForgetTopicInput)({ topic: "cobalt-launch" }).topic).toBe("cobalt-launch");
    expect(Schema.decodeSync(SearchInput)({ body: "launch date", vector: makeUnitVector(4) }).body).toBe(
      "launch date",
    );

    expect(Option.isNone(Schema.decodeOption(ForgetTopicInput)({ topic: "BAD" }))).toBe(true);
    expect(Option.isNone(Schema.decodeOption(SearchInput)({ body: "", vector: makeUnitVector(4) }))).toBe(
      true,
    );
  });
});

describe("meetings retrieval math", () => {
  it("extracts deduplicated topics while excluding stop words", () => {
    const terms = extractTopics("Meeting notes: Cobalt launch cobalt-2026 review team Launch!");

    expect(terms).toEqual(["cobalt", "launch", "cobalt-2026"]);
  });

  it("packs vectors byte-identically to the legacy D1 encoding and round-trips", () => {
    const input = makeUnitVector(0);
    const packed = packVector(input);
    const expectedBytes = quantizeVector(input);

    expect(expectedBytes.length).toBe(512);
    expect(expectedBytes[0]).toBe(255);
    expect(expectedBytes[1]).toBe(128);
    expect(packed.startsWith("/4CA")).toBe(true);
    expect(packed.length).toBe(684);

    const decoded = Option.getOrElse(unpackVector(packed), () => new Uint8Array(0));

    expect(decoded.length).toBe(512);
    expect(decoded[0]).toBe(255);
    expect(decoded[1]).toBe(128);
    expect(cosineSimilarity(decoded, decoded)).toBeCloseTo(1, 5);
  });

  it("ranks search candidates by cosine similarity and keyword boost and drops low scores", () => {
    const meetingA = Schema.decodeSync(MeetingId)("meeting-a");
    const meetingB = Schema.decodeSync(MeetingId)("meeting-b");
    const meetingC = Schema.decodeSync(MeetingId)("meeting-c");
    const fragmentNotes = Schema.decodeSync(FragmentId)("notes");

    const hits = rankSearchCandidates("cobalt deadline", makeUnitVector(0), [
      {
        meeting: meetingA,
        id: fragmentNotes,
        body: "Unrelated garden schedule",
        vector: packVector(makeUnitVector(1)),
      },
      {
        meeting: meetingB,
        id: fragmentNotes,
        body: "Cobalt launch ships Friday",
        vector: packVector(makeUnitVector(0)),
      },
      {
        meeting: meetingC,
        id: fragmentNotes,
        body: "Cobalt deadline confirmed for Tuesday",
        vector: packVector(makeUnitVector(0)),
      },
    ]);

    expect(hits.map((hit) => hit.meeting)).toEqual([meetingC, meetingB]);
    expect(hits[0]?.score).toBeGreaterThan(hits[1]?.score ?? 0);
  });
});

describe("host and route access policy", () => {
  it("enforces separation between API host, dashboard host, local loopback, and unknown hosts", () => {
    expect(classifyHost("127.0.0.1")).toBe("local");
    expect(classifyHost("localhost")).toBe("local");
    expect(classifyHost(API_HOST)).toBe("api");
    expect(classifyHost(DASHBOARD_HOST)).toBe("dashboard");
    expect(classifyHost("evil.example")).toBe("unknown");

    expect(isDashboardPathAllowed("dashboard")).toBe(true);
    expect(isDashboardPathAllowed("local")).toBe(true);
    expect(isDashboardPathAllowed("api")).toBe(false);
    expect(isDashboardPathAllowed("unknown")).toBe(false);

    expect(isApiPathAllowedForHost("dashboard", "/meetings")).toBe(true);
    expect(isApiPathAllowedForHost("dashboard", "/detail")).toBe(true);
    expect(isApiPathAllowedForHost("dashboard", "/image")).toBe(true);
    expect(isApiPathAllowedForHost("dashboard", "/put")).toBe(false);
    expect(isApiPathAllowedForHost("dashboard", "/delete")).toBe(false);
    expect(isApiPathAllowedForHost("dashboard", "/search")).toBe(false);

    expect(isApiPathAllowedForHost("api", "/put")).toBe(true);
    expect(isApiPathAllowedForHost("api", "/delete")).toBe(true);
    expect(isApiPathAllowedForHost("api", "/memory")).toBe(true);
    expect(isApiPathAllowedForHost("unknown", "/meetings")).toBe(false);

    expect(Schema.decodeSync(Topic)("cobalt")).toBe("cobalt");
  });
});
