/**
 * Meetings domain model.
 *
 * Purpose:
 *   Pure schemas, branded identifiers, typed errors, vector quantization, topic extraction,
 *   search reranking, and host-surface access policy shared across the Muesli Worker and UI.
 *
 * Public surface:
 *   - Branded identifiers and schemas for sync fragments, search queries, and memory rows.
 *   - Tagged error union (`MeetingsError`) for exhaustive HTTP and runtime handling.
 *   - Pure retrieval helpers (`extractTopics`, `packVector`, `unpackVector`, `cosineSimilarity`,
 *     `rankSearchCandidates`) and host policy helpers (`classifyHost`, `isApiPathAllowedForHost`).
 *
 * Invariants:
 *   - Imports `effect` only; no platform bindings, I/O, or global clock/randomness.
 *   - Quantized vector encoding stays byte-compatible with existing D1 rows.
 */
export * from "./errors.ts";

export * from "./ids.ts";

export * from "./policy.ts";

export * from "./retrieval.ts";

export * from "./schemas.ts";
