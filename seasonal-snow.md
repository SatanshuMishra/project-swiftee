# seasonal-snow: Seasonal effects with a winter snow scene in both editions
Status: active
Updated: 2026-12-23T07:29:05.377Z
Next ids: c6 D1 R1 S2

## Goal

Ship steady falling snow that settles, a snowman and a snow-Misu, and Misu throwing snowballs back, in the Ana and Open editions, behind one general seasonal effects switch in Settings, without slowing the app or using heavy resources.

## Done when

- [ ] c1 Snow, settling, snowman, snow-Misu and Misu's throw-back work in both editions on macOS and Windows
- [ ] c2 One Settings switch turns every seasonal effect off and on and is remembered
- [ ] c3 Snow never settles where an earlier screen's edges were, pushing snow feels natural, and a shake never stops the snowfall
- [ ] c4 Measured cost stays within the budget the spec sets on macOS and Windows
- [ ] c5 A pull request is open and ready for the user to merge

## Where things stand

The user accepted all nine interview recommendations; they are in the decisions file. Two risky parts are proven in a throwaway copy of the app: window drags on macOS deliver live positions (391 onWindowMoved events in three title-bar drags; Windows is read from the plugin's source only), and settled snow drawn as part of the record never shows through the cover and never leaves the record's edge at three window sizes, still and mid-slide. The record's seams, criteria and Steps are being written. No product code is written.

## Next step

Write the seams, criteria and Steps into docs/specs/seasonal-snow.record.json, run interphase's record checks, and hold the one read-back with the user.

## Decisions in force

## Open risks

## Settled, do not reopen

- S1 Drawing all settled snow on one layer above the app, from positions measured once, failed in the prototype: snow showed over the album cover and floated where the record was not. Settled snow must be drawn as part of the thing it lies on.

## Where the details live

- Prototype page: https://claude.ai/artifact/VE1ZM5v33468YZ64m2bt1n
- Prototype sources: /private/tmp/claude-501/s/917142365395/scratchpad/winter (temporary, the page keeps a copy)
- Flutter cost test and results: ~/Documents/DevLabs/.winter-lab-keep
- Decisions and binding rules: docs/specs/seasonal-snow.decisions.md
- User's mix: steady snow, settles, snow-Misu and snowman, Misu throws back; no lights, no frost
