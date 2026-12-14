import type { AuthConfigError, Unauthorized } from "@muesli/domain";
import { Context, type Effect } from "effect";

export class TokenVerifier extends Context.Service<
  TokenVerifier,
  {
    /**
     * Verifies a Bearer Authorization header against the configured SHA-256 verifier digest.
     * Errors: `Unauthorized` when missing/invalid, `AuthConfigError` when server verifier is misconfigured.
     * Side effects: performs constant-time cryptographic digest comparison.
     */
    readonly verifyAuthorizationHeader: (
      header: string | null,
    ) => Effect.Effect<void, Unauthorized | AuthConfigError>;
  }
>()("@muesli/worker/meetings/TokenVerifier") {}
