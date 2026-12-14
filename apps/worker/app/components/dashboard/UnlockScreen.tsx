import { Lock } from "lucide-react";
import { type FormEvent, useState } from "react";

import { Button } from "../ui/button.tsx";
import { Card } from "../ui/card.tsx";
import { Input } from "../ui/input.tsx";

export interface UnlockScreenProps {
  readonly busy: boolean;
  readonly errorMessage: string;
  readonly onUnlock: (token: string) => void;
}

export function UnlockScreen({ busy, errorMessage, onUnlock }: UnlockScreenProps) {
  const [tokenInput, setTokenInput] = useState("");

  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    const trimmed = tokenInput.trim();

    if (trimmed.length === 0) {
      return;
    }

    setTokenInput("");
    onUnlock(trimmed);
  }

  return (
    <div className="flex min-h-dvh items-center justify-center bg-background px-5 py-10">
      <Card className="glass w-full max-w-md rounded-[26px] p-6 sm:p-7">
        <div className="mb-6 flex items-center gap-3">
          <div className="flex size-11 items-center justify-center rounded-full bg-primary/15 text-primary">
            <Lock className="size-5" aria-hidden="true" focusable="false" />
          </div>

          <div>
            <h1 className="type-title-2 text-foreground">Muesli</h1>
            <p className="type-footnote text-foreground-2">Private meeting library</p>
          </div>
        </div>

        <p className="type-subhead mb-5 text-foreground-2">
          Enter your library access token to open synced notes, summaries, and transcripts. Your token stays
          only in this tab’s memory.
        </p>

        <form onSubmit={handleSubmit} className="space-y-4">
          <div className="space-y-2">
            <label htmlFor="muesli-token" className="type-footnote block font-semibold text-foreground">
              Access token
            </label>
            <Input
              id="muesli-token"
              type="password"
              value={tokenInput}
              onChange={(event) => setTokenInput(event.target.value)}
              placeholder="Paste your access token…"
              autoComplete="off"
              required
              disabled={busy}
            />
          </div>

          {errorMessage.length > 0 && (
            <p role="alert" className="type-footnote text-error-on-glass">
              {errorMessage}
            </p>
          )}

          <Button type="submit" className="w-full" disabled={busy || tokenInput.trim().length === 0}>
            {busy ? "Opening…" : "Open Library"}
          </Button>
        </form>
      </Card>
    </div>
  );
}
