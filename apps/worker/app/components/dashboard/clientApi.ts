import { FragmentDetailRow, ImageRow, MeetingSummaryRow } from "@muesli/domain";
import { Option, Schema } from "effect";

const MeetingsListResponse = Schema.Array(MeetingSummaryRow);

const DetailUpdatesResponse = Schema.Array(FragmentDetailRow);

const NullableImageResponse = Schema.NullOr(ImageRow);

export type DashboardMode = "cloud" | "local";

export interface TimelineEntry {
  readonly id: string;
  readonly timestamp: string;
  readonly speaker: string;
  readonly text: string;
  readonly isSnapshot: boolean;
  readonly imageBase64?: string;
}

export interface MeetingViewModel {
  readonly title: string;
  readonly summary: string;
  readonly notes: string;
  readonly state: string;
  readonly since: number;
  readonly timeline: ReadonlyMap<string, TimelineEntry>;
}

export const EMPTY_MEETING_VIEW: MeetingViewModel = {
  title: "",
  summary: "",
  notes: "",
  state: "",
  since: 0,
  timeline: new Map(),
};

interface DashboardApiFailure {
  readonly kind: "unauthorized" | "connection";
  readonly message: string;
}

export type ApiResult<T> =
  | { readonly ok: true; readonly data: T }
  | { readonly ok: false; readonly error: DashboardApiFailure };

function postApi<A, E>(
  route: string,
  token: string,
  payload: Readonly<Record<string, string | number>>,
  schema: Schema.Codec<A, E>,
): Promise<ApiResult<A>> {
  return fetch(`/${route}`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
    cache: "no-store",
  })
    .then((response): Promise<ApiResult<A>> => {
      if (response.status === 401) {
        return Promise.resolve({
          ok: false,
          error: {
            kind: "unauthorized",
            message: "That access token didn’t match. Check it and try again.",
          },
        });
      }

      if (!response.ok) {
        return Promise.resolve({
          ok: false,
          error: {
            kind: "connection",
            message: "Connection interrupted. We’ll try again automatically.",
          },
        });
      }

      return response.text().then((raw): ApiResult<A> => {
        const parsed = Schema.decodeOption(Schema.fromJsonString(schema))(raw);

        if (Option.isNone(parsed)) {
          return {
            ok: false,
            error: {
              kind: "connection",
              message: "Received an unexpected response from the library.",
            },
          };
        }

        return { ok: true, data: parsed.value };
      });
    })
    .catch((): ApiResult<A> => ({
      ok: false,
      error: {
        kind: "connection",
        message: "Could not reach your library. Check your connection.",
      },
    }));
}

export function fetchMeetingsList(token: string): Promise<ApiResult<ReadonlyArray<MeetingSummaryRow>>> {
  return postApi("meetings", token, {}, MeetingsListResponse);
}

export function fetchMeetingDetail(
  token: string,
  meeting: string,
  since: number,
): Promise<ApiResult<ReadonlyArray<FragmentDetailRow>>> {
  return postApi("detail", token, { meeting, since }, DetailUpdatesResponse);
}

export function fetchSnapshotImage(
  token: string,
  meeting: string,
  id: string,
): Promise<ApiResult<ImageRow | null>> {
  return postApi("image", token, { meeting, id }, NullableImageResponse);
}

/** Splits a timeline fragment body (`HH:MM:SS  Speaker\nText…`) into structured parts. */
function parseTimelineBody(id: string, body: string, existingImage?: string): TimelineEntry {
  const newlineIndex = body.indexOf("\n");
  const header = newlineIndex === -1 ? body : body.slice(0, newlineIndex);
  const text = newlineIndex === -1 ? "" : body.slice(newlineIndex + 1);
  const headerMatch = /^(\d{2}:\d{2}:\d{2})\s+(.*)$/.exec(header.trim());
  const timestamp = headerMatch?.[1] ?? "00:00:00";
  const speaker = headerMatch?.[2]?.trim() || header.trim() || "Speaker";

  const entry: TimelineEntry =
    existingImage === undefined
      ? { id, timestamp, speaker, text, isSnapshot: id.startsWith("shot-") }
      : {
          id,
          timestamp,
          speaker,
          text,
          isSnapshot: id.startsWith("shot-"),
          imageBase64: existingImage,
        };

  return entry;
}

/** Merges incremental fragment updates into the current meeting view model. */
export function applyFragmentUpdates(
  current: MeetingViewModel,
  updates: ReadonlyArray<FragmentDetailRow>,
): MeetingViewModel {
  let title = current.title;
  let summary = current.summary;
  let notes = current.notes;
  let state = current.state;
  let since = current.since;
  const timeline = new Map(current.timeline);

  for (const row of updates) {
    since = Math.max(since, row.revision);

    if (row.id === "title") {
      title = row.body;
    } else if (row.id === "summary") {
      summary = row.body;
    } else if (row.id === "notes") {
      notes = row.body;
    } else if (row.id === "state") {
      state = row.body;
    } else {
      const existing = timeline.get(row.id);

      timeline.set(row.id, parseTimelineBody(row.id, row.body, existing?.imageBase64));
    }
  }

  return { title, summary, notes, state, since, timeline };
}
