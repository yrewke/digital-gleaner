Status: ready

# Task 003: gleaner_core models, parsers, exporters and fake engine

Read `TEAM.md` first, then `docs/CONTRACTS.md` fully. You are the Codex worker. Work only in `packages/gleaner_core/`.

## Tonight's mode

Follow "Tonight's mode" in `TEAM.md`: write code and tests, but do not run `flutter test`, `dart test`, `flutter analyze` or any build. `dart pub get` is allowed. Done means the code and tests are written and should pass in theory.

## Do

1. Copy `docs/contracts/gleaner_core/lib/` into `packages/gleaner_core/lib/` and `docs/contracts/gleaner_core/test/contract_test.dart` into `packages/gleaner_core/test/`, unchanged. The contract test is the manager's: make your code satisfy it, do not edit it. Library files: `gleaner_core.dart`, `src/models.dart`, `src/options.dart`, `src/pack.dart`, `src/engine.dart`. Add `test` as a dev dependency. Replace the task 001 placeholder. Do not change any public type or name from the contract. If you think a contract change is needed, write it in your report instead.
2. `lib/src/vtt.dart`: `List<Cue> parseVtt(String text)`. Handles `WEBVTT` header, NOTE/STYLE blocks, cue settings after the timestamp, `mm:ss.mmm` and `hh:mm:ss.mmm`, inline tags (`<c>`, `<00:00:01.000>`, `<b>` etc.) and HTML entities. Remove YouTube auto-caption rolling duplicates: when a cue's first line repeats the previous cue's last line, keep only the new text; drop empty cues. Export from `gleaner_core.dart`.
3. `lib/src/comment_tree.dart`: `List<Comment> buildCommentTree(List<Comment> flat, CommentLimits limits)`. Input is flat with `parentId` (yt-dlp uses `root` for top level: treat `root`, `''` and null as top level). Keep source order. Apply `limits.top` to top-level comments and `limits.repliesPer` per comment (null = all). Orphan replies (parent missing) are dropped. Returns new `Comment` objects with `replies` filled.
4. `lib/src/exporters.dart`: `class GleanerPackExporter implements PackExporter`, exactly per CONTRACTS.md section 5 (5.1 JSON key order and `null` rules, 5.2 CSV columns, row ids, row order, BOM, quoting, CRLF, 3-decimal seconds, 5.3 Markdown layout and escaping, 5.4 file names). Use `dart:convert` only.
5. `lib/src/links.dart`: `String? extractUrl(String sharedText)` returns the first `http(s)://` URL in shared text (share intents add titles around the link), trimmed of trailing punctuation.
6. `lib/testing.dart` (separate library, not exported from `gleaner_core.dart`): `class FakeGleanerEngine implements GleanerEngine` with constructor `FakeGleanerEngine({Duration step = const Duration(milliseconds: 300)})` and sample data: two videos (one Arabic title, one English), one channel collection of 12 entries over tabs videos/shorts, a reap that emits each `ReapStage` with small delays (configurable `Duration step`, default 300 ms) and ends with `ReapDone` holding a full `Reap` (description, 2 transcripts, chapters, 20 comments with replies). Constructor flags to make the next call throw a given `GleanerError`. `options` returns the four V1 specs from CONTRACTS.md section 8. `update()` emits progress then `UpdateFinished(upToDate, ...)`. Also export `sampleReap()` and `samplePack()` for other packages' tests.

## Tests (`packages/gleaner_core/test/`)

- `vtt_test.dart`: also parse the real fixture `packages/gleaner_engine/test/fixtures/auto_en_orig.vtt` (copy it into `packages/gleaner_core/test/fixtures/`; do not edit the engine package) and check no cue repeats the previous cue's text. Plain cues, hour timestamps, cue settings, tags and entities stripped, YouTube rolling duplicate sample (write a 6-cue sample in the test), empty cues dropped.
- `comment_tree_test.dart`: `root` parents, presets none/light/standard/full limits, orphan replies dropped, order kept.
- `exporters_test.dart`: JSON first key is `_note_for_ai`, key order, `null` kept, times as seconds; CSV starts with BOM bytes EF BB BF, header exact, a text with `"`, comma and newline quoted correctly, CRLF, reply `parent_id` is the comment id, transcript id format; Markdown headings and nested replies; file names for one and many reaps with invalid characters.
- Transcript languages: the exporters write `transcript_langs` from the reap's settings; the fake `sampleReap()` uses the default `['orig', 'en']` with an Arabic original, so it has two transcripts (ar, en).
- `options_test.dart`: `OptionSpec.accepts` for each type; every spec in `FakeGleanerEngine().options` with `sendsDataTo` has a false default.
- `links_test.dart`: link inside Arabic text, trailing `.` and `)` removed, no link returns null.

## Do not

- Do not touch other packages, `docs/` or `team/`.
- No Flutter dependency and no `dart:io` in `lib/`.

## Done when

- All files above exist with the tests written.
- Committed on `main` with message `feat(core): models, VTT parser, comment tree, pack exporters, fake engine`.

## Report

Short report: files created, any contract question, anything left undone.

Write the report in English (TEAM.md rule 8), not Arabic.
