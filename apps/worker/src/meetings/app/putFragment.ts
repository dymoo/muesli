import { MAX_STORED_TOPICS, type PutFragmentInput, extractTopics, packVector } from "@muesli/domain";
import { Effect } from "effect";

import { MeetingRepository, type StoredFragmentRecord } from "./ports/MeetingRepository.ts";

export const putFragment = Effect.fn("Meetings.putFragment")(function* (input: PutFragmentInput) {
  const repository = yield* MeetingRepository;
  const topics = extractTopics(input.body).slice(0, MAX_STORED_TOPICS);
  const packedVector = packVector(input.vector);

  const record: StoredFragmentRecord =
    input.jpeg === undefined
      ? {
          meeting: input.meeting,
          id: input.id,
          revision: input.revision,
          body: input.body,
          packedVector,
          topics,
        }
      : {
          meeting: input.meeting,
          id: input.id,
          revision: input.revision,
          body: input.body,
          packedVector,
          topics,
          jpeg: input.jpeg,
        };

  yield* repository.putFragment(record);

  return { ok: true } as const;
});
