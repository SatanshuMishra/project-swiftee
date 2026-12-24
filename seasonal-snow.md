# seasonal-snow: Seasonal effects with a winter snow scene in both editions
Status: parked
Updated: 2026-12-24T01:05:12.773Z
Next ids: c6 D15 R4 S3

## Goal

Ship steady falling snow that settles, a snowman and a snow-Misu, and Misu throwing snowballs back, in the Ana and Open editions, behind one general seasonal effects switch in Settings, without slowing the app or using heavy resources.

## Done when

- [ ] c1 Snow, settling, snowman, snow-Misu and Misu's throw-back work in both editions on macOS and Windows
- [x] c2 One Settings switch turns every seasonal effect off and on and is remembered evidence: on a Mac test machine the switch removed and returned the snow and its value was kept in the save over a restart; test/ui/screens/settings_seasonal_test.dart passes
- [ ] c3 Snow never settles where an earlier screen's edges were, pushing snow feels natural, and a shake never stops the snowfall
- [ ] c4 Measured cost stays within the budget the spec sets on macOS and Windows
- [x] c5 A pull request is open and ready for the user to merge evidence: https://github.com/SatanshuMishra/project-swiftee/pull/92 is open, not a draft

## Where things stand

The user accepted all nine interview recommendations; they are in the decisions file. Two risky parts are proven in a throwaway copy of the app: window drags on macOS deliver live positions (391 onWindowMoved events in three title-bar drags; Windows is read from the plugin's source only), and settled snow drawn as part of the record never shows through the cover and never leaves the record's edge at three window sizes, still and mid-slide. The approved plan is built on the branch feat/seasonal-snow. The pipeline drive is stopped at the user's request and stays stopped: this session finishes the run by hand. The snow now decides in one place when it reads the words on screen, and a table test in seasonal_host_test.dart walks every situation. On a Mac test machine the build keeps words clear of the snow at the smallest window and the snow flush at full size and back. The whole suite passes on the final code. The pull request waits for the user, who checks a Windows PC before releasing.

## Next step

Wait for the user to try the build on a Windows PC and merge pull request 92; once it is merged, fast-forward main and clean up the worktree, the scratch copies and the leftover com.swiftiequiz.snowtest folder.

Needs: R1, R2, R3.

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

- R1 On the user's M4 Pro the finished app uses 5% of one core with snow falling on the menu just after launch and 8.4% to 8.9% after some minutes, against a limit of 10%, and about 160 MB more memory. Playing with the snow and the hidden app are not measured. Bears on c4.
- R2 Nothing is tried on Windows: neither the cost nor whether the window reports its place while it is dragged. The user tries the build on a real Windows PC before releasing.
- R3 Letters can still turn into striped blocks at launch on the Mac test machine: 6 of 33 launches with snow, all in one run, and none of 33 without. The user's M4 Pro was clear in 13 of 13 launches, so the risk left is a very slow graphics chip. Bears on c1.

## Settled, do not reopen

- S1 Drawing all settled snow on one layer above the app, from positions measured once, failed in the prototype: snow showed over the album cover and floated where the record was not. Settled snow must be drawn as part of the thing it lies on.
- S2 Drawing the flake picture off screen with toImageSync while the first letters load scrambled the letters in every launch of a side-by-side count; the pixels are worked out in Dart and uploaded whole instead.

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
