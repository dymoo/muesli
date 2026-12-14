import {
  DatabaseUnavailableError,
  type DetailInput,
  FragmentDetailRow,
  type ImageInput,
  ImageRow,
  type MeetingId,
  MeetingSummaryRow,
  MemoryEvidenceRow,
  SearchCandidateRow,
  StorageError,
  type Topic,
} from "@muesli/domain";
import { Effect, Layer, Option, Schema } from "effect";
import { D1 } from "effect-cf";

import { MeetingRepository, type StoredFragmentRecord } from "../../app/ports/MeetingRepository.ts";

export class MuesliDatabase extends D1.Service<MuesliDatabase>()(
  "@muesli/worker/meetings/adapters/d1/MuesliDatabase",
  { binding: "DB" },
) {}

const MEMORY_SOURCES_SQL =
  "SELECT DISTINCT j.value topic, f.meeting FROM fragments f, json_each(f.topics) j WHERE f.id != 'state'";

const decodeMeetingSummaries = Schema.decodeUnknownEffect(Schema.Array(MeetingSummaryRow));

const decodeFragmentDetails = Schema.decodeUnknownEffect(Schema.Array(FragmentDetailRow));

const decodeImageRow = Schema.decodeUnknownEffect(ImageRow);

const decodeSearchCandidates = Schema.decodeUnknownEffect(Schema.Array(SearchCandidateRow));

const decodeMemoryRows = Schema.decodeUnknownEffect(Schema.Array(MemoryEvidenceRow));

function runQuery<A>(operation: string, execute: () => Promise<A>) {
  return Effect.tryPromise({
    try: execute,
    catch: (cause) => new StorageError({ operation, cause }),
  }).pipe(
    Effect.tapError((error) =>
      Effect.logError("D1 storage operation failed").pipe(
        Effect.annotateLogs({ operation: error.operation }),
      ),
    ),
  );
}

export const D1MeetingRepositoryLive = Layer.effect(
  MeetingRepository,
  Effect.gen(function* () {
    const db = yield* MuesliDatabase;

    const checkReadiness = Effect.fn("D1MeetingRepository.checkReadiness")(function* () {
      yield* Effect.tryPromise({
        try: () => db.prepare("SELECT 1 FROM fragments LIMIT 1").first(),
        catch: (cause) => new DatabaseUnavailableError({ cause }),
      }).pipe(
        Effect.timeoutOption("2 seconds"),
        Effect.flatMap(
          Option.match({
            onNone: () => Effect.fail(new DatabaseUnavailableError({ cause: "Readiness probe timed out" })),
            onSome: () => Effect.void,
          }),
        ),
        Effect.tapError(() => Effect.logError("D1 readiness probe failed")),
      );
    });

    const listMeetings = Effect.fn("D1MeetingRepository.listMeetings")(function* () {
      const result = yield* runQuery("listMeetings", () =>
        db
          .prepare("SELECT meeting, body FROM fragments WHERE id = 'title' ORDER BY rowid DESC LIMIT 500")
          .all(),
      );

      return yield* decodeMeetingSummaries(result.results).pipe(Effect.orDie);
    });

    const getMeetingDetail = Effect.fn("D1MeetingRepository.getMeetingDetail")(function* (
      input: DetailInput,
    ) {
      const result = yield* runQuery("getMeetingDetail", () =>
        db
          .prepare(
            "SELECT id, body, revision FROM fragments WHERE meeting = ? AND revision > ? ORDER BY revision LIMIT 150",
          )
          .bind(input.meeting, input.since)
          .all(),
      );

      return yield* decodeFragmentDetails(result.results).pipe(Effect.orDie);
    });

    const getImage = Effect.fn("D1MeetingRepository.getImage")(function* (input: ImageInput) {
      const row = yield* runQuery("getImage", () =>
        db
          .prepare("SELECT jpeg FROM images WHERE meeting = ? AND id = ?")
          .bind(input.meeting, input.id)
          .first(),
      );

      if (row === null) {
        return Option.none();
      }

      const decoded = yield* decodeImageRow(row).pipe(Effect.orDie);

      return Option.some(decoded);
    });

    const putFragment = Effect.fn("D1MeetingRepository.putFragment")(function* (
      record: StoredFragmentRecord,
    ) {
      if (record.jpeg !== undefined) {
        const jpeg = record.jpeg;

        yield* runQuery("putFragment.image", () =>
          db
            .prepare(
              "INSERT OR IGNORE INTO images SELECT ?, ?, ? WHERE NOT EXISTS(SELECT 1 FROM removed WHERE meeting = ?)",
            )
            .bind(record.meeting, record.id, jpeg, record.meeting)
            .run(),
        );
      }

      yield* runQuery("putFragment.fragment", () =>
        db
          .prepare(
            "INSERT INTO fragments SELECT ?, ?, ?, ?, ?, ? WHERE NOT EXISTS(SELECT 1 FROM removed WHERE meeting = ?) ON CONFLICT(meeting, id) DO UPDATE SET revision = excluded.revision, body = excluded.body, vector = excluded.vector, topics = excluded.topics WHERE excluded.revision > fragments.revision",
          )
          .bind(
            record.meeting,
            record.id,
            record.revision,
            record.body,
            record.packedVector,
            JSON.stringify(record.topics),
            record.meeting,
          )
          .run(),
      );
    });

    const deleteMeeting = Effect.fn("D1MeetingRepository.deleteMeeting")(function* (meeting: MeetingId) {
      yield* runQuery("deleteMeeting", () =>
        db.batch([
          db.prepare("INSERT OR IGNORE INTO removed VALUES(?)").bind(meeting),
          db.prepare("DELETE FROM images WHERE meeting = ?").bind(meeting),
          db.prepare("DELETE FROM fragments WHERE meeting = ?").bind(meeting),
          db.prepare(
            `DELETE FROM memory WHERE topic NOT IN (SELECT topic FROM (${MEMORY_SOURCES_SQL}) GROUP BY topic HAVING count(*) >= 2)`,
          ),
        ]),
      );
    });

    const findSearchCandidates = Effect.fn("D1MeetingRepository.findSearchCandidates")(function* (
      terms: ReadonlyArray<string>,
    ) {
      const result = yield* runQuery("findSearchCandidates", () =>
        db
          .prepare(
            "SELECT meeting, id, substr(body, 1, 1000) body, vector FROM fragments WHERE body != '' AND id != 'state' ORDER BY EXISTS(SELECT 1 FROM json_each(fragments.topics) WHERE value IN (SELECT value FROM json_each(?))) DESC, rowid DESC LIMIT 1500",
          )
          .bind(JSON.stringify(terms))
          .all(),
      );

      return yield* decodeSearchCandidates(result.results).pipe(Effect.orDie);
    });

    const rebuildMemory = Effect.fn("D1MeetingRepository.rebuildMemory")(function* () {
      yield* runQuery("rebuildMemory", () =>
        db.batch([
          db.prepare("DELETE FROM memory"),
          db.prepare(
            `INSERT INTO memory SELECT topic, unixepoch() FROM (${MEMORY_SOURCES_SQL}) WHERE topic NOT IN (SELECT topic FROM hidden) GROUP BY topic HAVING count(*) >= 2 ORDER BY count(*) DESC, topic LIMIT 40`,
          ),
        ]),
      );
    });

    const listMemory = Effect.fn("D1MeetingRepository.listMemory")(function* () {
      const result = yield* runQuery("listMemory", () =>
        db
          .prepare(
            "WITH ranked AS (SELECT m.topic, m.generated, f.meeting, f.id, substr(f.body, 1, 400) body, row_number() OVER(PARTITION BY m.topic, f.meeting ORDER BY f.revision DESC) n FROM fragments f, json_each(f.topics) j JOIN memory m ON j.value = m.topic) SELECT topic, generated, meeting, id, body FROM ranked WHERE n = 1 AND topic IN (SELECT topic FROM ranked WHERE n = 1 GROUP BY topic HAVING count(*) > 1) ORDER BY generated DESC, topic LIMIT 400",
          )
          .all(),
      );

      return yield* decodeMemoryRows(result.results).pipe(Effect.orDie);
    });

    const forgetTopic = Effect.fn("D1MeetingRepository.forgetTopic")(function* (topic: Topic) {
      yield* runQuery("forgetTopic", () =>
        db.batch([
          db.prepare("INSERT OR IGNORE INTO hidden VALUES(?)").bind(topic),
          db.prepare("DELETE FROM memory WHERE topic = ?").bind(topic),
        ]),
      );
    });

    return MeetingRepository.of({
      checkReadiness,
      listMeetings,
      getMeetingDetail,
      getImage,
      putFragment,
      deleteMeeting,
      findSearchCandidates,
      rebuildMemory,
      listMemory,
      forgetTopic,
    });
  }),
);
