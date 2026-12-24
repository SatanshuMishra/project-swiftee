# snow-refinements: Refine the winter snow after 0.6.0: smoother snow, built snowmen, better snowballs and an opt-in toast
Status: active
Updated: 2026-12-24T21:18:50.593Z
Next ids: c1 D1 R1 S1

## Goal

Make the winter snow look, work and feel the way the owner wants after 0.6.0: settled snow that regrows and grows smoothly with no spikes, falling snow that ignores the cursor, snowmen the player builds from gathered snow in the manner of the Claude desktop app's snow, a better Misu snowman entrance, larger and easier snowballs with a randomized throw-back spot, and seasonal effects off by default with a persistent toast that turns them on. The app must stay fast and light.

## Done when

## Where things stand

Grounding is done and the causes are known: settled snow is redrawn only four times a second (SnowScene.tellEvery 0.25), a swept gap refills from the piles beside it (_slump, _spill), and the floor plough stacks everything into the 21 pixels ahead with no height limit (SnowBank.brush, _lay). A clickable prototype of the proposed behaviour is at https://claude.ai/artifact/1UpD6Pb679vmNkfZsRHMn2 (slug 03e22cd0-cc04-412b-97b3-52c452b48243), sources in /private/tmp/claude-501/s/917142365395/scratchpad/snow2, checked by /private/tmp/claude-501/s/917142365395/scratchpad/snowcheck/run.cjs. The interview round (intent plus the first frontier round, with lighthouse's Windows fact) has been sent to the owner and is waiting for answers.

## Next step

Read the owner's answers to the interview round, save each to docs/specs/snow-refinements.decisions.md and the record, save the lighthouse answer with lighthouse answer and rerun readiness, then carry interphase through its Steps design and the read-back.

## Decisions in force

## Open risks

## Settled, do not reopen

## Where the details live

- Owner's request: the message of 2026-12-24 in the session that released v0.6.0, points a to d (settled snow ticks and spikes, remove the falling-snow cursor reaction, build snowmen from gathered snow, opt-in toast)
- Earlier work: docs/decisions/2026-12-23-seasonal-effects.md and the untracked docs/specs/seasonal-snow.* package
- Snow code: lib/domain/engine/snow/, lib/state/season_controller.dart, lib/ui/seasonal/
