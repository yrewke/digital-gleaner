Status: ready

# Task 016: accessibility and RTL

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` only in the projects you change, one job at a time. Do not run local Windows or Android builds, and never start the emulator. Report in English.

## Do

1. **Semantics.** Every interactive widget in `packages/gleaner_ui` (buttons, icon buttons, chips, toggles, tabs, option rows, sheets, the basket progress) has a clear semantics label from `GStrings`. Icon-only buttons get a label and a tooltip. Progress exposes its value (`Semantics(value: ...)`).
2. **Text scaling.** All screens work at text scale 1.0, 1.5 and 2.0 with no overflow. Wrap or scroll instead of clipping.
3. **Reduced motion.** Every animation (basket, stages stripe, cursor blink, typewriter, banner count-up, toggle steps) respects `MediaQuery.disableAnimationsOf`.
4. **RTL.** Arabic layout mirrors correctly: paddings use `EdgeInsetsDirectional`, alignments use `AlignmentDirectional`, and directional icons mirror. Mixed Arabic and English text (titles, URLs) keeps the right bidi order. Wrap URLs and ids in LTR isolation (`Directionality(textDirection: TextDirection.ltr)` or the Unicode isolates).
5. **Touch targets.** At least 48x48 on phones (`GTokens.touchTarget`).

## Tests

For each screen in `packages/gleaner_ui/test/`: pump it in Arabic RTL and English LTR at text scale 2.0 with no overflow. Run `meetsGuideline(androidTapTargetGuideline)`, `labeledTapTargetGuideline` and `textContrastGuideline` on dark and light themes. Add a reduced-motion test per animated widget.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent, unless the test is wrong (say why in the report).
- Do not change `docs/DECISIONS-LOG.md`. List any decision in the report under "Decisions for the log"; the manager logs it.
- Do not change product scope: Gleaner is text only (no media download).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
