import { randomBytes } from "node:crypto";
import { existsSync, readFileSync, statSync } from "node:fs";
import { createServer } from "node:http";
import { dirname, extname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

import { library, turns, shot } from "./library.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const assetRoot = [resolve(here, "../web"), resolve(here, "../apps/worker/build/local")].find((candidate) =>
  existsSync(join(candidate, "index.html")),
);

if (!assetRoot) {
  throw Error("Build the local web dashboard first with `pnpm build:worker`.");
}

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".json": "application/json; charset=utf-8",
};

const CSP =
  "default-src 'none'; style-src 'self'; script-src 'self'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'";

const token = randomBytes(32).toString("hex");

function resolveAssetPath(pathname) {
  const relative = pathname === "/" ? "index.html" : pathname.replace(/^\/+/, "");
  const fullPath = resolve(assetRoot, relative);

  if (fullPath !== assetRoot && !fullPath.startsWith(assetRoot + "/")) {
    return null;
  }

  return statSync(fullPath, { throwIfNoEntry: false })?.isFile() ? fullPath : null;
}

const server = createServer(async (req, res) => {
  res.setHeader("Cache-Control", "no-store");
  res.setHeader("X-Frame-Options", "DENY");
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.setHeader("Referrer-Policy", "no-referrer");
  res.setHeader("Content-Security-Policy", CSP);

  const address = server.address();

  if (!address || typeof address === "string") {
    return res.writeHead(500).end();
  }

  if (req.headers.host !== `${address.address}:${address.port}`) {
    return res.writeHead(403).end();
  }

  const base = `http://${address.address}:${address.port}`;
  if (!URL.canParse(req.url, base)) return res.writeHead(400).end();
  const pathname = new URL(req.url, base).pathname;

  if (req.method === "GET" && (pathname === "/" || pathname.startsWith("/assets/"))) {
    const filePath = resolveAssetPath(pathname);

    if (!filePath) {
      return res.writeHead(404).end();
    }

    const mime = MIME_TYPES[extname(filePath)] || "application/octet-stream";

    res.setHeader("Content-Type", mime);

    return res.end(readFileSync(filePath));
  }

  if (req.method !== "POST" || req.headers.authorization !== `Bearer ${token}`) {
    return res.writeHead(401).end();
  }

  try {
    let raw = "";

    for await (const chunk of req) {
      raw += chunk;

      if (raw.length > 4096) {
        throw Error("Payload too large");
      }
    }

    const { meeting, id, since } = JSON.parse(raw);
    const all = library();

    res.setHeader("Content-Type", "application/json");

    if (pathname === "/meetings") {
      return res.end(JSON.stringify(all.map((m) => ({ meeting: m.id, body: m.title }))));
    }

    const m = all.find((item) => item.id === meeting);

    if (!m) {
      throw Error("Meeting not found");
    }

    if (pathname === "/image") {
      return res.end(JSON.stringify({ jpeg: shot(m.lines.find((line) => `shot-${line.id}` === id)) }));
    }

    if (pathname !== "/detail") {
      throw Error("Route not found");
    }

    const rows = ["state", "title", "summary", "notes"].map((field) => ({
      id: field,
      body: m[field] ?? "",
      revision: Number.isInteger(since) ? since : 0,
    }));

    const lines = turns(m).map((t, index) => ({
      id: (t.snapshot ? "shot-" : "") + t.id,
      body: `${new Date(t.seconds * 1000).toISOString().slice(11, 19)}  ${t.speaker}\n${t.text}`,
      revision: index + 1,
    }));

    res.end(JSON.stringify([...rows, ...lines]));
  } catch {
    res.writeHead(400).end();
  }
});

if (process.argv.includes("--app")) {
  process.stdin.resume();
  process.stdin.on("end", () => process.exit(0));
}

server.listen(0, "127.0.0.1", () => {
  const address = server.address();

  if (address && typeof address !== "string") {
    process.stdout.write(`http://127.0.0.1:${address.port}/#${token}\n`);
  }
});
