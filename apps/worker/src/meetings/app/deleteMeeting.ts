import type { DeleteMeetingInput } from "@muesli/domain";
import { Effect } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const deleteMeeting = Effect.fn("Meetings.deleteMeeting")(function* (input: DeleteMeetingInput) {
  const repository = yield* MeetingRepository;

  yield* repository.deleteMeeting(input.meeting);

  return { ok: true } as const;
});
