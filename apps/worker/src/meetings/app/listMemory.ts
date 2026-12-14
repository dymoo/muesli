import { Effect } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const listMemory = Effect.fn("Meetings.listMemory")(function* () {
  const repository = yield* MeetingRepository;

  return yield* repository.listMemory();
});
