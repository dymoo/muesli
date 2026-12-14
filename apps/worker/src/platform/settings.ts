import type { TokenDigestHex } from "@muesli/domain";
import { Context, type Option, type Redacted } from "effect";

export interface WorkerSettingsValue {
  readonly tokenSha256: Option.Option<Redacted.Redacted<TokenDigestHex>>;
}

export class WorkerSettings extends Context.Service<WorkerSettings, WorkerSettingsValue>()(
  "@muesli/worker/platform/WorkerSettings",
) {}
