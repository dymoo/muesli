import { Schema } from "effect";

export class InvalidRequest extends Schema.TaggedError<InvalidRequest, { readonly brand: unique symbol }>()(
  "InvalidRequest",
  {
    reason: Schema.String,
  },
) {}

export class Unauthorized extends Schema.TaggedError<Unauthorized, { readonly brand: unique symbol }>()(
  "Unauthorized",
  {
    reason: Schema.String,
  },
) {}

export class ForbiddenHost extends Schema.TaggedError<ForbiddenHost, { readonly brand: unique symbol }>()(
  "ForbiddenHost",
  {
    hostname: Schema.String,
  },
) {}

export class RouteNotFound extends Schema.TaggedError<RouteNotFound, { readonly brand: unique symbol }>()(
  "RouteNotFound",
  {
    path: Schema.String,
  },
) {}

export class MethodNotAllowed extends Schema.TaggedError<
  MethodNotAllowed,
  { readonly brand: unique symbol }
>()("MethodNotAllowed", {
  method: Schema.String,
}) {}

export class PayloadTooLarge extends Schema.TaggedError<PayloadTooLarge, { readonly brand: unique symbol }>()(
  "PayloadTooLarge",
  {
    limitBytes: Schema.Int,
  },
) {}

export class StorageError extends Schema.TaggedError<StorageError, { readonly brand: unique symbol }>()(
  "StorageError",
  {
    operation: Schema.String,
    cause: Schema.Defect(),
  },
) {}

export class AuthConfigError extends Schema.TaggedError<AuthConfigError, { readonly brand: unique symbol }>()(
  "AuthConfigError",
  {
    reason: Schema.String,
  },
) {}

export class DatabaseUnavailableError extends Schema.TaggedError<
  DatabaseUnavailableError,
  { readonly brand: unique symbol }
>()("DatabaseUnavailableError", {
  cause: Schema.Defect(),
}) {}

export type MeetingsError =
  | InvalidRequest
  | Unauthorized
  | ForbiddenHost
  | RouteNotFound
  | MethodNotAllowed
  | PayloadTooLarge
  | StorageError
  | AuthConfigError
  | DatabaseUnavailableError;
