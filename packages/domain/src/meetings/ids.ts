import { Schema } from "effect";

export const MeetingId = Schema.String.check(Schema.isPattern(/^[a-zA-Z0-9_-]{1,80}$/)).pipe(
  Schema.brand("MeetingId"),
);

export type MeetingId = typeof MeetingId.Type;

export const FragmentId = Schema.String.check(Schema.isPattern(/^[a-zA-Z0-9_-]{1,80}$/)).pipe(
  Schema.brand("FragmentId"),
);

export type FragmentId = typeof FragmentId.Type;

export const Topic = Schema.String.check(Schema.isPattern(/^[a-z0-9-]{4,40}$/)).pipe(Schema.brand("Topic"));

export type Topic = typeof Topic.Type;

export const Revision = Schema.Int.check(Schema.isGreaterThan(0)).pipe(Schema.brand("Revision"));

export type Revision = typeof Revision.Type;

export const TokenDigestHex = Schema.String.check(Schema.isPattern(/^[0-9a-f]{64}$/)).pipe(
  Schema.brand("TokenDigestHex"),
);

export type TokenDigestHex = typeof TokenDigestHex.Type;

export const EmbeddingVector = Schema.Array(Schema.Finite).check(Schema.isBetweenLength(512, 512));

export type EmbeddingVector = typeof EmbeddingVector.Type;
