# seasonal-snow: Seasonal effects with a winter snow scene in both editions
Status: active
Updated: 2026-12-23T07:20:47.510Z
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

Interview: nine questions are with the user and unanswered. The user has added binding snow-quality rules, already in the decisions file. Nothing is built.

## Next step

Record the user's answers to the nine-question round in docs/specs/seasonal-snow.decisions.md, then prove window-move events during a real drag in a VMLab macOS and Windows machine (onWindowMoved on macOS, onWindowMove on Windows), design the Steps and hold the read-back.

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
