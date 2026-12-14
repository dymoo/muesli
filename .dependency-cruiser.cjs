/**
 * Hexagonal boundaries:
 * - domain imports effect only
 * - app never sees adapters, platform, runtime, or React Router routes
 * - adapters never import other adapter tech folders
 * - features import each other only through index.ts
 * - only runtime and adapters touch effect-cf
 */
module.exports = {
  forbidden: [
    { name: "no-circular", severity: "error", from: {}, to: { circular: true } },
    {
      name: "domain-imports-effect-only",
      severity: "error",
      from: { path: "^packages/domain/src", pathNot: "\\.test\\.ts$" },
      to: {
        pathNot: [
          "^packages/domain/src",
          "^node_modules/effect(/|$)",
          "^node_modules/\\.pnpm/effect@[^/]+/node_modules/effect(/|$)",
        ],
      },
    },
    {
      name: "app-sees-no-adapters",
      severity: "error",
      from: { path: "^apps/worker/src/[^/]+/app/" },
      to: {
        path: [
          "^apps/worker/src/[^/]+/adapters/",
          "^apps/worker/src/(platform|runtime)/",
          "^apps/worker/app/",
        ],
      },
    },
    {
      name: "adapters-are-islands",
      severity: "error",
      from: { path: "^apps/worker/src/([^/]+)/adapters/([^/]+)/" },
      to: {
        path: "^apps/worker/src/$1/adapters/",
        pathNot: "^apps/worker/src/$1/adapters/$2/",
      },
    },
    {
      name: "platform-imports-no-feature",
      severity: "error",
      from: { path: "^apps/worker/src/platform/" },
      to: {
        path: "^apps/worker/src/",
        pathNot: "^apps/worker/src/platform/",
      },
    },
    {
      name: "features-through-index",
      severity: "error",
      from: { path: "^apps/worker/src/([^/]+)/", pathNot: "^apps/worker/src/(platform|runtime)/" },
      to: {
        path: "^apps/worker/src/([^/]+)/",
        pathNot: ["^apps/worker/src/$1/", "^apps/worker/src/platform/", "^apps/worker/src/[^/]+/index\\.ts$"],
      },
    },
    {
      name: "routes-see-no-adapters",
      severity: "error",
      from: { path: "^apps/worker/app/" },
      to: {
        path: [
          "^apps/worker/src/[^/]+/adapters/",
          "^apps/worker/src/runtime/",
          "^node_modules/effect-cf(/|$)",
          "^node_modules/\\.pnpm/effect-cf@[^/]+/node_modules/effect-cf(/|$)",
        ],
      },
    },
    {
      name: "only-runtime-and-adapters-touch-effect-cf",
      severity: "error",
      from: {
        pathNot: ["^apps/worker/src/runtime/", "^apps/worker/src/[^/]+/adapters/", "^apps/worker/test/"],
      },
      to: {
        path: [
          "^node_modules/effect-cf(/|$)",
          "^node_modules/\\.pnpm/effect-cf@[^/]+/node_modules/effect-cf(/|$)",
        ],
      },
    },
  ],
  options: {
    doNotFollow: { path: "node_modules" },
    tsPreCompilationDeps: true,
    tsConfig: { fileName: "tsconfig.json" },
    enhancedResolveOptions: {
      exportsFields: ["exports"],
      conditionNames: ["import", "default", "workerd"],
    },
  },
};
