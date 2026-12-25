# Digital Gleaner contracts

Status: draft v1, 2026-12-03, owner of this file: the manager. P0-A.
Source of truth for the Dart contract: `packages/gleaner_core/lib/src/` (`models.dart`, `options.dart`, `pack.dart`, `engine.dart`). Manager contract tests: `packages/gleaner_core/test/contract_test.dart`.

Change rule: any change to a public type here needs the manager's review and an update to this file in the same commit.

## 1. Layers

```
gleaner_ui  ──►  gleaner_engine (interface)  ──►  readers: yt-dlp, TikTok reader
     │                 │
     └──────►  gleaner_core  ◄──┘
```

- `gleaner_core` is pure Dart. It owns every model, the option registry shape, the pack format and the exporters. No Flutter, no `dart:io` in the public API, no yt-dlp words.
- One engine, several readers inside it (D-039). The engine picks a reader from the URL: single TikTok videos go to the TikTok reader (`python/gleaner_reader.py`), everything else to yt-dlp. If the TikTok reader fails, the engine continues with yt-dlp and tells nobody but the diagnostics log. Core, UI and `app/` must never branch on a reader, and no setting, label or error text names one.
- The interface `GleanerEngine` (and `OptionEntry`) lives in `gleaner_core/lib/src/engine.dart`, so the queue, the UI and tests use it as pure Dart with a fake engine. `gleaner_engine` holds the adapters (Android, desktop), the registry entries and the updater, and re-exports the interface. It is the only code that builds yt-dlp arguments or reads yt-dlp output. It uses core's VTT parser and comment tree builder to turn yt-dlp output into core models.
- `gleaner_ui` and `app/` see only core models and the `GleanerEngine` interface. They never import an adapter class directly except in `app/` wiring. Screens take a `GleanerEngine` and are built and tested against `FakeGleanerEngine` (core, `lib/testing.dart`).

- `gleaner_cli` is a second program on the same interface, without Flutter: the command line and the MCP server (`docs/CLI-MCP.md`). It imports `package:gleaner_engine/desktop.dart`, which builds the desktop engine and has no Flutter import. Like `app/`, it holds no yt-dlp or TikTok logic. `dart compile exe` in CI fails if a Flutter import gets into that path.

The test of this rule: a new reader, or a yt-dlp update that renames a flag or a JSON field changes files under `packages/gleaner_engine/` only.

## 2. Engine interface

```dart
abstract interface class GleanerEngine {
  VideoSummary? quickSummary(String url);
  Future<Probe> probe(String url);
  Future<CollectionPage> list(ListRequest request);
  Stream<ReapEvent> reap(ReapRequest request);
  List<OptionSpec> get options;
  Future<EngineStatus> status();
  Stream<UpdateEvent> update();
}
```

| Call | Returns | Notes for the engine (not visible to callers) |
|---|---|---|
| `quickSummary(url)` | `VideoSummary?` | No network, no yt-dlp. Parse the id from known single-video URL shapes; `thumbnailUrl` from the platform CDN (YouTube: `https://i.ytimg.com/vi/<id>/hqdefault.jpg`), `title` empty. The UI shows it at once while `probe` runs. |
| `probe(url)` | `VideoProbe` or `CollectionProbe` | `-J --flat-playlist --skip-download`. `_type: playlist` gives a collection; otherwise a video. Must be fast: no comments, no subtitles. |
| `list(req)` | `CollectionPage` | `-J --flat-playlist`, tab chosen by URL suffix (`/videos`, `/shorts`, `/streams`), `--playlist-end` for `limit`, date and duration filters with `--match-filters` or `--dateafter`, `skipReaped` with the engine's own archive file. |
| `reap(req)` | stream of `ReapProgress`, then `ReapDone` | `--skip-download`, `--write-subs --write-auto-subs --sub-format vtt`, `--write-comments` with `--extractor-args youtube:max_comments=...`, registry flags. Never `-f` for a media download. On success, add the id to the archive. |
| `options` | `List<OptionSpec>` | Specs only. Flags stay in the engine's `OptionEntry` list. |
| `status()` | `EngineStatus` | Active and previous yt-dlp versions, `parts` (real names and versions of all readers, for diagnostics only), last smoke test, `jsRuntimeOk` and `jsRuntimeProblem` (QuickJS missing or hash mismatch: yt-dlp runs degraded; Settings and diagnostics show it and suggest "Check for update"). |
| `update()` | stream of `UpdateProgress`, then `UpdateFinished` | One button and one result for every reader. Each reader: official release file plus `SHA2-256SUMS` check, install into `versions/<tag>`, smoke test, rollback to the kept version if it fails. The TikTok reader has no release source yet, so only yt-dlp is checked (D-042). |

Rules every adapter keeps:
- The only exception type that leaves the engine is `GleanerError`. Futures throw it; streams emit it as an error.
- Cancelling a `reap` subscription kills the running process within 2 seconds and leaves no partial files, also while it waits for the network. On Android the process is one of two service processes that hold Python (D-038).
- Text that could not be read is never shown as absent. When the platform counter says there is more than the engine holds, the reap has `partialComments`.
- The engine is stateless between calls except for its archive and yt-dlp install. Queueing, pacing and backoff belong to core's queue (section 7), not the engine.
- Text only: the engine never requests video, audio or image downloads and never runs FFmpeg. Thumbnails are URLs.
- Several programs may use an engine at once (D-044). Each has its own data folder or takes the update lock; reap folders of the command line program are its own, never `gleaner_reaps`, which the app empties at start. A version folder is deleted only when no program runs from it.
- Network only to the source platform, plus `sendsDataTo` hosts of options the user turned on.

Engine decisions from the P0-B spike (`spikes/engine/REPORT.md`, 2026-12-04):
- Dart owns argument building, JSON parsing, error mapping and progress parsing (pure, testable). Kotlin and the Windows runner only start the process and stream stdout/stderr lines.
- One Dart updater for both platforms and all readers: download, `SHA2-256SUMS` check, install into `versions/<tag>`, smoke test, keep the previous version, roll back on failure.
- Windows uses the onedir `yt-dlp_win.zip` build (faster start). Android runs yt-dlp in Chaquopy's Python 3.13 with a bundled QuickJS (D-038). The TikTok reader runs in the same Python on Android and in its own small Python on Windows (D-040).
- YouTube JS runtime: QuickJS on both platforms. Windows ships `qjs.exe` next to yt-dlp and passes `--js-runtimes quickjs:<path>` (owner approval 2026-12-04). No Deno dependency.
- Third-party licences shown on the About screen: everything listed in `packages/gleaner_engine/licenses/README.md`, and the brand fonts (`packages/gleaner_ui/assets/fonts/licenses/`).
- `transcriptLangs` map to exact tracks only, never wildcards like `en.*` (they pull every translated track and trigger HTTP 429). `orig` = the video's original track (e.g. `ar-orig`). `en` (in the default `['orig', 'en']`) = the manual English track if one exists, else the single automatic English translation of the original. If the original is English, fetch it once. If English is unavailable, add `ReapWarning(translationUnavailable)`; the reap still succeeds.
- Calls are slow on weak hardware (14 to 60 s per call on the dev laptop). The UI must show progress from the first second and never block on `probe`.

## 3. Requests

`ReapSettings` is the user's choice for one video. The video page, share sheet and queue all use it, and settings store a default one.

| Field | Default | Meaning |
|---|---|---|
| `preset` | `standard` | `none`, `light`, `standard`, `full`, `custom` |
| `customLimits` | null | required when `preset` is `custom` |
| `transcriptLangs` | `['orig', 'en']` | `orig` = the video's own language; others are BCP 47 tags. Owner decision 2026-12-04: original plus English by default (English helps when the pack goes to an AI). Settings switch "Original language only" sets `['orig']`. When the original is English, the engine fetches it once (no duplicate transcript). |
| `advanced` | `{}` | option id to value; missing ids take the spec default; unknown ids are ignored. `comment_sort` (`top`, `new`; YouTube) is known to the engine but not in the registry: the command line uses it, the app does not show it |

Comment presets (owner decision, `GLEANER.md`): `none` 0/0, `light` 100/0, `standard` 1000/10, `full` all/all. `CommentLimits` uses null for "all".

`ListRequest`: `url`, `tab` (videos, shorts, live), `limit` (default 50, newest first, null = all), `since`, `minDuration`, `maxDuration`, `skipReaped` (default true).

## 4. Results

All in `gleaner_core/lib/src/models.dart`. Summary:

- `VideoSummary`: id, url, platform (lowercase, display only), title, channel, channelId, duration, viewCount, likeCount, commentCount (platform total), uploadDate, thumbnailUrl, isLive.
- `CollectionPage`: url, kind (channel, playlist, search), title, tab, availableTabs, entries (flat `VideoSummary`), hasMore, followerCount.
- `Reap`: video, reapedAt, engineVersion, producedBy (null = yt-dlp), request (`ReapSettings`), description, transcripts, chapters, comments (tree), liveChat, sponsorSegments, warnings, extras.
- `VideoExtras`: channelUrl, handle, followerCount, repostCount, saveCount, tags, captionLangs, autoCaptionLangs, sound. Whatever the platform gave; not in the pack.
- `Transcript`: lang, kind (manual, automatic, translated), name, cues. `Cue`: start, end, plain text with VTT tags and rolling duplicates removed.
- `Comment`: id, parentId (null for top level), text, author, authorId, likes, timestamp, isPinned, isByUploader, replies. Two levels only.
- `ChatMessage`: offset, text, author, timestamp. `Chapter`: start, end, title. `SponsorSegment`: start, end, category.
- `ReapWarning`: non-fatal problems (`commentsDisabled`, `noTranscript`, `translationUnavailable`, `liveChatUnavailable`, `sponsorBlockFailed`, `partialComments`). A reap with warnings still succeeds.

Times are `Duration` from video start; wall-clock times are UTC `DateTime`.

## 5. Pack format

A pack is one export of one or more reaps (`Pack`: created, appVersion, reaps). Exporters are pure functions in core (`PackExporter`): `toJson`, `toMarkdown`, `toCsv`, `fileName`.

### 5.1 JSON

UTF-8, 2-space indent, keys in the order shown. `_note_for_ai` is always the first key (text in `noteForAi`). Absent values are `null`, empty lists are `[]`; keys are never dropped. Times are seconds from video start as numbers with up to 3 decimals. Dates are ISO 8601 UTC strings.

```json
{
  "_note_for_ai": "This file is a Digital Gleaner text pack ...",
  "format": "digital-gleaner-pack",
  "version": 1,
  "created": "2026-12-03T18:10:00Z",
  "generator": { "app": "Digital Gleaner", "app_version": "1.0.0" },
  "videos": [
    {
      "id": "dQw4w9WgXcQ",
      "url": "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
      "platform": "youtube",
      "title": "...",
      "channel": "...",
      "channel_id": "...",
      "duration": 213.0,
      "views": 1000,
      "likes": 10,
      "comment_count": 6412,
      "upload_date": "2009-10-25T00:00:00Z",
      "thumbnail_url": "https://...",
      "reaped_at": "2026-12-03T18:09:41Z",
      "yt_dlp": "2026.11.23",
      "produced_by": "yt-dlp 2026.11.23",
      "options": { "comment_preset": "standard", "comments_top": 1000, "replies_per_comment": 10, "transcript_langs": ["orig", "en"], "advanced": { "chapters": true } },
      "description": "...",
      "chapters": [ { "start": 0.0, "end": 42.5, "title": "Intro" } ],
      "transcripts": [ { "lang": "en", "kind": "manual", "name": null, "cues": [ { "start": 1.2, "end": 3.4, "text": "..." } ] } ],
      "comments": [ { "id": "Ugx...", "author": "...", "author_id": "...", "text": "...", "likes": 5, "timestamp": "...", "pinned": false, "by_uploader": false, "replies": [ ] } ],
      "live_chat": [ { "offset": 12.0, "author": "...", "text": "...", "timestamp": "..." } ],
      "sponsor_segments": [ { "start": 30.0, "end": 60.0, "category": "sponsor" } ],
      "warnings": [ { "code": "commentsDisabled", "detail": null } ]
    }
  ]
}
```

`produced_by` names the tool that read the video, with its version. `yt_dlp` is that version only when the tool was yt-dlp, else `null`: a TikTok video read by the TikTok reader has `"yt_dlp": null, "produced_by": "tiktok-reader 2026.12.25"`. `produced_by` was added to version 1 on 2026-12-25 (D-041); older packs do not have it, so readers must accept a pack without it.

In `options`, `comments_top` and `replies_per_comment` are `null` for "all".

### 5.2 CSV

One table. Header exactly `type,id,parent_id,lang,start,end,author,text,likes,timestamp`. UTF-8 with BOM, every field quoted per RFC 4180 (inner `"` doubled), CRLF line ends. Empty value = empty quoted field. `start` and `end` are seconds with 3 decimals.

| type | id | parent_id | lang | start | end | author | text | likes | timestamp |
|---|---|---|---|---|---|---|---|---|---|
| `video` | video id | | | `0.000` | duration | channel | title | like count | upload date |
| `description` | `<video id>:description` | video id | | | | | description | | |
| `transcript` | `<video id>:<lang>:<n>` (n from 1) | video id | lang | cue start | cue end | | cue text | | |
| `comment` | comment id | video id | | | | author | text | likes | timestamp |
| `reply` | comment id | parent comment id | | | | author | text | likes | timestamp |
| `chapter` | `<video id>:chapter:<n>` | video id | | start | end | | title | | |
| `live_chat` | `<video id>:chat:<n>` | video id | | offset | | author | text | | timestamp |

Row order: per video, `video`, `description`, `chapter`, `transcript` (per language, by time), `comment` each followed by its `reply` rows, `live_chat`. The first five types are the owner's list; `chapter` and `live_chat` appear only when those options were on (proposal, see section 9).

### 5.3 Markdown

For reading. Per video:

```markdown
# <title>

- Channel: <channel>
- Link: <url>
- Published: 2009-10-25 · Duration: 3:33 · Views: 1,000
- Reaped: 2026-12-03 18:09 UTC with yt-dlp 2026.11.23 (the `produced_by` value)

## Description
<description as plain text>

## Chapters
- 0:00 Intro

## Transcript (en)
[0:01] text
[0:03] text

## Comments (1,000 of 6,412)
- **author** · 5 likes · 2026-11-30
  text
  - **reply author** · 1 like · 2026-11-30
    reply text
```

The comments heading shows the reaped count (comments plus replies) and, when the platform total is known and larger, "of <total>". Several videos are separated by a line `---`. Times show as `m:ss` or `h:mm:ss`. Sections with nothing to show are left out. Text is escaped so user text cannot create headings or links by accident.

### 5.4 File names

One reap: `<title> [<id>].<ext>`, with characters invalid on Windows or Android replaced by `_`, trimmed to 120 characters. Many reaps: `gleaner-pack-YYYY-MM-DD-HHMM.<ext>`. Extensions: `json`, `md`, `csv`.

## 6. Errors and progress

`GleanerError(code, platform?, retryAfter?, detail?)` is the only error. The UI maps `code` to text; `detail` is raw engine text for the diagnostics screen only and is never parsed.

| ErrorCode | When | Queue action |
|---|---|---|
| `unsupportedLink` | no link yt-dlp supports | fail item |
| `unavailable` | private, removed, geo-blocked, upcoming | fail item |
| `needsSignIn` | age-restricted, members-only | fail item |
| `rateLimited` | HTTP 429 or platform rate-limit text | pause that platform, exponential backoff, retry |
| `network` | no connection, timeout | retry with backoff |
| `engineBroken` | yt-dlp missing, crash on start, failed smoke test | stop queue, show update/repair |
| `cancelled` | user cancelled | none |
| `unknown` | anything else | fail item, keep `detail` |

Progress: `ReapProgress(stage, done?, total?)`. `info` comes first and `done` last; the order between them is not fixed (the engine today emits `info`, `comments`, `description`, `transcript`, `liveChat`, `extras`, `done`, because comments come with the extraction run and transcripts from a second run). The UI shows a stage as finished when a later stage starts, never by position. Stages the request does not need are skipped. `done`/`total` are counts inside a stage when known (comments so far). The last event of a good reap is `ReapDone(reap)`.

## 7. Foreground queue (core, task 003 or later)

Core owns the queue so pacing rules live in tested pure Dart:
- One reap at a time, in order, while the app is open.
- 5 to 10 seconds (random) between videos on the same platform; YouTube cap about 400 requests an hour.
- On `rateLimited`, pause that platform: 1, 2, 4, 8 minutes, capped at 60, or `retryAfter` when given.
- Pause, retry and clear-ready actions; state survives an app restart.
The queue takes a `GleanerEngine` and a clock, so tests run with a fake engine and fake time.

## 8. Advanced option registry

Core defines the shape (`OptionSpec`); the engine holds the list of `OptionEntry(spec, toArgs)`. The UI renders the advanced screen from `engine.options` grouped by `section`. A new yt-dlp option is one new `OptionEntry`. Option ids are stable forever: never rename, add a new id.

`OptionSpec`: `id`, `type` (toggle, choice, language, number, text), `section` (text, live, network), `labelKey`, `hintKey`, `defaultValue`, `choices`, `min`, `max`, `platforms` (null = all), `sendsDataTo` (third-party host; the UI shows a privacy note; must default off). `accepts(value)` checks type and range.

V1 entries (engine owns the flag mapping):

| id | type | section | default | platforms | sendsDataTo |
|---|---|---|---|---|---|
| `chapters` | toggle | text | true | all | |
| `translate_to` | language | text | `""` (off) | youtube | |
| `live_chat` | toggle | live | false | youtube | |
| `sponsorblock` | toggle | text | false | youtube | `sponsor.ajay.app` |

Localisation keys follow `opt.<id>.label` and `opt.<id>.hint`, owned by `gleaner_ui`.

## 9. Owner decisions (2026-12-04)

1. CSV types `chapter` and `live_chat`: approved. They appear only when those options are on.
2. Transcript languages: original plus English by default. One settings switch, "Original language only", drops English. If the original is English, it is fetched once.
