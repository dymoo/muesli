import { Effect } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const listMeetings = Effect.fn("Meetings.listMeetings")(function* () {
  const repository = yield* MeetingRepository;

  return yield* repository.listMeetings();
});
