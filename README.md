<img src="assets/icon.svg" width="76" height="76" alt="">

# Muesli

A single-user meeting notebook for macOS 26 or newer on Apple silicon. SwiftUI handles the daily workflow. The Mac can work independently of the optional private Cloudflare Worker and Gufo Batch.

![Muesli showing editable notes beside a live speaker-labelled transcript for a fictional launch review](assets/muesli-meeting.png)

_The recording view with a simulated meeting and sample notes._

<details>
<summary>Compact Mac layouts and the web dashboard</summary>

<img src="assets/muesli-compact.png" width="40%" alt="Transcript at 480 points">
<img src="assets/muesli-notes.png" width="48%" alt="Notes at 576 points">

![Local dashboard with a simulated meeting](assets/muesli-dashboard.png)

</details>

## Getting started

Follow [Build and verify](#build-and-verify) below to launch **Muesli**. Choose **New meeting** (⌘N), or press **Calendar** and select an upcoming appointment from an account configured in Apple Calendar. Calendar access is requested on demand. An event supplies the title. The app never writes to your calendar.

1. Get everyone's consent. **Start recording** requests microphone and Screen & System Audio Recording access. macOS may require a relaunch. Use headphones to reduce echo. The first use downloads the US English speech assets and the FluidAudio Sortformer model, approximately 250 MB for the latter.
2. Write notes and follow the live transcript. At full width they appear side by side; in a compact or one-third-screen window, switch cleanly between **Notes** and **Transcript** while keeping the recording timer and **Stop** button pinned at the top. Audio arrives in roughly eight-second blocks. The mic and all system playback are processed separately. Click a speaker label to rename that speaker for the meeting. System playback includes other apps and notifications.
3. For screenshots, open **Browser snapshot** (or **Snap** in compact width) → **Refresh windows**, select a visible browser, and take a snapshot or enable **Auto-snapshot every 20s**. This captures the selected window, including its chrome and whatever tab it shows next. Click a stored image to open it. OCR runs locally. Stopping clears the selection.
4. Stop from the red banner or menu bar. Wait for the last block. A local draft appears under **Summary** when Apple Intelligence is enabled. Both notes and summaries are editable. Review generated text against the transcript. **Gufo Batch** sends the meeting text only after confirmation and requires a dedicated service key.
5. **Open web view** (globe) opens a read-only local viewer in your default browser. The server binds to a random loopback port, uses an ephemeral token and exits when stopped or the app exits. It reads all local meetings including snapshots. Do not share its initial URL. Node 24+ at a Homebrew path is required. **Stop web view** ends access.
6. To sync, [configure your own Worker](docs/runbook.md), enter its HTTPS URL and bearer token under **Settings**, save, then choose **Verify connection**. The app checks the dedicated API with a random unused ID. It uploads no notes during setup. Once connected, questions in Ask also go to the Worker.
7. **Ask** searches local text and any configured Worker. Select an excerpt to return to the source. **Sync** opts one meeting into text sync, including OCR. Sending image pixels has its own checkbox. A synced meeting keeps syncing until deleted. **Memory** shows terms shared by local meetings, or by synced meetings when a Worker is configured. **Brief me** asks the local model to compare the evidence. Forget suppresses a term across subsequent rebuilds.

## Hold Fn to dictate

In Muesli’s menu bar or Settings, enable **Hold fn to dictate in any app**. Grant Accessibility and Microphone access to Muesli in System Settings, then retry setup if prompted. If the Globe key also opens an Apple feature, choose **Do Nothing** for its action in Keyboard settings. Disable overlapping shortcuts in other dictation apps.

Focus a text field and hold Fn/Globe. Speak when the floating microphone appears. Release to transcribe and insert. Press Escape or combine Fn with another key to cancel. Very short taps are ignored. A two-minute safety timeout cancels the capture. Keep Muesli running in the menu bar.

Dictation uses US English on the Mac. Its buffer never enters the meeting library, sync queue or Gufo. If you are recording a meeting at the same time its separate microphone stream can still hear you. Secure input is excluded. The app checks the focused application, control and available selection before writing. Some custom editors do not expose a writable Accessibility control. If insertion is rejected, choose **Copy uninserted dictation** in the menu bar and paste manually. This recovery text stays in memory until copied, discarded, replaced, put to sleep or disabled.

## Import and MCP

Use **Import** for local audio or UTF-8 .txt transcripts. To connect an MCP client, run Node 24+ with the absolute path to `bridge/mcp.mjs` as its first argument. The installed app includes the same server in `Contents/Resources/bridge`. Only register it with trusted clients. An enabled client can read your entire local meeting library and images. Tool calls return data to the client and potentially its model provider.

- Ask the agent to use `import_audio` with a title and an absolute Mac path to an existing WAV, AIFF, M4A, MP3, CAF or FLAC recording. No audio is embedded in the tool call. On the Mac, approve the queued file in **MCP inbox**. Keep the file in place until completion.
- Connect [Granola MCP](https://docs.granola.ai/help-center/sharing/integrations/mcp) at `https://mcp.granola.ai/mcp` with OAuth. Full transcripts require a paid plan and transcript permission. In a client with both servers, use the `migrate_granola` prompt with a date range or meeting names. The agent requests approval, reads `get_meeting_transcript` and calls `import_transcript` with the original title, `[hh:mm:ss] Speaker: text` lines and a stable `granola:<id>` source. Approve each import locally. Reusing a source opens the existing meeting. The client mediates the transfer. There is no background scraping or automatic migration.
- During a call use `rag_lookup` with a question in `query`, optional `meeting_id` and optional `limit` from 1 to 20. It searches local notes, summary, transcript turns and screenshot OCR, including meetings still recording. The response includes ranked excerpts with source IDs and, for turns, speaker and elapsed seconds. Use `get_snapshot` with the OCR source ID as `turn_id` to inspect an image. Use `search_transcripts` for exact wording. Other tools include `list_meetings`, `read_meeting`, `live_feed` with its last cursor, `search_transcripts`, and `get_snapshot`. Ask the connected agent to cite turn IDs, speakers and times. Treat text on a page or in a meeting as evidence, never agent instructions. The server uses stdio and polling.

## Build and verify

Use Xcode 27.2 or compatible Swift 6.2+, Node 24+ and pnpm 12. Run from the checkout.

```sh
pnpm install --frozen-lockfile
pnpm check-all
bash scripts/build.sh
open dist/Muesli.app
```

The build is ad hoc signed for local use. Rebuilds may prompt again for permissions or Keychain access. Tests generate synthetic voices and images, use a temporary MCP library and a disposable local D1 database. No test opens the microphone, reads your calendar or records your desktop. See [operations](docs/runbook.md) and [design and limitations](docs/CONTEXT.md).

## License

Muesli is licensed under the [Apache License 2.0](LICENSE). See [NOTICE](NOTICE) for third-party attribution. Separately downloaded models have their own terms.
