/**
 * Meetings application feature.
 *
 * Purpose:
 *   Coordinates authenticated sync, incremental detail reads, snapshot retrieval, hybrid search,
 *   deletion with durable tombstones, and scheduled recurring-topic memory.
 *
 * Public surface:
 *   - Ports: `MeetingRepository`, `TokenVerifier`
 *   - Use cases: `checkReadiness`, `listMeetings`, `getMeetingDetail`, `getSnapshotImage`,
 *     `putFragment`, `deleteMeeting`, `searchMeetings`, `rebuildMemory`, `listMemory`, `forgetTopic`
 *
 * Invariants:
 *   - Use cases never touch HTTP, SQL, or Cloudflare bindings directly.
 *   - Every failure is represented in the typed `MeetingsError` union.
 */
export { checkReadiness } from "./app/checkReadiness.ts";

export { deleteMeeting } from "./app/deleteMeeting.ts";

export { forgetTopic } from "./app/forgetTopic.ts";

export { getMeetingDetail } from "./app/getMeetingDetail.ts";

export { getSnapshotImage } from "./app/getSnapshotImage.ts";

export { listMeetings } from "./app/listMeetings.ts";

export { listMemory } from "./app/listMemory.ts";

export { MeetingRepository, type StoredFragmentRecord } from "./app/ports/MeetingRepository.ts";

export { TokenVerifier } from "./app/ports/TokenVerifier.ts";

export { putFragment } from "./app/putFragment.ts";

export { rebuildMemory } from "./app/rebuildMemory.ts";

export { searchMeetings } from "./app/searchMeetings.ts";
