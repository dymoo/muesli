import { Option, Schema } from "effect";

import type { EmbeddingVector } from "./ids.ts";
import type { SearchCandidateRow, SearchHit } from "./schemas.ts";

export const MAX_STORED_TOPICS = 80;

export const MAX_SEARCH_RESULTS = 6;

export const MIN_SEARCH_SCORE = 0.22;

export const TERM_MATCH_WEIGHT = 0.32;

const STOP_WORDS = new Set(
  "that this will from with into have about there their they what when which then them would could should your were been just next also some more than these those meeting notes summary remote team please going after before need review very want agreed action items decisions follow".split(
    " ",
  ),
);

const TOKEN_PATTERN = /[a-z][a-z0-9-]{3,39}/g;

const encodeBase64 = Schema.encodeSync(Schema.Uint8ArrayFromBase64);

const decodeBase64 = Schema.decodeUnknownOption(Schema.Uint8ArrayFromBase64);

/** Extracts deduplicated, lower-cased topic terms excluding common meeting stop words. */
export function extractTopics(text: string): ReadonlyArray<string> {
  const matches = text.toLowerCase().match(TOKEN_PATTERN);

  if (matches === null) {
    return [];
  }

  const seen = new Set<string>();
  const terms: Array<string> = [];

  for (const word of matches) {
    if (!STOP_WORDS.has(word) && !seen.has(word)) {
      seen.add(word);
      terms.push(word);
    }
  }

  return terms;
}

/** Quantizes a 512-dimension unit-normalized embedding into unsigned bytes. */
export function quantizeVector(values: ReadonlyArray<number>): Uint8Array {
  const norm = Math.hypot(...values) || 1;
  const bytes = new Uint8Array(values.length);

  for (let index = 0; index < values.length; index += 1) {
    const value = values[index] ?? 0;
    const scaled = Math.round((512 * value) / norm);
    const clamped = Math.max(-127, Math.min(127, scaled));

    bytes[index] = 128 + clamped;
  }

  return bytes;
}

/** Encodes a 512-dimension embedding into the compact base64 representation stored in D1. */
export function packVector(values: ReadonlyArray<number>): string {
  return encodeBase64(quantizeVector(values));
}

/** Decodes a stored base64 vector back into quantized bytes. */
export function unpackVector(packed: string): Option.Option<Uint8Array> {
  return decodeBase64(packed);
}

/** Computes cosine similarity between two quantized byte vectors centered around 128. */
export function cosineSimilarity(left: Uint8Array, right: Uint8Array): number {
  const length = Math.min(left.length, right.length);
  let dot = 0;
  let normLeft = 0;
  let normRight = 0;

  for (let index = 0; index < length; index += 1) {
    const u = (left[index] ?? 128) - 128;
    const v = (right[index] ?? 128) - 128;

    dot += u * v;
    normLeft += u * u;
    normRight += v * v;
  }

  return dot / (Math.sqrt(normLeft * normRight) || 1);
}

/** Reranks D1 search candidates by quantized cosine similarity plus keyword overlap. */
export function rankSearchCandidates(
  queryText: string,
  queryVector: EmbeddingVector,
  candidates: ReadonlyArray<SearchCandidateRow>,
): ReadonlyArray<SearchHit> {
  const quantizedQuery = quantizeVector(queryVector);
  const queryTerms = extractTopics(queryText);
  const scored: Array<SearchHit> = [];

  for (const candidate of candidates) {
    const unpacked = unpackVector(candidate.vector);
    const candidateBytes = Option.isSome(unpacked) ? unpacked.value : new Uint8Array(0);
    const bodyTerms = new Set(extractTopics(candidate.body));
    let matches = 0;

    for (const term of queryTerms) {
      if (bodyTerms.has(term)) {
        matches += 1;
      }
    }

    const score = cosineSimilarity(quantizedQuery, candidateBytes) + matches * TERM_MATCH_WEIGHT;

    if (score > MIN_SEARCH_SCORE) {
      scored.push({
        meeting: candidate.meeting,
        id: candidate.id,
        body: candidate.body,
        score,
      });
    }
  }

  scored.sort((left, right) => right.score - left.score);

  return scored.slice(0, MAX_SEARCH_RESULTS);
}
