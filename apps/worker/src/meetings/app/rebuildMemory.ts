import { Effect } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const rebuildMemory = Effect.fn("Meetings.rebuildMemory")(function* () {
  const repository = yield* MeetingRepository;

  yield* repository.rebuildMemory();

  return { ok: true } as const;
});
