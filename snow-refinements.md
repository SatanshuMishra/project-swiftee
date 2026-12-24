# snow-refinements: Refine the winter snow after 0.6.0: smoother snow, built snowmen, better snowballs and an opt-in toast
Status: active
Updated: 2026-12-24T20:41:15.931Z
Next ids: c1 D1 R1 S1

## Goal

Make the winter snow look, work and feel the way the owner wants after 0.6.0: settled snow that regrows and grows smoothly with no spikes, falling snow that ignores the cursor, snowmen the player builds from gathered snow in the manner of the Claude desktop app's snow, a better Misu snowman entrance, larger and easier snowballs with a randomized throw-back spot, and seasonal effects off by default with a persistent toast that turns them on. The app must stay fast and light.

## Done when

## Where things stand

Not started.

## Next step

Run the lighthouse readiness gate, study how the snow in the Claude desktop app behaves, then invoke interphase:feature with the owner's request ending in "Interview me first."

## Decisions in force

## Open risks

## Settled, do not reopen

## Where the details live

- Owner's request: the message of 2026-12-24 in the session that released v0.6.0, points a to d (settled snow ticks and spikes, remove the falling-snow cursor reaction, build snowmen from gathered snow, opt-in toast)
- Earlier work: docs/decisions/2026-12-23-seasonal-effects.md and the untracked docs/specs/seasonal-snow.* package
- Snow code: lib/domain/engine/snow/, lib/state/season_controller.dart, lib/ui/seasonal/
