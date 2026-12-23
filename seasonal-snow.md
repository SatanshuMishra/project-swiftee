# seasonal-snow: Seasonal effects with a winter snow scene in both editions
Status: active
Updated: 2026-12-23T07:45:51.574Z
Next ids: c6 D2 R1 S2

## Goal

Ship steady falling snow that settles, a snowman and a snow-Misu, and Misu throwing snowballs back, in the Ana and Open editions, behind one general seasonal effects switch in Settings, without slowing the app or using heavy resources.

## Done when

- [ ] c1 Snow, settling, snowman, snow-Misu and Misu's throw-back work in both editions on macOS and Windows
- [ ] c2 One Settings switch turns every seasonal effect off and on and is remembered
- [ ] c3 Snow never settles where an earlier screen's edges were, pushing snow feels natural, and a shake never stops the snowfall
- [ ] c4 Measured cost stays within the budget the spec sets on macOS and Windows
- [ ] c5 A pull request is open and ready for the user to merge

## Where things stand

The user accepted all nine interview recommendations; they are in the decisions file. Two risky parts are proven in a throwaway copy of the app: window drags on macOS deliver live positions (391 onWindowMoved events in three title-bar drags; Windows is read from the plugin's source only), and settled snow drawn as part of the record never shows through the cover and never leaves the record's edge at three window sizes, still and mid-slide. The user approved the read-back; the spec, 25 criteria and 16 Steps are written and pass interphase's checks, and one spec reviewer is reading them. No product code is written.

## Next step

Fix what the spec reviewer reports in the record's build scripts, rerun interphase's checks, verify the guard, set the record to handed-off, then run pipeline setup with the facts file and start the drive.

## Decisions in force

- D1 hand-off: build the approved seasonal effects plan as one feature pull request: Hand the approved plan to the pipeline as one feature pull request. The run asks nothing more; processor use on a Mac and everything on Windows stay marked unproven, and only the user merges.

## Open risks

## Settled, do not reopen

- S1 Drawing all settled snow on one layer above the app, from positions measured once, failed in the prototype: snow showed over the album cover and floated where the record was not. Settled snow must be drawn as part of the thing it lies on.

## Where the details live

- Prototype page: https://claude.ai/artifact/VE1ZM5v33468YZ64m2bt1n
- Prototype sources: /private/tmp/claude-501/s/917142365395/scratchpad/winter (temporary, the page keeps a copy)
- Flutter cost test and results: ~/Documents/DevLabs/.winter-lab-keep
- Decisions and binding rules: docs/specs/seasonal-snow.decisions.md
- Spec, record and items: docs/specs/seasonal-snow.md, .record.json, .items.json
- Pictures of the approved look: docs/specs/seasonal-snow.boards/
- Scripts that write the record, tasks and spec: /private/tmp/claude-501/s/917142365395/scratchpad/record (build.py, tasks.py, unaffected.py, spec.py)
- Run home with the facts file: ~/.mitosis/project-swiftee/seasonal-snow
- Glossary of the app's terms: GLOSSARY.md
- User's mix: steady snow, settles, snow-Misu and snowman, Misu throws back; no lights, no frost
