# fix-five-e2e-bugs: Fix the five bugs found by the v0.5.5 end-to-end test
Status: parked
Updated: 2026-12-23T05:55:17.886Z
Next ids: c7 D9 R3 S1

## Goal

Fix the five defects the v0.5.5 end-to-end test found on macOS and Windows: reset progress leaves no backup, Settings is unreadable to screen readers, the title bar is hidden from screen readers, 33 of 420 songs caption the wrong track number, and Enter does not retry a refused room code. Each fix carries a test that fails before it and passes after it.

## Done when

- [x] c1 Resetting progress writes a backup of the save first, and Restore backup brings the wiped records and stats back evidence: PR 90's CI build at 3b4f460 on a throwaway Mac and Windows 11: a reset left one backup with the old totals and records, Settings listed it, Restore brought them back; on macOS an unwritable save folder stopped the reset with nothing lost.
- [x] c2 Opening Settings exposes its rows, sliders and buttons to assistive technology on macOS and Windows without opening a dialog first evidence: Same builds: Settings opened normally exposed every row, slider and button on both systems, with no accessibility error in the Windows log; VoiceOver spoke the Back button and the Volume slider.
- [x] c3 The title bar's update badge, and on Windows its minimise, maximise and close buttons, are exposed to assistive technology evidence: Same builds: the update badge was exposed and opened its dialog on both systems; on Windows, Minimise, Maximise, Restore and Close each worked when pressed through the accessibility interface.
- [x] c4 The caption of every bundled song names the track number of the era it is shown under, or no number evidence: All 420 bundled captions compared before and after: 69 visible numbers removed, 334 unchanged, none changed to another number; the Anti-Hero single read Midnights in a real round on macOS.
- [x] c5 After a refused room code, pressing Enter in the code field tries the code again without a click evidence: Same builds: Enter retried a refused code on both systems, typing replaced it, a short code could be finished, and on macOS Enter also worked after a click on Join.
- [x] c6 The fixes are in pull requests with green CI, awaiting the user's merge evidence: https://github.com/SatanshuMishra/project-swiftee/pull/90 is open, mergeable and green at 3b4f460, awaiting the user's merge.

## Where things stand

The brief is handed off at docs/specs/fix-five-e2e-bugs.md with five Steps in one MSP, e2e-fixes. Nine draft tests fail on 4b42b4c for the reported reasons. FEATURE branch fix/fix-five-e2e-bugs is pushed and the run home is ~/.mitosis/project-swiftee/fix-five-e2e-bugs.

## Next step

The user merges https://github.com/SatanshuMishra/project-swiftee/pull/90; once GitHub shows it merged, fast-forward main, resume this thread and run pipeline drive event --name feature-merged for slug fix-five-e2e-bugs.

## Decisions in force

- D1 hand-off: build the five fixes from the brief in the standard lane: Build all five from the brief, unattended, on the user's request "Fix all five". The user alone merges the pull requests.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: feature-ci-fix ci-gave-up: review: The Windows CI failure came from the runner image dropping unzip. Both Windows jobs now install a pinned unzip before the Flutter setup, a new workflow test covers it, and the feature branch is pushed as a fast-forward.
- D4 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D5 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D6 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D7 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D8 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks


## Settled, do not reopen

## Where the details live

- Lane: standard. Released v0.5.5 is main at 4b42b4c, and is the build the defects were seen on
- Code named by the test: lib/data/save/save_store.dart, lib/ui/screens/settings_screen.dart, lib/app/app.dart, lib/ui/chrome/caption_buttons.dart, lib/ui/screens/game_screen.dart, lib/ui/screens/together/join_room_screen.dart
