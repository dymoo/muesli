import { type SearchInput, extractTopics, rankSearchCandidates } from "@muesli/domain";
import { Effect } from "effect";

import { MeetingRepository } from "./ports/MeetingRepository.ts";

export const searchMeetings = Effect.fn("Meetings.searchMeetings")(function* (input: SearchInput) {
  const repository = yield* MeetingRepository;
  const terms = extractTopics(input.body);
  const candidates = yield* repository.findSearchCandidates(terms);

  return rankSearchCandidates(input.body, input.vector, candidates);
});
