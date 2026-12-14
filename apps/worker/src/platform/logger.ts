import { Cause, Effect, Logger } from "effect";

export const StructuredLoggerLive = Logger.layer([Logger.withLeveledConsole(Logger.formatStructured)]);

/** Logs an unhandled Worker cause through Effect's structured error logger without leaking secrets. */
export function reportUnhandledCause(context: string, cause: Cause.Cause<unknown>): void {
  Effect.runSync(
    Effect.logError("Unhandled Worker cause").pipe(
      Effect.annotateLogs({ context, cause: Cause.pretty(cause) }),
    ),
  );
}
