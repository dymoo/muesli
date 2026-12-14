import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

import { cloudflareTest } from "@cloudflare/vitest-plugin";
import { defineConfig } from "vitest/config";

const schemaSql = readFileSync(resolve(import.meta.dirname, "schema.sql"), "utf8");

const testToken = "test-muesli-token-0123456789abcdef0123456789";

const testTokenDigest = createHash("sha256").update(testToken).digest("hex");

export default defineConfig({
  plugins: [
    cloudflareTest({
      miniflare: {
        compatibilityDate: "2026-10-26",
        d1Databases: ["DB"],
        bindings: {
          TOKEN_SHA256: testTokenDigest,
          TEST_SCHEMA_SQL: schemaSql,
        },
      },
    }),
  ],
  test: {
    name: "worker-integration",
    include: ["test/integration/**/*.test.ts"],
    fsModuleCache: false,
    testTimeout: 15_000,
  },
});
