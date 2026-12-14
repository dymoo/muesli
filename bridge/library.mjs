import { randomUUID } from "node:crypto";
import { readFileSync, mkdirSync, writeFileSync, renameSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
export const root = process.env.MUESLI_HOME || join(homedir(), "Library/Application Support/Muesli");
export function library() {
  try {
    return JSON.parse(readFileSync(join(root, "library.json"), "utf8")).meetings;
  } catch (e) {
    if (e.code === "ENOENT") return [];
    throw e;
  }
}
export function shot(line) {
  if (!/^[a-f\d-]{36}\.jpg$/i.test(line?.image)) throw Error("Snapshot not found");
  return readFileSync(join(root, line.image)).toString("base64");
}
export function describe(m) {
  return {
    id: m.id,
    title: m.title,
    date: new Date((m.date + 978307200) * 1000).toISOString(),
    state: m.state,
    turns: m.lines.length,
    source: m.source,
  };
}
export function turns(m) {
  return m.lines.map((l) => ({
    id: l.id,
    seconds: l.seconds,
    speaker: m.names[l.speaker] || l.speaker,
    text: l.text,
    snapshot: !!l.image,
  }));
}
export function enqueue({ title, path, transcript, source }) {
  if (typeof title !== "string" || !title.trim() || title.length > 500)
    throw Error("Provide a meeting title");
  if (
    path !== undefined &&
    (typeof path !== "string" || !path.startsWith("/") || !/[.](wav|aiff?|m4a|mp3|caf|flac)$/i.test(path))
  )
    throw Error("Choose a supported absolute Mac audio path");
  if (
    transcript !== undefined &&
    (typeof transcript !== "string" || !transcript.trim() || transcript.length > 5000000)
  )
    throw Error("Provide transcript text up to 5M characters");
  if (!path && !transcript) throw Error("Recording or transcript required");
  if (source !== undefined && (typeof source !== "string" || source.length > 500))
    throw Error("Invalid source");
  const existing = source && library().find((m) => m.source === source);
  if (existing) return { alreadyImported: existing.id };
  const id = randomUUID(),
    dir = join(root, "Inbox");
  mkdirSync(root, { recursive: true, mode: 0o700 });
  mkdirSync(dir, { recursive: true, mode: 0o700 });
  writeFileSync(join(dir, id + ".tmp"), JSON.stringify({ id, title, path, transcript, source }), {
    mode: 0o600,
    flag: "wx",
  });
  renameSync(join(dir, id + ".tmp"), join(dir, id + ".json"));
  return { id, status: "Awaiting local approval in Muesli → MCP inbox" };
}
