Status: done

> Note: a run of this task was interrupted on 2026-12-04 when the laptop shut down. Partial uncommitted changes may exist in the working tree (check `git status` and `git diff`). Keep what is correct and finish the task.

# Task 014: brand UI elements in gleaner_ui

Read `TEAM.md` first (Testing mode applies: you may run `flutter analyze` and `flutter test` in `packages/gleaner_ui` and `app/`, one job at a time). Report in English.

## Background

Ahmed chose the UI elements for the brand on 2026-12-04. Read these sources before you start:
- `E:\Digital Shadow\VI\skills\digital-shadow-brand\library\DECISIONS.md`, the bullets "No binary digits in UI elements" and "UI elements".
- The visual reference he chose from: `E:\Digital Shadow\VI\workbench\asset-options\round2.html` (open it as text; copy sizes and steps, do not invent).

The manager's audit of `packages/gleaner_ui` found these gaps:
- `GButton` and `GChip` use rounded corners, and there are no keyboard hints.
- `GToggle` is a round pill with a round knob.
- `GTabs` has underline borders and no counts.
- Full divider lines: `GOptionRow` (bottom border), `GSheet` (top border), `result_screen.dart` (around line 366), and the export sheet.
- Missing: the blinking cursor for the selected item, typewriter motion, the count-up banner, type-to-confirm and badges.
- No binary strings were found. Keep it that way.

Gleaner's own mark and progress is the pixel basket (`basket.dart`). Keep it as the progress animation. The Digital Shadow icon animation, lockup and boot screen do not apply to Gleaner.

## Do

Each component lives in `lib/src/components/`, one file each, built with the existing tokens only (`GTokens`, no new colours). Each one appears in `BrandGallery` and is exported from `lib/gleaner_ui.dart`.

1. **Buttons (`GButton`, `GChip`).** Pixel-stepped corners: one 4 px square step cut from each corner (a custom `ShapeBorder` with straight edges only, no radius). Add an optional `shortcut` text (`⏎`, `ESC`) shown after the label in the faint ink step (`a2`). Show it on desktop only (Windows, macOS, Linux), not on phones. Use it for the main action and for cancel or back on screens that have them, and wire real keyboard shortcuts (`Shortcuts`/`CallbackShortcuts`) so the hint is true.
2. **Selected item.** A blinking block cursor before the selected item in single-choice lists: `GSegmented`, the comment preset sheet, the export format choice, and any other single choice you find. The selected text is full ink, the others dim (`a1`). Under reduced motion (`MediaQuery.disableAnimationsOf`), the block stays solid and the selection stays clear.
3. **Dividers.** Remove the full lines listed above. Use spacing plus `GCornerTicks`: four light corner ticks (ink `a2`) around a section. No full-width lines anywhere in screens.
4. **Toggle (`GToggle`).** A pixel slide switch: square track and square plain knob. The knob moves in visible steps (no smooth slide), with no 1/0 or any text in the knob. Reduced motion: jump straight to the end. Keep the current semantics (`toggled`, label).
5. **Tabs (`GTabs`).** Pixel-stepped tabs (same stepped corner as buttons) with an optional count per tab shown in pixel digits (`DSLatin`, Western digits). Use counts in the result screen tabs (transcripts, comments, chapters and similar), from the reap data.
6. **Typewriter (`GTypewriter`).** Letters appear one by one with a cursor; no glow and no bit-to-letter effect. Use it in at most two important moments (suggested: the video title when a reap finishes, and the empty home heading). Reduced motion: full text at once.
7. **Achievement banner (`GAchievementBanner`).** An in-app banner whose number counts up to the final value. Big moments only: a reap finished (comment count) and a whole queue or collection finished (video count). Reduced motion: final number at once. It must not block input and must leave by itself.
8. **Type-to-confirm (`GTypeConfirm`).** The user types a given word; each letter fills one slot, so progress and mistakes show (a wrong letter is marked). Confirm enables only on a full match. Use it for the riskiest action: the consent dialog in `advanced_screen.dart` for options that send data to another service (`sendsDataTo`). The word comes from `GStrings`, in Arabic and English.
9. **Badges (`GBadge`).** A pixelarticons icon, the full name (no abbreviations) and a count. Use it where the UI shows a counted thing as a chip or a stat (for example the result header). If no place fits, keep it in the gallery and say so in your report.
10. **No binary rule.** Add a test that fails if any `GStrings` value, or any string literal in `packages/gleaner_ui/lib`, holds a run of four or more `0`/`1` characters with nothing else. No bit lines, bit labels or bit effects in any widget.

Strings: every new visible text goes in `GStrings` (Arabic and English). Digits stay Western.

## Tests

- Widget tests per new component: dark and light, RTL and LTR, no overflow, and reduced-motion behaviour (the cursor stays solid, the typewriter shows the full text, the banner shows the final number, the toggle jumps).
- `GButton` shows the shortcut on `TargetPlatform.windows` and hides it on `TargetPlatform.android` (use `debugDefaultTargetPlatformOverride`, reset after).
- `GTypeConfirm`: confirm stays disabled on a wrong or partial word and enables on the exact word.
- The no-binary test from step 10.
- Update existing screen tests that break because of the new widgets. Fix the code, not the test intent.
- Run `flutter analyze` and `flutter test` in `packages/gleaner_ui`, then `flutter test` in `app/`. All must pass.

## Do not

- Do not touch `packages/gleaner_engine`, `packages/gleaner_core` or `docs/DECISIONS-LOG.md`. The manager logs decisions from your report.
- Do not add colours, fonts or packages. Icons must come from the pixelarticons already in `assets/icons/`, or be copied with the brand `tools/icons.py` as in task 002.
- Do not start the emulator or any Android or Windows build.
- Never commit secrets, personal data or `*.log` files.

## Done when

All ten items are in, tests pass, and work is committed in small steps with clear messages. Do not push. The report lists each item with its file, where it is used, and anything you skipped and why.
