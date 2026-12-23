# fix-five-e2e-bugs: Fix the five bugs found by the v0.5.5 end-to-end test
Status: active
Updated: 2026-12-23T00:13:12.099Z
Next ids: c7 D2 R1 S1

## Goal

Fix the five defects the v0.5.5 end-to-end test found on macOS and Windows: reset progress leaves no backup, Settings is unreadable to screen readers, the title bar is hidden from screen readers, 33 of 420 songs caption the wrong track number, and Enter does not retry a refused room code. Each fix carries a test that fails before it and passes after it.

## Done when

- [ ] c1 Resetting progress writes a backup of the save first, and Restore backup brings the wiped records and stats back
- [ ] c2 Opening Settings exposes its rows, sliders and buttons to assistive technology on macOS and Windows without opening a dialog first
- [ ] c3 The title bar's update badge, and on Windows its minimise, maximise and close buttons, are exposed to assistive technology
- [ ] c4 The caption of every bundled song names the track number of the era it is shown under, or no number
- [ ] c5 After a refused room code, pressing Enter in the code field tries the code again without a click
- [ ] c6 The fixes are in pull requests with green CI, awaiting the user's merge

## Where things stand

Not started.

## Next step

Run interphase:bug in the standard lane on the five defects, then pipeline setup and pipeline drive start.

## Decisions in force

- D1 hand-off: build the five fixes from the brief in the standard lane: Build all five from the brief, unattended, on the user's request "Fix all five". The user alone merges the pull requests.

## Open risks

## Settled, do not reopen

## Where the details live

- Lane: standard. Released v0.5.5 is main at 4b42b4c, and is the build the defects were seen on
- Code named by the test: lib/data/save/save_store.dart, lib/ui/screens/settings_screen.dart, lib/app/app.dart, lib/ui/chrome/caption_buttons.dart, lib/ui/screens/game_screen.dart, lib/ui/screens/together/join_room_screen.dart
