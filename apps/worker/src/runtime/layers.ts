import { Layer } from "effect";
import { CloudflareTracer } from "effect-cf";

import { SubtleTokenVerifierLive } from "../meetings/adapters/crypto/SubtleTokenVerifier.ts";
import { D1MeetingRepositoryLive, MuesliDatabase } from "../meetings/adapters/d1/D1MeetingRepository.ts";
import { StructuredLoggerLive } from "../platform/logger.ts";
import { WorkerSettingsLive } from "./config.ts";

const RepositoryLayer = D1MeetingRepositoryLive.pipe(Layer.provide(MuesliDatabase.layer));

const VerifierLayer = SubtleTokenVerifierLive.pipe(Layer.provide(WorkerSettingsLive));

export const AppLive = Layer.mergeAll(StructuredLoggerLive, RepositoryLayer, VerifierLayer);

export const EventLive = CloudflareTracer.layer;
