# Gleaner on the command line and in Claude

`gleaner.exe` reads the public text of a video: details, transcript, comments. It is one Windows program with two uses: commands for you and your scripts, and an MCP server for Claude and other AI clients. It uses the same engine as the Digital Gleaner app, so results, limits and warnings are the same. It never downloads video, audio or images, needs no account, and reads no cookies.

## Install

1. Unpack the folder anywhere, for example `C:\Tools\gleaner-cli`. Keep `gleaner.exe` and `engine\` together.
2. Run `gleaner.exe status`. It should print `ready: true`.

Nothing else is needed: no Python, Dart or Flutter. To type `gleaner` without a path, add the folder to your PATH.

To remove it, delete the folder and `%LOCALAPPDATA%\Digital Gleaner CLI`.

## Commands

| Command | What it gives |
|---|---|
| `gleaner info <video>` | title, channel, followers, date, counts, chapters, description, caption languages |
| `gleaner transcript <video>` | `[mm:ss] text` lines. `--lang orig,en`, `--no-auto` |
| `gleaner comments <video>` | comments with likes and replies. `--max 100`, `--replies 5` (a number or `all`), `--sort new` (YouTube) |
| `gleaner reap <video>` | everything as one pack, as the app exports it. `--format json`, `md` or `csv`; `--output` a file or folder; `--comments none`, `light`, `standard` or `full`; `--lang`, `--translate-to`, `--live-chat`, `--sponsorblock`, `--no-chapters` |
| `gleaner list <channel, playlist or profile>` | link, length, title. `--max 50`, `--tab shorts`, `--since 2026-01-31`, `--min-duration`, `--max-duration` |
| `gleaner search "<words>"` | YouTube search. `--max 10` |
| `gleaner status` | engine health, versions, folders. No network |
| `gleaner update` | newest reading tools, tested before use, with a way back if the test fails |
| `gleaner mcp` | the MCP server; the client starts it |

Every command has `--help`, `--quiet`, `--verbose` (real reasons on stderr) and `--timeout <seconds>`. All but `reap` and `mcp` have `--json`.

- Data goes to stdout, progress and problems to stderr. Both are UTF-8, also in a console with another code page. Old PowerShell decodes what it pipes with its own setting; run `[Console]::OutputEncoding = [Text.Encoding]::UTF8` first, or use `--output`.
- Put quotes around links with `&`.
- Ctrl+C stops the command and every program it started.
- `--output <file>` replaces the file. In a folder, the pack gets its own name and never replaces another one.

### Exit codes

| Code | Meaning |
|---|---|
| 0 | ok |
| 1 | unexpected failure; `--verbose` shows why |
| 2 | wrong arguments |
| 3 | result written, but something that was asked for is missing (some comments, a transcript, or the time limit came first) |
| 4 | the video has no such text, or the list is empty |
| 5 | not a link Gleaner can read, or a channel where a video was expected |
| 6 | private, removed, blocked or not yet published |
| 7 | only for signed-in users |
| 8 | the platform is limiting requests; wait |
| 9 | no connection |
| 10 | the engine does not start; see `gleaner status` |
| 11 | the time limit was reached with nothing to show |
| 12 | the update failed; the old version stays |
| 13 | the file could not be written |
| 130 | cancelled with Ctrl+C |

## Claude Code

```powershell
claude mcp add --scope user digital-gleaner -- "C:\Tools\gleaner-cli\gleaner.exe" mcp
```

If an older server has that name, remove it first: `claude mcp remove --scope user digital-gleaner`. Open sessions keep the old server until they restart.

## Claude Desktop and other clients

Settings, Developer, Edit Config (`claude_desktop_config.json`), then restart Claude Desktop:

```json
{
  "mcpServers": {
    "digital-gleaner": {
      "command": "C:\\Tools\\gleaner-cli\\gleaner.exe",
      "args": ["mcp"]
    }
  }
}
```

## Tools

| Tool | Parameters (defaults) |
|---|---|
| `video_info` | `url`, `desc_chars` 1500, `max_chars` 8000 |
| `transcript` | `url`, `lang` "orig", `auto` true, `offset` 0, `max_chars` 20000 |
| `comments` | `url`, `max` 100, `sort` "top", `max_replies` 5, `offset` 0, `max_seconds`, `max_chars` 20000 |
| `search` | `query`, `max` 10, `platform` "youtube", `max_chars` 10000 |
| `channel_videos` | `channel_url`, `max` 30, `tab` "videos", `offset` 0, `max_chars` 15000 |
| `tiktok_info` | `url`, `desc_chars` 1500, `max_chars` 6000 |
| `save_pack` | `url`, `format` "json", `comments` "standard", `lang` "orig,en", `folder`, `max_seconds` |

- **Size.** Replies stay within `max_chars`. Longer results give `next_offset`; asking for the next page within 15 minutes costs no new request. `save_pack` writes everything to a file and returns its path.
- **Missing is said.** `comments_read` reads like "120 of 6,412" with the reason. `partial` and `warnings` mark incomplete results.
- **Time.** A call ends after 150 seconds (`GLEANER_TIMEOUT`, or `max_seconds` on the slow tools). Before that, a smaller read is tried and marked `partial`. Clients that ask for progress get a message every 5 seconds. Cancelling ends the call and its programs.
- **Load.** One server runs two calls at a time; more wait their turn.
- **Untrusted text.** Titles, transcripts and comments are written by strangers. Descriptions and results say so to the model.
- **Several sessions** can each run their own server. An update installs beside the version in use and never replaces files another copy is running from.

Changed from the first Python server: `transcript` returns the video's own language unless `lang` asks for more (it was `ar,en`), wrong parameter names are refused, and errors have `isError` set with a code and a sentence.

## Settings

| Variable | Meaning |
|---|---|
| `GLEANER_TIMEOUT` | seconds for one MCP call, 150 |
| `GLEANER_DATA_DIR` | updates and cache, `%LOCALAPPDATA%\Digital Gleaner CLI`. The app has its own folder |
| `GLEANER_PACK_DIR` | where `save_pack` writes, `Documents\Digital Gleaner` |
| `GLEANER_ENGINE_DIR` | the shipped tools, `engine\` beside `gleaner.exe` |

Nothing is contacted but the platform of the link, GitHub on `gleaner update`, and `sponsor.ajay.app` with `--sponsorblock`. The program does not record what you read.

## Build and check

From `packages/gleaner_cli`, with the engine folder from `gleaner_engine/tool/fetch_windows_bins.dart`:

```
dart test
dart run tool/package.dart <engine folder> <new folder>
dart run tool/smoke.dart <that folder>                             offline
dart run tool/smoke.dart <that folder> <YouTube link> <TikTok link>  every command and tool, for real
```

CI does the first three and keeps the folder as `gleaner-cli-windows-x64`.
