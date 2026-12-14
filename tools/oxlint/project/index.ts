/**
 * Project-specific Oxlint rules.
 * `no-throw`: domain and use-case code fails through the Effect error channel, never with `throw`.
 */
import { defineRule, eslintCompatPlugin } from "@oxlint/plugins";

const noThrowRule = defineRule({
  meta: {
    type: "problem",
    docs: {
      description: "Disallow throw in domain and use-case code; fail with a tagged error instead.",
    },
    messages: {
      throw:
        "Do not throw here: return a tagged error (yield* new SomeError(...)) or use Effect.die for a bug.",
    },
  },
  createOnce(context) {
    return {
      ThrowStatement(node) {
        context.report({ node, messageId: "throw" });
      },
    };
  },
});

export default eslintCompatPlugin({
  meta: { name: "project" },
  rules: { "no-throw": noThrowRule },
});
