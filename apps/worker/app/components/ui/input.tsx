import type * as React from "react";

import { cn } from "../../lib/utils.ts";

export function Input({ className, type, ...props }: React.ComponentProps<"input">) {
  return (
    <input
      type={type}
      data-slot="input"
      className={cn(
        "flex min-h-11 w-full rounded-xl bg-white/8 px-3.5 py-2 text-[1rem] text-foreground placeholder:text-foreground-3 transition-colors focus-visible:bg-white/12 focus-visible:shadow-[inset_0_0_0_1.5px_var(--glass-foreground-3)] disabled:cursor-not-allowed disabled:opacity-50",
        className,
      )}
      {...props}
    />
  );
}
