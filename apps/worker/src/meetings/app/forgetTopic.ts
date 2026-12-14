import type { ForgetTopicInput } from "@muesli/domain";
import { Effect } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const forgetTopic = Effect.fn("Meetings.forgetTopic")(function* (input: ForgetTopicInput) {
  const repository = yield* MeetingRepository;

  yield* repository.forgetTopic(input.topic);

  return { ok: true } as const;
});
