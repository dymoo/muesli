import { Schema } from "effect";

import { EmbeddingVector, FragmentId, MeetingId, Revision, Topic } from "./ids.ts";

export const MAX_FRAGMENT_BODY_LENGTH = 64_000;

export const MAX_JPEG_BASE64_LENGTH = 1_600_000;

export const MAX_QUESTION_LENGTH = 2_000;

export const PutFragmentInput = Schema.Struct({
  meeting: MeetingId,
  id: FragmentId,
  revision: Revision,
  body: Schema.String.check(Schema.isMaxLength(MAX_FRAGMENT_BODY_LENGTH)),
  jpeg: Schema.optional(Schema.String.check(Schema.isMaxLength(MAX_JPEG_BASE64_LENGTH))),
  vector: EmbeddingVector,
});

export type PutFragmentInput = typeof PutFragmentInput.Type;

export const DetailInput = Schema.Struct({
  meeting: MeetingId,
  since: Schema.Int,
});

export type DetailInput = typeof DetailInput.Type;

export const ImageInput = Schema.Struct({
  meeting: MeetingId,
  id: FragmentId,
});

export type ImageInput = typeof ImageInput.Type;

export const DeleteMeetingInput = Schema.Struct({
  meeting: MeetingId,
});

export type DeleteMeetingInput = typeof DeleteMeetingInput.Type;

export const SearchInput = Schema.Struct({
  body: Schema.String.check(Schema.isBetweenLength(1, MAX_QUESTION_LENGTH)),
  vector: EmbeddingVector,
});

export type SearchInput = typeof SearchInput.Type;

export const ForgetTopicInput = Schema.Struct({
  topic: Topic,
});

export type ForgetTopicInput = typeof ForgetTopicInput.Type;

export const MeetingSummaryRow = Schema.Struct({
  meeting: MeetingId,
  body: Schema.String,
});

export type MeetingSummaryRow = typeof MeetingSummaryRow.Type;

export const FragmentDetailRow = Schema.Struct({
  id: FragmentId,
  body: Schema.String,
  revision: Schema.Int,
});

export type FragmentDetailRow = typeof FragmentDetailRow.Type;

export const ImageRow = Schema.Struct({
  jpeg: Schema.String,
});

export type ImageRow = typeof ImageRow.Type;

export const SearchCandidateRow = Schema.Struct({
  meeting: MeetingId,
  id: FragmentId,
  body: Schema.String,
  vector: Schema.String,
});

export type SearchCandidateRow = typeof SearchCandidateRow.Type;

export const SearchHit = Schema.Struct({
  meeting: MeetingId,
  id: FragmentId,
  body: Schema.String,
  score: Schema.Finite,
});

export type SearchHit = typeof SearchHit.Type;

export const MemoryEvidenceRow = Schema.Struct({
  topic: Topic,
  generated: Schema.Int,
  meeting: MeetingId,
  id: FragmentId,
  body: Schema.String,
});

export type MemoryEvidenceRow = typeof MemoryEvidenceRow.Type;

export const OkResponse = Schema.Struct({
  ok: Schema.Literal(true),
});

export type OkResponse = typeof OkResponse.Type;
