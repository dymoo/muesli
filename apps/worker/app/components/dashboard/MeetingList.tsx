import type { MeetingSummaryRow } from "@muesli/domain";
import { Search, X } from "lucide-react";

import { cn } from "../../lib/utils.ts";
import { Button } from "../ui/button.tsx";
import { Input } from "../ui/input.tsx";

export interface MeetingListProps {
  readonly meetings: ReadonlyArray<MeetingSummaryRow>;
  readonly selectedId: string;
  readonly query: string;
  readonly onQueryChange: (next: string) => void;
  readonly onSelect: (meetingId: string) => void;
}

export function MeetingList({ meetings, selectedId, query, onQueryChange, onSelect }: MeetingListProps) {
  const normalized = query.trim().toLowerCase();

  const visible =
    normalized.length === 0
      ? meetings
      : meetings.filter((item) => item.body.toLowerCase().includes(normalized));

  return (
    <div className="flex flex-col gap-3">
      <div className="relative">
        <Search
          className="pointer-events-none absolute left-3.5 top-1/2 size-4 -translate-y-1/2 text-foreground-3"
          aria-hidden="true"
          focusable="false"
        />
        <Input
          type="search"
          value={query}
          onChange={(event) => onQueryChange(event.target.value)}
          placeholder="Filter meetings…"
          aria-label="Filter meetings"
          className="pl-10 pr-10"
        />
        {query.length > 0 && (
          <Button
            type="button"
            variant="ghost"
            size="icon"
            onClick={() => onQueryChange("")}
            aria-label="Clear filter"
            title="Clear filter"
            className="absolute right-0.5 top-1/2 size-10 -translate-y-1/2"
          >
            <X className="size-4" aria-hidden="true" focusable="false" />
          </Button>
        )}
      </div>

      {visible.length === 0 ? (
        <div className="rounded-[20px] bg-card px-4 py-6 text-center">
          <p className="type-subhead text-foreground-2">
            {meetings.length === 0 ? "No synced meetings yet." : "No meetings match that filter."}
          </p>
        </div>
      ) : (
        <nav aria-label="Meetings" className="overflow-hidden rounded-[20px] bg-card">
          {visible.map((item, index) => {
            const isActive = item.meeting === selectedId;
            const title = item.body.trim() || "Untitled meeting";

            return (
              <button
                key={item.meeting}
                type="button"
                onClick={() => onSelect(item.meeting)}
                aria-current={isActive ? "page" : undefined}
                className={cn(
                  "pressable flex min-h-14 w-full items-center gap-3 px-4 py-3 text-left transition-colors cursor-pointer",
                  index > 0 && "border-t border-border",
                  isActive
                    ? "bg-primary/14 text-foreground shadow-[inset_3px_0_0_var(--primary)]"
                    : "text-foreground-2 hover:bg-white/5 hover:text-foreground",
                )}
              >
                <span className="type-subhead line-clamp-2 flex-1 font-medium break-words">{title}</span>
              </button>
            );
          })}
        </nav>
      )}
    </div>
  );
}
