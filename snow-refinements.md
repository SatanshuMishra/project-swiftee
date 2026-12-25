# snow-refinements: Refine the winter snow after 0.6.0: smoother snow, built snowmen, better snowballs and an opt-in toast
Status: active
Updated: 2026-12-25T06:49:57.080Z
Next ids: c1 D5 R4 S1

## Goal

Make the winter snow look, work and feel the way the owner wants after 0.6.0: settled snow that regrows and grows smoothly with no spikes, falling snow that ignores the cursor, snowmen the player builds from gathered snow in the manner of the Claude desktop app's snow, a better Misu snowman entrance, larger and easier snowballs with a randomized throw-back spot, and seasonal effects off by default with a persistent toast that turns them on. The app must stay fast and light.

## Done when

## Where things stand

Grounding is done and the causes are known: settled snow is redrawn only four times a second (SnowScene.tellEvery 0.25), a swept gap refills from the piles beside it (_slump, _spill), and the floor plough stacks everything into the 21 pixels ahead with no height limit (SnowBank.brush, _lay). A clickable prototype of the proposed behaviour is built, passes its hidden-browser check and holds the owner's two refinements (a ball dropped on the snow-Misu hits him; his shade runs in one line). The owner answered the interview (yes to all, Windows testing on the real PC over Tailscale) and approved the read-back on 2026-12-24. The interphase package is handed off: 19 checks, 9 Steps in one part, a glossary update and ADR 0003. The build passed review and is on the FEATURE branch feat/snow-refinements; the run home is ~/.mitosis/project-swiftee/snow-refinements/. The drive is stopped and the work was finished by hand (D4): draft pull request 94 (https://github.com/SatanshuMishra/project-swiftee/pull/94) is open against main, bound to this session with Auto-fix on, with the run's assumptions as one comment. Three faults the real-app test found are fixed on the branch, each with a test that failed before and a passing retest in a macOS test machine on the Ana Edition (proof pictures in ~/VMLab/evidence/project-swiftee/snow-refinements/proof/): the Misu hint lost when it fell due during the greeting, the doubled focus ring on a clickable toast card, and words unreadable over built snowmen. The fourth, macOS Reduce Motion never reaching the app, is a gap in Flutter's macOS engine that 0.6.0 shares; it is noted in the pull request, not fixed, and a proposed task card (task_bc6d16d8, Make the app honour Reduce Motion on a Mac) waits for the owner to start it.

## Next step

When the independent review of the three fixes reports, fix only what a run shows wrong and push to feat/snow-refinements. If the owner answers Run Windows check, read pull request 94's CI once, take its Windows app, and run both editions on the owner's Windows PC over Tailscale as a temporary copy with APPDATA redirected and no mouse movement, then report. The owner checks processor use on their Mac (check 5.19), marks the draft ready and merges.

Needs: D4.

## Decisions in force

- D1 hand-off: build the approved snow refinements plan as one feature pull request: Hand the package to the pipeline drive now. The run builds the nine Steps on the FEATURE branch feat/snow-refinements, reviews them, fixes confirmed blockers and opens one pull request; only the owner merges. After the build both editions are run on a Mac copy and on the owner's Windows PC and compared with the prototype before the pull request is called ready.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 finish by hand: stop the drive after the first real-app test and open the pull request directly: Stopped the drive with pipeline drive stop at about 06:30Z on 2026-12-25 and finish by hand. Three failures are fixed in a separate worktree (the lost Misu hint, the doubled focus ring on a clickable toast card, words unreadable over built snowmen); the fourth (macOS Reduce Motion) is a gap in Flutter's macOS engine that 0.6.0 has too and goes in the pull request as a note. The pull request says what the hand route skipped, and lists the processor limit of check 5.19 as the owner's check.

## Open risks

- R1 The Claude app's snow was never watched in motion; the design rests on public pictures, and question Q3 asks the owner to name any difference.
- R2 The prototype's sources sit in the session scratchpad, which a reboot can clear; the artifact page holds a copy of every file.
- R3 receipts doctor calls receipts.config.json stale (written by 0.9.3, running 0.9.5, and it no longer detects the test runner behind flutter test); refreshing it rewrites a tracked file, so it waits for the owner's word.

## Settled, do not reopen

## Where the details live

- Owner's request: the message of 2026-12-24 in the session that released v0.6.0, points a to d (settled snow ticks and spikes, remove the falling-snow cursor reaction, build snowmen from gathered snow, opt-in toast)
- Earlier work: docs/decisions/2026-12-23-seasonal-effects.md and the untracked docs/specs/seasonal-snow.* package
- Snow code: lib/domain/engine/snow/, lib/state/season_controller.dart, lib/ui/seasonal/
- Prototype: https://claude.ai/artifact/1UpD6Pb679vmNkfZsRHMn2 (artifact slug 03e22cd0-cc04-412b-97b3-52c452b48243), its sources in /private/tmp/claude-501/s/917142365395/scratchpad/snow2 and its check script /private/tmp/claude-501/s/917142365395/scratchpad/snowcheck/run.cjs
- Interview round: the message that gave the owner the prototype link holds intent lines I1 to I4 and questions Q1 to Q16, each with its recommended answer
- interphase files: docs/specs/snow-refinements.decisions.md (answers), docs/specs/snow-refinements.record.json (seams, criteria, Steps), docs/specs/snow-refinements.guard.json (tree snapshot)
