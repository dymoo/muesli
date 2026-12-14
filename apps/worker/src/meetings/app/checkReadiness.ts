import { Effect } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const checkReadiness = Effect.fn("Meetings.checkReadiness")(function* () {
  const repository = yield* MeetingRepository;

  yield* repository.checkReadiness();

  return { ok: true } as const;
});
