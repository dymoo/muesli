import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    projects: [
      { test: { name: "domain", include: ["packages/domain/test/**/*.test.ts"] } },
      { test: { name: "worker-unit", include: ["apps/worker/test/unit/**/*.test.ts"] } },
      {
        test: {
          name: "worker-ui",
          environment: "jsdom",
          include: ["apps/worker/test/ui/**/*.test.tsx"],
        },
      },
      "apps/worker/vitest.config.ts",
    ],
  },
});
