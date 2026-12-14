import type { MeetingSummaryRow } from "@muesli/domain";
import { ChevronLeft, Laptop, Lock, RefreshCw } from "lucide-react";
import { useCallback, useEffect, useRef, useState } from "react";

import { Badge } from "../ui/badge.tsx";
import { Button } from "../ui/button.tsx";
import {
  type DashboardMode,
  EMPTY_MEETING_VIEW,
  type MeetingViewModel,
  applyFragmentUpdates,
  fetchMeetingDetail,
  fetchMeetingsList,
  fetchSnapshotImage,
} from "./clientApi.ts";
import { MeetingDetail } from "./MeetingDetail.tsx";
import { MeetingList } from "./MeetingList.tsx";
import { UnlockScreen } from "./UnlockScreen.tsx";

const POLL_INTERVAL_MS = 3500;

export interface MuesliDashboardProps {
  readonly mode: DashboardMode;
  readonly initialToken?: string;
}

function readLocalHashToken(): string {
  if (globalThis.window === undefined) {
    return "";
  }

  const hash = globalThis.window.location.hash;

  if (hash.length <= 1) {
    return "";
  }

  const extracted = hash.slice(1);

  globalThis.window.history.replaceState(null, "", "/");

  return extracted;
}

interface DashboardHeaderProps {
  readonly mode: DashboardMode;
  readonly busy: boolean;
  readonly mobileShowList: boolean;
  readonly statusMessage: string;
  readonly onToggleMobileList: () => void;
  readonly onRefresh: () => void;
  readonly onLock: () => void;
}

function DashboardHeader({
  mode,
  busy,
  mobileShowList,
  statusMessage,
  onToggleMobileList,
  onRefresh,
  onLock,
}: DashboardHeaderProps) {
  return (
    <header className="glass sticky top-0 z-20 px-4 py-2.5 sm:px-6">
      <div className="mx-auto flex max-w-6xl items-center justify-between gap-3">
        <div className="flex min-w-0 items-center gap-2">
          <Button
            type="button"
            variant="secondary"
            size="sm"
            className="lg:hidden"
            onClick={onToggleMobileList}
          >
            <ChevronLeft className="size-4" aria-hidden="true" focusable="false" />
            {mobileShowList ? "Back" : "Meetings"}
          </Button>

          <span className="font-display text-lg font-extrabold tracking-[-0.02em] text-foreground">
            Muesli
          </span>

          {mode === "local" && (
            <Badge variant="outline">
              <Laptop className="size-3.5" aria-hidden="true" focusable="false" />
              Local Mac
            </Badge>
          )}
        </div>

        <div className="flex items-center gap-2">
          {statusMessage.length > 0 && (
            <span role="alert" className="type-caption hidden text-error-on-glass sm:inline">
              {statusMessage}
            </span>
          )}

          <Button
            type="button"
            variant="ghost"
            size="icon"
            onClick={onRefresh}
            aria-label="Refresh meetings"
            title="Refresh meetings"
            disabled={busy}
          >
            <RefreshCw
              className={busy ? "size-4 animate-spin motion-reduce:animate-none" : "size-4"}
              aria-hidden="true"
              focusable="false"
            />
          </Button>

          {mode === "cloud" && (
            <Button type="button" variant="secondary" size="sm" onClick={onLock}>
              <Lock className="size-4" aria-hidden="true" focusable="false" />
              Lock Library
            </Button>
          )}
        </div>
      </div>
    </header>
  );
}

export function MuesliDashboard({ mode, initialToken = "" }: MuesliDashboardProps) {
  const [token, setToken] = useState(() =>
    initialToken.length > 0 ? initialToken : mode === "local" ? readLocalHashToken() : "",
  );

  const [unlocked, setUnlocked] = useState(() => token.length > 0);
  const [busy, setBusy] = useState(false);
  const [statusMessage, setStatusMessage] = useState("");
  const [meetings, setMeetings] = useState<ReadonlyArray<MeetingSummaryRow>>([]);
  const [selectedId, setSelectedId] = useState("");
  const [query, setQuery] = useState("");
  const [mobileShowList, setMobileShowList] = useState(false);
  const [meetingView, setMeetingView] = useState<MeetingViewModel>(EMPTY_MEETING_VIEW);

  const generation = useRef(0);
  const inFlightRef = useRef(false);
  const selectedRef = useRef(selectedId);
  const viewRef = useRef(meetingView);
  const loadedImagesRef = useRef<Set<string>>(new Set());

  useEffect(() => {
    selectedRef.current = selectedId;
  }, [selectedId]);

  useEffect(() => {
    viewRef.current = meetingView;
  }, [meetingView]);

  const loadMissingSnapshots = useCallback(
    (activeToken: string, meetingId: string, nextView: MeetingViewModel) => {
      const version = generation.current;
      const pending: Array<string> = [];

      for (const entry of nextView.timeline.values()) {
        const key = `${meetingId}:${entry.id}`;

        if (entry.isSnapshot && entry.imageBase64 === undefined && !loadedImagesRef.current.has(key)) {
          loadedImagesRef.current.add(key);
          pending.push(entry.id);
        }
      }

      for (const fragmentId of pending) {
        void fetchSnapshotImage(activeToken, meetingId, fragmentId).then((result) => {
          if (version !== generation.current || selectedRef.current !== meetingId) return null;

          if (!result.ok || result.data === null) {
            loadedImagesRef.current.delete(meetingId + ":" + fragmentId);

            return null;
          }

          const jpeg = result.data.jpeg;

          setMeetingView((previous) => {
            const currentEntry = previous.timeline.get(fragmentId);

            if (currentEntry === undefined) {
              return previous;
            }

            const updatedMap = new Map(previous.timeline);

            updatedMap.set(fragmentId, { ...currentEntry, imageBase64: jpeg });

            return { ...previous, timeline: updatedMap };
          });

          return jpeg;
        });
      }
    },
    [],
  );

  const handleLock = useCallback((message = "") => {
    generation.current += 1;
    selectedRef.current = "";
    viewRef.current = EMPTY_MEETING_VIEW;
    inFlightRef.current = false;
    setBusy(false);
    setQuery("");
    setToken("");
    setUnlocked(false);
    setMeetings([]);
    setSelectedId("");
    setMeetingView(EMPTY_MEETING_VIEW);
    setStatusMessage(message);
    loadedImagesRef.current.clear();
  }, []);

  const syncNow = useCallback(
    (activeToken: string, requestedMeetingId?: string) => {
      if (activeToken.length === 0 || inFlightRef.current) {
        return;
      }

      const version = generation.current;
      inFlightRef.current = true;
      setBusy(true);

      void fetchMeetingsList(activeToken)
        .then((listResult) => {
          if (version !== generation.current) return null;

          if (!listResult.ok) {
            setStatusMessage(listResult.error.message);

            if (listResult.error.kind === "unauthorized") {
              handleLock(listResult.error.message);
            }

            return null;
          }

          setUnlocked(true);
          setStatusMessage("");
          setMeetings(listResult.data);

          const candidate = requestedMeetingId ?? selectedRef.current;
          const stillPresent = listResult.data.some((row) => row.meeting === candidate);
          const targetId = stillPresent ? candidate : (listResult.data[0]?.meeting ?? "");

          if (targetId !== selectedRef.current) {
            loadedImagesRef.current.clear();
            selectedRef.current = targetId;
            setSelectedId(targetId);
            viewRef.current = EMPTY_MEETING_VIEW;
            setMeetingView(EMPTY_MEETING_VIEW);
          }

          if (targetId.length === 0) {
            return null;
          }

          const cursor = viewRef.current.since;

          return fetchMeetingDetail(activeToken, targetId, cursor).then((detailResult) => {
            if (version !== generation.current) return null;

            if (!detailResult.ok) {
              if (detailResult.error.kind === "unauthorized") handleLock(detailResult.error.message);
              else setStatusMessage(detailResult.error.message);

              return null;
            }

            if (selectedRef.current !== targetId) {
              return null;
            }

            const merged = applyFragmentUpdates(viewRef.current, detailResult.data);

            viewRef.current = merged;
            setMeetingView(merged);
            loadMissingSnapshots(activeToken, targetId, merged);

            return merged;
          });
        })
        .finally(() => {
          if (version !== generation.current) return;
          inFlightRef.current = false;
          setBusy(false);
        });
    },
    [loadMissingSnapshots, handleLock],
  );

  useEffect(() => {
    if (token.length === 0) {
      return undefined;
    }

    syncNow(token);

    const timer = globalThis.window.setInterval(() => {
      syncNow(token);
    }, POLL_INTERVAL_MS);

    return () => {
      globalThis.window.clearInterval(timer);
    };
  }, [syncNow, token]);

  function handleSelectMeeting(meetingId: string) {
    generation.current += 1;
    inFlightRef.current = false;
    loadedImagesRef.current.clear();
    selectedRef.current = meetingId;
    setSelectedId(meetingId);
    viewRef.current = EMPTY_MEETING_VIEW;
    setMeetingView(EMPTY_MEETING_VIEW);
    setMobileShowList(false);
    syncNow(token, meetingId);
  }

  if (!unlocked) {
    return (
      <UnlockScreen
        busy={busy}
        errorMessage={statusMessage}
        onUnlock={(nextToken) => {
          setStatusMessage("");
          setToken(nextToken);
        }}
      />
    );
  }

  return (
    <div className="min-h-dvh bg-background text-foreground">
      <DashboardHeader
        mode={mode}
        busy={busy}
        mobileShowList={mobileShowList}
        statusMessage={statusMessage}
        onToggleMobileList={() => setMobileShowList((open) => !open)}
        onRefresh={() => syncNow(token)}
        onLock={() => handleLock()}
      />

      <div className="mx-auto grid max-w-6xl grid-cols-1 gap-6 px-4 py-6 sm:px-6 lg:grid-cols-[290px_minmax(0,1fr)]">
        <aside className={mobileShowList ? "block" : "hidden lg:block"}>
          <MeetingList
            meetings={meetings}
            selectedId={selectedId}
            query={query}
            onQueryChange={setQuery}
            onSelect={handleSelectMeeting}
          />
        </aside>

        <main className={mobileShowList ? "hidden lg:block" : "block"}>
          {statusMessage.length > 0 && (
            <p role="alert" className="type-footnote mb-4 text-error-on-glass sm:hidden">
              {statusMessage}
            </p>
          )}
          <MeetingDetail meeting={meetingView} hasSelection={selectedId.length > 0} />
        </main>
      </div>
    </div>
  );
}
