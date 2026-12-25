# snow-refinements: Refine the winter snow after 0.6.0: smoother snow, built snowmen, better snowballs and an opt-in toast
Status: parked
Updated: 2026-12-25T08:39:24.328Z
Next ids: c1 D5 R5 S1

## Goal

Make the winter snow look, work and feel the way the owner wants after 0.6.0: settled snow that regrows and grows smoothly with no spikes, falling snow that ignores the cursor, snowmen the player builds from gathered snow in the manner of the Claude desktop app's snow, a better Misu snowman entrance, larger and easier snowballs with a randomized throw-back spot, and seasonal effects off by default with a persistent toast that turns them on. The app must stay fast and light.

## Done when

## Where things stand

Grounding is done and the causes are known: settled snow is redrawn only four times a second (SnowScene.tellEvery 0.25), a swept gap refills from the piles beside it (_slump, _spill), and the floor plough stacks everything into the 21 pixels ahead with no height limit (SnowBank.brush, _lay). A clickable prototype of the proposed behaviour is built, passes its hidden-browser check and holds the owner's two refinements (a ball dropped on the snow-Misu hits him; his shade runs in one line). The owner answered the interview (yes to all, Windows testing on the real PC over Tailscale) and approved the read-back on 2026-12-24. The interphase package is handed off: 19 checks, 9 Steps in one part, a glossary update and ADR 0003. The build passed review and is on the FEATURE branch feat/snow-refinements; the run home is ~/.mitosis/project-swiftee/snow-refinements/. The drive is stopped and the work was finished by hand (D4): pull request 94 (https://github.com/SatanshuMishra/project-swiftee/pull/94) is merged into main, and the owner's checkout is fast-forwarded to that merge. Version 0.7.0 is released at the owner's request: release pull request 95 is merged, the tag v0.7.0 sits on its merge commit 2801ef5, and the release workflow published it as the latest release with both editions for macOS and Windows; the latest.json that installed copies read names 0.7.0 with a signature on each of its six platform entries. GitHub let the tag through a rule that restricts creating refs, using the owner's bypass. A live update from an installed copy was not run. All four faults the real-app test found are fixed on the branch (head 7f83f3d), each with a test that failed before and a passing retest in a macOS test machine on the Ana Edition (proof pictures in ~/VMLab/evidence/project-swiftee/snow-refinements/proof/): the Misu hint lost when it fell due during or before the greeting, the doubled focus ring on a clickable toast card, words unreadable over built snowmen, and macOS Reduce Motion never reaching the app, which the Mac runner now reads itself and passes to the app over the swiftie_quiz/system_motion channel. The independent review of the fixes found one fault, the hint asked for before the greeting, and it is fixed. The whole suite passes (1788 tests), the pull request's CI is green on that head and its description states all of this. Both editions of that head ran on the owner's Windows 11 PC at 150 percent scaling, driven by messages to the app's own window with the mouse left alone: the invitation turns the snow on and saves the answer, Misu's hint shows in each edition's wording, balls roll and stack to three layers, a ball carried onto the snow cat bursts on him and Misu objects, the app closes by itself, and snow costs about 6 percent of one processor core against 0 with it off. Throwing could not be driven there without moving the mouse. The PC holds nothing of the check any more, and the throwaway build branch is deleted on GitHub; a local branch ref check/windows-snow remains.

## Next step

The work is released as 0.7.0. The owner decides whether the stopped run's leftovers are removed (the run home and its five worktrees, about 6 GB, and the untracked docs/specs/snow-refinements files in the checkout); after that, close this thread.

## Decisions in force

- D1 hand-off: build the approved snow refinements plan as one feature pull request: Hand the package to the pipeline drive now. The run builds the nine Steps on the FEATURE branch feat/snow-refinements, reviews them, fixes confirmed blockers and opens one pull request; only the owner merges. After the build both editions are run on a Mac copy and on the owner's Windows PC and compared with the prototype before the pull request is called ready.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 finish by hand: stop the drive after the first real-app test and open the pull request directly: Stopped the drive with pipeline drive stop at about 06:30Z on 2026-12-25 and finish by hand. The failures that test found are fixed by hand on the branch. The pull request says what the hand route skipped, and lists the processor limit of check 5.19 as the owner's check.

## Open risks

- R1 The Claude app's snow was never watched in motion; the design rests on public pictures, and question Q3 asks the owner to name any difference.
- R2 The prototype's sources sit in the session scratchpad, which a reboot can clear; the artifact page holds a copy of every file.
- R3 receipts doctor calls receipts.config.json stale (written by 0.9.3, running 0.9.5, and it no longer detects the test runner behind flutter test); refreshing it rewrites a tracked file, so it waits for the owner's word.
- R4 A copy that goes back to 0.6.0 after 0.7.0 has moved its save to version 8 will not open that save: 0.6.0 refuses a newer save and points to Backups, and the update keeps a backup of the earlier save first. A real downgrade was not run.

## Settled, do not reopen

## Where the details live

- Owner's request: the message of 2026-12-24 in the session that released v0.6.0, points a to d (settled snow ticks and spikes, remove the falling-snow cursor reaction, build snowmen from gathered snow, opt-in toast)
- Earlier work: docs/decisions/2026-12-23-seasonal-effects.md and the untracked docs/specs/seasonal-snow.* package
- Snow code: lib/domain/engine/snow/, lib/state/season_controller.dart, lib/ui/seasonal/
- Misu's snow lines: lib/domain/engine/misu_lines.dart holds the wording of the one-time hint and of his replies to a hit on him or on the snow cat, and lib/state/misu_controller.dart when each shows
- Prototype: https://claude.ai/artifact/1UpD6Pb679vmNkfZsRHMn2 (artifact slug 03e22cd0-cc04-412b-97b3-52c452b48243), its sources in /private/tmp/claude-501/s/917142365395/scratchpad/snow2 and its check script /private/tmp/claude-501/s/917142365395/scratchpad/snowcheck/run.cjs
- Interview round: the message that gave the owner the prototype link holds intent lines I1 to I4 and questions Q1 to Q16, each with its recommended answer
- interphase files: docs/specs/snow-refinements.decisions.md (answers), docs/specs/snow-refinements.record.json (seams, criteria, Steps), docs/specs/snow-refinements.guard.json (tree snapshot)
- Decision note on the branch: docs/decisions/2026-12-24-snow-refinements.md holds the reasons behind the snow refinements and the hand fixes, and what was left out
- Retest material: /private/tmp/claude-501/s/917142365395/scratchpad/retest holds the real-input helper, its scripts and the pull request's fields file
- Release material: /private/tmp/claude-501/s/917142365395/scratchpad/v070-pr-fields.json holds the release pull request's fields, and https://github.com/SatanshuMishra/project-swiftee/actions/runs/51753285652 is the release run the tag started
- Windows check material: /private/tmp/claude-501/s/917142365395/scratchpad/winpc holds the driver that posts input to the app's window, the scenario files and every frame and log pulled from the PC under out/
