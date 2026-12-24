# snow-refinements: Refine the winter snow after 0.6.0: smoother snow, built snowmen, better snowballs and an opt-in toast
Status: active
Updated: 2026-12-24T22:21:12.509Z
Next ids: c1 D2 R4 S1

## Goal

Make the winter snow look, work and feel the way the owner wants after 0.6.0: settled snow that regrows and grows smoothly with no spikes, falling snow that ignores the cursor, snowmen the player builds from gathered snow in the manner of the Claude desktop app's snow, a better Misu snowman entrance, larger and easier snowballs with a randomized throw-back spot, and seasonal effects off by default with a persistent toast that turns them on. The app must stay fast and light.

## Done when

## Where things stand

Grounding is done and the causes are known: settled snow is redrawn only four times a second (SnowScene.tellEvery 0.25), a swept gap refills from the piles beside it (_slump, _spill), and the floor plough stacks everything into the 21 pixels ahead with no height limit (SnowBank.brush, _lay). A clickable prototype of the proposed behaviour is built and passes its hidden-browser check. The interview round (intent plus the first frontier round, with lighthouse's Windows fact) has been sent to the owner and is waiting for answers.

## Next step

Read the owner's answers to the interview round, save each to docs/specs/snow-refinements.decisions.md and the record, save the lighthouse answer with lighthouse answer and rerun readiness, then carry interphase through its Steps design and the read-back.

## Decisions in force

- D1 hand-off: build the approved snow refinements plan as one feature pull request: Hand the package to the pipeline drive now. The run builds the nine Steps on the FEATURE branch feat/snow-refinements, reviews them, fixes confirmed blockers and opens one pull request; only the owner merges. After the build both editions are run on a Mac copy and on the owner's Windows PC and compared with the prototype before the pull request is called ready.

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
