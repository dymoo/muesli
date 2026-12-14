import { AuthConfigError, MIN_AUTH_HEADER_LENGTH, Unauthorized } from "@muesli/domain";
import { Effect, Layer, Option, Redacted } from "effect";

import { WorkerSettings } from "../../../platform/settings.ts";
import { TokenVerifier } from "../../app/ports/TokenVerifier.ts";

const textEncoder = new TextEncoder();

function toHexDigest(buffer: ArrayBuffer): string {
  return Array.from(new Uint8Array(buffer), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

/** Constant-time byte comparison over equal-length UTF-8 hex digests. */
function constantTimeEqualsHex(actual: string, expected: string): boolean {
  const actualBytes = textEncoder.encode(actual);
  const expectedBytes = textEncoder.encode(expected);

  if (actualBytes.byteLength !== expectedBytes.byteLength) {
    return false;
  }

  let diff = 0;

  for (let index = 0; index < actualBytes.byteLength; index += 1) {
    diff |= (actualBytes[index] ?? 0) ^ (expectedBytes[index] ?? 0);
  }

  return diff === 0;
}

export const SubtleTokenVerifierLive = Layer.effect(
  TokenVerifier,
  Effect.gen(function* () {
    const settings = yield* WorkerSettings;

    const verifyAuthorizationHeader = Effect.fn("SubtleTokenVerifier.verifyAuthorizationHeader")(function* (
      header: string | null,
    ) {
      const configuredDigest = settings.tokenSha256;

      if (Option.isNone(configuredDigest)) {
        yield* Effect.logError("TOKEN_SHA256 verifier is missing or malformed");

        return yield* new AuthConfigError({
          reason: "TOKEN_SHA256 verifier is missing or malformed",
        });
      }

      if (header === null || !header.startsWith("Bearer ") || header.length < MIN_AUTH_HEADER_LENGTH) {
        return yield* new Unauthorized({ reason: "Missing or short Bearer token" });
      }

      const candidate = header.slice(7);

      const digestBuffer = yield* Effect.promise(() =>
        crypto.subtle.digest("SHA-256", textEncoder.encode(candidate)),
      );

      const candidateHex = toHexDigest(digestBuffer);
      const expectedHex = Redacted.value(configuredDigest.value);

      if (!constantTimeEqualsHex(candidateHex, expectedHex)) {
        return yield* new Unauthorized({ reason: "Token digest mismatch" });
      }

      return undefined;
    });

    return TokenVerifier.of({ verifyAuthorizationHeader });
  }),
);
