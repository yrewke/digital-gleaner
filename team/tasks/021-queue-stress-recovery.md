Status: ready

# Task 021: queue stress and kill-recovery tests

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` only in the projects you change, one job at a time. Do not run local Windows or Android builds, and never start the emulator. Report in English.

## Do

Add tests in `packages/gleaner_core/test/` with `FakeGleanerEngine` and `MemoryStore` (and `fake_async` where timing matters):
1. **Stress:** 500 queued videos across 3 platforms; random fails (network, rate limit with `retryAfter`, unavailable), cancels and pauses. Every item ends in exactly one final state, network retries stop at 3, rate-limit waits are honoured, and per-platform pacing is kept.
2. **Kill recovery:** save the queue mid-run (an item running, others waiting, one rate-limited), build a new `ReapQueue` from the same store as after an app kill, and check that the running item goes back to waiting (or is redone), nothing is lost or doubled, and done items stay done.
3. **Hold:** `setHeld(true)` during a run lets the current item finish and starts no new one; `setHeld(false)` resumes.
4. **Order:** items keep the order they were added in, and moving or removing items mid-run is safe.

If a test exposes a real bug, fix it in `queue.dart` with the smallest change and say so in the report.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent, unless the test is wrong (say why in the report).
- Do not change `docs/DECISIONS-LOG.md`. List any decision in the report under "Decisions for the log"; the manager logs it.
- Do not change product scope: Gleaner is text only (no media download).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
