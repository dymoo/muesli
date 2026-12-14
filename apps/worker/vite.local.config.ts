import { resolve } from "node:path";

import tailwindcss from "@tailwindcss/vite";
import { defineConfig } from "vite";

/**
 * Builds the standalone offline loopback bundle served by `bridge/web.mjs` and packaged inside
 * `Muesli.app/Contents/Resources/web/`. Shares the exact same Nightlight dashboard UI components
 * as the Cloudflare React Router deployment, with zero network dependencies.
 */
export default defineConfig({
  root: resolve(import.meta.dirname, "local"),
  base: "/",
  plugins: [tailwindcss()],
  build: {
    outDir: resolve(import.meta.dirname, "build/local"),
    emptyOutDir: true,
    sourcemap: false,
  },
});
