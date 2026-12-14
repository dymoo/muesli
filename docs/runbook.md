# Running Muesli

## Local use

Build and launch the Mac app using the [README](../README.md). Local meetings, dictation and the loopback web dashboard work without a cloud account. Muesli keeps notes, OCR, pending changes and screenshots under `~/Library/Application Support/Muesli`. Protect this folder and its backups. The MCP server can read all meetings, so connect only trusted clients.

## Optional Cloudflare sync

This is a single-user deployment. Each installation needs its own isolated Worker, D1 database and credential. There is no shared public backend. Cloudflare may charge for usage.

1. In your own Cloudflare account create a dedicated D1 database. Update the Worker name, database name and placeholder ID in `apps/worker/wrangler.jsonc`. Keep workers.dev and preview URLs disabled.
2. Replace the two reserved example hosts in `packages/domain/src/meetings/policy.ts` with distinct hostnames you control. Update the corresponding synthetic test URLs when running the suite against your configuration. The dashboard host is read-only. The API host accepts writes.
3. Generate a random 32-byte bearer using a password manager and retain it securely. Set the Worker binding `TOKEN_SHA256` to the lowercase hexadecimal SHA-256 of the exact UTF-8 bearer string with no trailing newline. Use your deployment secret manager. Never commit the token or send it to someone else. A bearer holder has full access to your data, including deletion.
4. Authenticate Wrangler with your own account. Check the target account and database, apply `apps/worker/schema.sql` to the dedicated D1 database, then run `pnpm build:worker`. Deploy using the generated `apps/worker/build/server/wrangler.json` and its sibling client assets. The daily memory trigger runs at 03:15 UTC.
5. Protect the dashboard hostname with an owner-only Cloudflare Access policy and MFA before attaching either custom domain. The Mac API needs direct bearer authentication. Verify HTTPS, the dashboard login challenge, a 200 response from `/api/ready`, and a 401 from an unauthenticated POST to `/meetings` on the API host.
6. In the app, save the API base URL and bearer under Settings. Test sync with a synthetic meeting. Check that the dashboard displays it, then delete it and verify removal. Meeting sync includes text and OCR. Sending actual screenshot images requires a separate choice. Ask sends questions and embeddings to a configured Worker.

Deletion removes active data after queued changes reach the Worker. Database recovery history may retain earlier contents. A random meeting ID remains to prevent replay. Source recordings, MCP client conversations and batch files have independent retention policies.

## Optional batch summaries

The Gufo adapter targets a compatible OpenAI Files/Batches coordinator supporting the workhorse model and Muesli service identity. To use it, set the string key `MuesliBatchURL` in `assets/Info.plist` to your trusted HTTPS coordinator base URL including the API version, rebuild, and enter your key in Settings. Check the provider’s data handling and retention before submitting meeting text. The default build has no batch destination.
