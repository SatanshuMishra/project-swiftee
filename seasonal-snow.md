# seasonal-snow: Seasonal effects with a winter snow scene in both editions
Status: active
Updated: 2026-12-24T00:03:02.992Z
Next ids: c6 D15 R4 S2

## Goal

Ship steady falling snow that settles, a snowman and a snow-Misu, and Misu throwing snowballs back, in the Ana and Open editions, behind one general seasonal effects switch in Settings, without slowing the app or using heavy resources.

## Done when

- [ ] c1 Snow, settling, snowman, snow-Misu and Misu's throw-back work in both editions on macOS and Windows
- [x] c2 One Settings switch turns every seasonal effect off and on and is remembered evidence: on a Mac test machine the switch removed and returned the snow and its value was kept in the save over a restart; test/ui/screens/settings_seasonal_test.dart passes
- [ ] c3 Snow never settles where an earlier screen's edges were, pushing snow feels natural, and a shake never stops the snowfall
- [ ] c4 Measured cost stays within the budget the spec sets on macOS and Windows
- [ ] c5 A pull request is open and ready for the user to merge

## Where things stand

The user accepted all nine interview recommendations; they are in the decisions file. Two risky parts are proven in a throwaway copy of the app: window drags on macOS deliver live positions (391 onWindowMoved events in three title-bar drags; Windows is read from the plugin's source only), and settled snow drawn as part of the record never shows through the cover and never leaves the record's edge at three window sizes, still and mid-slide. The approved plan is built on the branch feat/seasonal-snow. The pipeline drive is stopped at the user's request and stays stopped: this session finishes the run by hand. The snow now decides in one place when it reads the words on screen, and a table test in seasonal_host_test.dart walks every situation. On a Mac test machine the build keeps words clear of the snow at the smallest window and the snow flush at full size and back. The whole suite passes on the final commit. The independent check's six reported faults are fixed and are rows of the table test. No pull request is open yet.

## Next step

Release the Mac test machine after a last look at the final build, push the branch, then render the text from pr.json in the scratchpad folder and open the feature pull request.

## Decisions in force

- D1 hand-off: build the approved seasonal effects plan as one feature pull request: Hand the approved plan to the pipeline as one feature pull request. The run asks nothing more; processor use on a Mac and everything on Windows stay marked unproven, and only the user merges.
- D2 lead: build fail: retry: The API's output filter killed lane 11 twice while it wrote real lyrics into the edge-snow test; the Worker rules now require placeholder text, so a resumed build re-runs only lane 11.
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D5 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D6 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D7 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D8 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D9 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D10 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D11 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D12 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D13 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D14 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks

- R1 Processor use on a Mac is measured only in a test copy of the app, 8.9% of one core at rest against a limit of 10%, so the finished app needs its own measurement before release.
- R2 Nothing is tried on Windows: neither the cost nor whether the window reports its place while it is dragged. The user tries the build on a real Windows PC before releasing.
- R3 Letters turn into striped blocks in most snowy launches on the Mac test machine, clear with the effects off; no real Mac has confirmed whether it is only the test machine's graphics, so one must be checked before release. Bears on c1.

## Settled, do not reopen

- S1 Drawing all settled snow on one layer above the app, from positions measured once, failed in the prototype: snow showed over the album cover and floated where the record was not. Settled snow must be drawn as part of the thing it lies on.

## Where the details live

- Prototype page: https://claude.ai/artifact/VE1ZM5v33468YZ64m2bt1n
- Prototype sources: /private/tmp/claude-501/s/917142365395/scratchpad/winter (temporary, the page keeps a copy)
- Flutter cost test and results: ~/Documents/DevLabs/.winter-lab-keep
- Decisions and binding rules: docs/specs/seasonal-snow.decisions.md
- Spec, record and items: docs/specs/seasonal-snow.md, .record.json, .items.json
- Pictures of the approved look: docs/specs/seasonal-snow.boards/
- Run home: ~/.mitosis/project-swiftee/seasonal-snow
- Glossary and decision records, in the run home until the first pull request: GLOSSARY.md, docs/adr/0001 and 0002
- User's mix: steady snow, settles, snow-Misu and snowman, Misu throws back; no lights, no frost
