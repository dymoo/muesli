import { TokenDigestHex } from "@muesli/domain";
import { Effect, Layer, Option, Redacted, Schema } from "effect";
import { WorkerEnvironment } from "effect-cf";

import { WorkerSettings } from "../platform/settings.ts";

const EnvWithToken = Schema.Struct({
  TOKEN_SHA256: Schema.optional(TokenDigestHex),
});

export const WorkerSettingsLive = Layer.effect(
  WorkerSettings,
  Effect.gen(function* () {
    const env = yield* WorkerEnvironment;
    const decoded = Schema.decodeUnknownOption(EnvWithToken)(env);

    const tokenSha256 = Option.flatMap(decoded, (parsed) =>
      parsed.TOKEN_SHA256 === undefined ? Option.none() : Option.some(Redacted.make(parsed.TOKEN_SHA256)),
    );

    return WorkerSettings.of({ tokenSha256 });
  }),
);
