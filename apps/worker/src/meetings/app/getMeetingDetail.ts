import type { DetailInput } from "@muesli/domain";
import { Effect } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const getMeetingDetail = Effect.fn("Meetings.getMeetingDetail")(function* (input: DetailInput) {
  const repository = yield* MeetingRepository;

  return yield* repository.getMeetingDetail(input);
});
