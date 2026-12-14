export const API_HOST = "muesli-api.example.com";

export const DASHBOARD_HOST = "muesli.example.com";

export const MAX_REQUEST_BODY_BYTES = 1_800_000;

export const MIN_AUTH_HEADER_LENGTH = 39;

const LOCAL_HOSTS = new Set(["127.0.0.1", "localhost", "[::1]"]);

export type HostKind = "local" | "api" | "dashboard" | "unknown";

/** Classifies a request hostname into the local, dedicated API, dashboard, or rejected surface. */
export function classifyHost(hostname: string): HostKind {
  if (LOCAL_HOSTS.has(hostname)) {
    return "local";
  }

  if (hostname === API_HOST) {
    return "api";
  }

  if (hostname === DASHBOARD_HOST) {
    return "dashboard";
  }

  return "unknown";
}

export const READ_ONLY_API_PATHS = new Set(["/meetings", "/detail", "/image"]);

export const MUTATING_OR_SEARCH_API_PATHS = new Set([
  "/put",
  "/delete",
  "/search",
  "/dream",
  "/memory",
  "/forget",
]);

/** Returns whether a request pathname belongs to the JSON POST API surface. */
export function isApiPostPath(pathname: string): boolean {
  return READ_ONLY_API_PATHS.has(pathname) || MUTATING_OR_SEARCH_API_PATHS.has(pathname);
}

/** Returns whether a request pathname belongs to the health/readiness endpoints. */
export function isHealthPath(pathname: string): boolean {
  return pathname === "/api/health" || pathname === "/api/ready";
}

/** Returns whether a non-API dashboard path (HTML or built asset) is permitted for this host. */
export function isDashboardPathAllowed(hostKind: HostKind): boolean {
  return hostKind === "local" || hostKind === "dashboard";
}

/** Returns whether a POST API pathname is permitted on the given host surface. */
export function isApiPathAllowedForHost(hostKind: HostKind, pathname: string): boolean {
  if (hostKind === "local" || hostKind === "api") {
    return isApiPostPath(pathname);
  }

  if (hostKind === "dashboard") {
    return READ_ONLY_API_PATHS.has(pathname);
  }

  return false;
}
