import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { once } from "node:events";
import { mkdtempSync, writeFileSync, rmSync, readdirSync } from "node:fs";
import { tmpdir } from "node:os";

const root = mkdtempSync(tmpdir() + "/muesli-mcp-");

try {
  const line = { id: "turn", speaker: "Remote 1", text: "Synthetic launch", seconds: 4 };

  writeFileSync(
    root + "/library.json",
    JSON.stringify({
      meetings: [{ id: "demo", title: "Demo", state: "Recording", date: 1, lines: [line], names: {} }],
    }),
  );

  function run(method, params) {
    const result = spawnSync(process.execPath, [process.env.MUESLI_TEST_SERVER || "bridge/mcp.mjs"], {
      input: JSON.stringify({ jsonrpc: "2.0", id: 1, method, params }) + "\n",
      encoding: "utf8",
      env: { ...process.env, MUESLI_HOME: root },
    });

    assert.equal(result.status, 0, result.stderr);

    return JSON.parse(result.stdout).result;
  }

  const call = (name, args) => JSON.parse(run("tools/call", { name, arguments: args }).content[0].text);

  assert.equal(run("tools/list").tools.length, 8);
  assert.equal(call("list_meetings")[0].state, "Recording");

  const feed = call("live_feed", { meeting_id: "demo" });

  assert.equal(feed.turns[0].text, "Synthetic launch");
  assert.equal(call("live_feed", { meeting_id: "demo", cursor: feed.cursor }).turns.length, 0);
  assert.equal(call("search_transcripts", { query: "launch" }).length, 1);

  if (process.platform === "darwin") {
    const docs = {
      meetings: [
        {
          id: "pricing",
          title: "Procurement",
          date: 1,
          names: {},
          lines: [{ ...line, text: "The price is fifty dollars per month." }],
        },
        {
          id: "garden",
          title: "Planning",
          date: 2,
          names: {},
          lines: [{ ...line, text: "We should plant trees in the orchard." }],
        },
      ],
    };

    writeFileSync(root + "/library.json", JSON.stringify(docs));

    const first = call("rag_lookup", { query: "How much does it cost?", limit: 1 })[0];

    assert.equal(first.meeting_id, "pricing");
    assert.equal(first.source_id, "turn");
    assert.equal(first.seconds, 4);
    assert.equal(first.speaker, "Remote 1");
    assert.equal(first.excerpt, docs.meetings[0].lines[0].text);
    assert.ok(
      call("rag_lookup", { query: "price", meeting_id: "garden" }).every(
        (hit) => hit.meeting_id === "garden",
      ),
    );
    writeFileSync(
      root + "/library.json",
      JSON.stringify({
        meetings: [{ id: "demo", title: "Demo", state: "Recording", date: 1, lines: [line], names: {} }],
      }),
    );
  }

  assert.ok(call("import_audio", { title: "Synthetic", path: "/tmp/fixture.wav" }).id);
  assert.ok(call("import_transcript", { title: "Synthetic", transcript: "Ada: Hello" }).id);
  assert.equal(readdirSync(root + "/Inbox").length, 2);
  assert.ok(run("prompts/get", { name: "migrate_granola", arguments: { scope: "today" } }).messages.length);

  const server = spawn(process.execPath, [process.env.MUESLI_TEST_WEB || "bridge/web.mjs"], {
    env: { ...process.env, MUESLI_HOME: root },
  });

  try {
    const [stdoutLine] = await once(server.stdout, "data");
    const url = new URL(stdoutLine.toString().trim());

    assert.equal(url.hostname, "127.0.0.1");

    assert.equal((await fetch(url.origin + "/assets/")).status, 404);
    const pageResponse = await fetch(url);

    assert.equal(pageResponse.status, 200);
    assert.equal(pageResponse.headers.get("x-frame-options"), "DENY");
    assert.ok(pageResponse.headers.get("content-security-policy")?.includes("script-src 'self'"));

    const html = await pageResponse.text();

    assert.ok(html.includes("Muesli"));
    assert.ok(html.includes('class="dark"'));

    const scriptMatch = html.match(/src="(\/assets\/[^"]+\.js)"/);
    const styleMatch = html.match(/href="(\/assets\/[^"]+\.css)"/);

    assert.ok(scriptMatch, "Expected bundled JS asset link");
    assert.ok(styleMatch, "Expected bundled CSS asset link");

    const jsResponse = await fetch(url.origin + scriptMatch[1]);
    const cssResponse = await fetch(url.origin + styleMatch[1]);

    assert.equal(jsResponse.status, 200);
    assert.equal(cssResponse.status, 200);
    assert.ok((await cssResponse.text()).includes("#18181a"));

    const request = async (path, body, token = url.hash.slice(1)) =>
      fetch(url.origin + "/" + path, {
        method: "POST",
        headers: { authorization: "Bearer " + token },
        body: JSON.stringify(body),
      });

    assert.equal((await request("meetings", {}, "bad")).status, 401);
    assert.equal((await (await request("meetings", {})).json())[0].body, "Demo");
    assert.ok(
      (await (await request("detail", { meeting: "demo", since: 0 })).json()).some((x) =>
        x.body?.includes("Synthetic launch"),
      ),
    );
  } finally {
    server.kill();
  }

  console.log("MCP and local web integration passed");
} finally {
  rmSync(root, { recursive: true, force: true });
}
