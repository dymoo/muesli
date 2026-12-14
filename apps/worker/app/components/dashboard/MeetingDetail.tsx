import { Camera, FileText, ListTree, Sparkles } from "lucide-react";

import { Badge } from "../ui/badge.tsx";
import { Card } from "../ui/card.tsx";
import { Separator } from "../ui/separator.tsx";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "../ui/tabs.tsx";
import type { MeetingViewModel, TimelineEntry } from "./clientApi.ts";

export interface MeetingDetailProps {
  readonly meeting: MeetingViewModel;
  readonly hasSelection: boolean;
}

function sortTimeline(entries: ReadonlyMap<string, TimelineEntry>): Array<TimelineEntry> {
  return Array.from(entries.values()).toSorted((left, right) =>
    left.timestamp.localeCompare(right.timestamp),
  );
}

function LiveStateBadge({ state }: { readonly state: string }) {
  if (state.length === 0) {
    return null;
  }

  const isRecording = state === "Recording";

  if (isRecording) {
    return (
      <Badge variant="default" role="status" aria-live="polite">
        <span className="relative flex size-2">
          <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-primary opacity-60 motion-reduce:hidden" />
          <span className="relative inline-flex size-2 rounded-full bg-primary" />
        </span>
        Live
      </Badge>
    );
  }

  return <Badge variant="outline">{state}</Badge>;
}

function TimelineList({
  items,
  emptyLabel,
}: {
  readonly items: ReadonlyArray<TimelineEntry>;
  readonly emptyLabel: string;
}) {
  if (items.length === 0) {
    return (
      <Card className="p-6">
        <p className="type-subhead text-foreground-2">{emptyLabel}</p>
      </Card>
    );
  }

  return (
    <div className="space-y-3">
      {items.map((entry) => (
        <Card key={entry.id} className="p-4 sm:p-5">
          <div className="mb-2 flex flex-wrap items-center gap-2">
            <span className="type-subhead font-semibold text-primary">{entry.speaker}</span>
            <span className="type-caption font-mono text-foreground-3">{entry.timestamp}</span>
            {entry.isSnapshot && <Badge variant="outline">Snapshot</Badge>}
          </div>

          {entry.imageBase64 !== undefined && (
            <img
              src={`data:image/jpeg;base64,${entry.imageBase64}`}
              alt={`Browser snapshot captured at ${entry.timestamp}`}
              className="mb-3 block max-h-[420px] w-auto max-w-full rounded-xl border border-border"
            />
          )}

          {entry.text.length > 0 && (
            <p className="type-subhead whitespace-pre-wrap break-words text-foreground">{entry.text}</p>
          )}
        </Card>
      ))}
    </div>
  );
}

export function MeetingDetail({ meeting, hasSelection }: MeetingDetailProps) {
  if (!hasSelection) {
    return (
      <Card className="mx-auto max-w-2xl p-8 text-center">
        <h2 className="type-title-2 mb-2 text-foreground">Choose a meeting</h2>
        <p className="type-subhead text-foreground-2">
          Synced titles appear in the list. Notes, summaries, and transcripts stay read-only in the browser.
        </p>
      </Card>
    );
  }

  const orderedTimeline = sortTimeline(meeting.timeline);
  const snapshots = orderedTimeline.filter((entry) => entry.isSnapshot);
  const displayTitle = meeting.title.trim() || "Untitled meeting";

  return (
    <article className="mx-auto w-full max-w-3xl space-y-6 pb-16">
      <header className="space-y-3">
        <div className="flex flex-wrap items-center gap-3">
          <LiveStateBadge state={meeting.state} />
          <span className="type-footnote text-foreground-3">
            {orderedTimeline.length} {orderedTimeline.length === 1 ? "turn" : "turns"}
          </span>
        </div>

        <h1 className="type-title-1 break-words text-foreground">{displayTitle}</h1>
      </header>

      <Tabs defaultValue="notes">
        <TabsList aria-label="Meeting sections">
          <TabsTrigger value="notes">
            <FileText className="size-4" aria-hidden="true" focusable="false" />
            Notes
          </TabsTrigger>
          <TabsTrigger value="summary">
            <Sparkles className="size-4" aria-hidden="true" focusable="false" />
            Summary
          </TabsTrigger>
          <TabsTrigger value="timeline">
            <ListTree className="size-4" aria-hidden="true" focusable="false" />
            Transcript
          </TabsTrigger>
          {snapshots.length > 0 && (
            <TabsTrigger value="snapshots">
              <Camera className="size-4" aria-hidden="true" focusable="false" />
              Snapshots ({snapshots.length})
            </TabsTrigger>
          )}
        </TabsList>

        <TabsContent value="notes" className="space-y-4">
          <Card className="p-5 sm:p-6">
            <h2 className="type-headline mb-3 text-foreground">Notes</h2>
            {meeting.notes.trim().length > 0 ? (
              <div className="type-subhead whitespace-pre-wrap break-words text-foreground-2">
                {meeting.notes}
              </div>
            ) : (
              <p className="type-subhead text-foreground-3">No personal notes recorded yet.</p>
            )}
          </Card>

          {meeting.summary.trim().length > 0 && (
            <Card className="p-5 sm:p-6">
              <h2 className="type-headline mb-3 text-foreground">Summary</h2>
              <Separator className="mb-3" />
              <div className="type-subhead whitespace-pre-wrap break-words text-foreground-2">
                {meeting.summary}
              </div>
            </Card>
          )}
        </TabsContent>

        <TabsContent value="summary">
          <Card className="p-5 sm:p-6">
            <h2 className="type-headline mb-3 text-foreground">Summary</h2>
            {meeting.summary.trim().length > 0 ? (
              <div className="type-subhead whitespace-pre-wrap break-words text-foreground-2">
                {meeting.summary}
              </div>
            ) : (
              <p className="type-subhead text-foreground-3">No summary has been generated yet.</p>
            )}
          </Card>
        </TabsContent>

        <TabsContent value="timeline">
          <TimelineList items={orderedTimeline} emptyLabel="Waiting for transcript…" />
        </TabsContent>

        {snapshots.length > 0 && (
          <TabsContent value="snapshots">
            <TimelineList items={snapshots} emptyLabel="No browser snapshots saved." />
          </TabsContent>
        )}
      </Tabs>
    </article>
  );
}
