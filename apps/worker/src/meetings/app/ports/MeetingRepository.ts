import type {
  DatabaseUnavailableError,
  DetailInput,
  FragmentDetailRow,
  FragmentId,
  ImageInput,
  ImageRow,
  MeetingId,
  MeetingSummaryRow,
  MemoryEvidenceRow,
  Revision,
  SearchCandidateRow,
  StorageError,
  Topic,
} from "@muesli/domain";
import { Context, type Effect, type Option } from "effect";

export interface StoredFragmentRecord {
  readonly meeting: MeetingId;
  readonly id: FragmentId;
  readonly revision: Revision;
  readonly body: string;
  readonly packedVector: string;
  readonly topics: ReadonlyArray<string>;
  readonly jpeg?: string;
}

export class MeetingRepository extends Context.Service<
  MeetingRepository,
  {
    /**
     * Checks connectivity to the backing store for readiness probes.
     * Errors: `DatabaseUnavailableError` on connection or timeout failure.
     * Side effects: executes a read-only probe query.
     */
    readonly checkReadiness: () => Effect.Effect<void, DatabaseUnavailableError>;

    /**
     * Lists up to 500 synced meeting titles ordered from newest to oldest.
     * Errors: `StorageError` on query or row-decode failure.
     * Side effects: reads from persistent storage.
     */
    readonly listMeetings: () => Effect.Effect<ReadonlyArray<MeetingSummaryRow>, StorageError>;

    /**
     * Fetches up to 150 incremental fragment updates strictly newer than `input.since`.
     * Errors: `StorageError` on query failure.
     * Side effects: reads from persistent storage.
     */
    readonly getMeetingDetail: (
      input: DetailInput,
    ) => Effect.Effect<ReadonlyArray<FragmentDetailRow>, StorageError>;

    /**
     * Loads a single stored snapshot JPEG for the given meeting and fragment ID.
     * Errors: `StorageError` on query failure.
     * Side effects: reads from persistent storage.
     */
    readonly getImage: (input: ImageInput) => Effect.Effect<Option.Option<ImageRow>, StorageError>;

    /**
     * Upserts a fragment when its meeting is not tombstoned and its revision advances.
     * Errors: `StorageError` on write failure.
     * Side effects: writes fragment (and optional image) rows to persistent storage.
     */
    readonly putFragment: (record: StoredFragmentRecord) => Effect.Effect<void, StorageError>;

    /**
     * Records a durable replay-prevention tombstone and purges all fragments, images, and orphaned memory topics.
     * Errors: `StorageError` on batch write failure.
     * Side effects: mutates persistent storage atomically.
     */
    readonly deleteMeeting: (meeting: MeetingId) => Effect.Effect<void, StorageError>;

    /**
     * Selects up to 1,500 non-state fragments prioritized by topic overlap and recency.
     * Errors: `StorageError` on query failure.
     * Side effects: reads from persistent storage.
     */
    readonly findSearchCandidates: (
      terms: ReadonlyArray<string>,
    ) => Effect.Effect<ReadonlyArray<SearchCandidateRow>, StorageError>;

    /**
     * Rebuilds the recurring-topic memory index (topics appearing in at least two distinct meetings).
     * Errors: `StorageError` on batch write failure.
     * Side effects: replaces the `memory` index rows in persistent storage.
     */
    readonly rebuildMemory: () => Effect.Effect<void, StorageError>;

    /**
     * Lists up to 400 ranked memory evidence excerpts grouped by recurring topic.
     * Errors: `StorageError` on query failure.
     * Side effects: reads from persistent storage.
     */
    readonly listMemory: () => Effect.Effect<ReadonlyArray<MemoryEvidenceRow>, StorageError>;

    /**
     * Suppresses a topic across future rebuilds and deletes it from the current memory index.
     * Errors: `StorageError` on batch write failure.
     * Side effects: inserts into `hidden` and deletes from `memory`.
     */
    readonly forgetTopic: (topic: Topic) => Effect.Effect<void, StorageError>;
  }
>()("@muesli/worker/meetings/MeetingRepository") {}
