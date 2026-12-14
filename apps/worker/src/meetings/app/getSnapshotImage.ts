import type { ImageInput } from "@muesli/domain";
import { Effect, Option } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const getSnapshotImage = Effect.fn("Meetings.getSnapshotImage")(function* (input: ImageInput) {
  const repository = yield* MeetingRepository;
  const row = yield* repository.getImage(input);

  return Option.getOrNull(row);
});
