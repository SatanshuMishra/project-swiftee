# seasonal-snow: Seasonal effects with a winter snow scene in both editions
Status: parked
Updated: 2026-12-24T07:17:35.562Z
Next ids: c6 D15 R6 S3

## Goal

Ship steady falling snow that settles, a snowman and a snow-Misu, and Misu throwing snowballs back, in the Ana and Open editions, behind one general seasonal effects switch in Settings, without slowing the app or using heavy resources.

## Done when

- [x] c1 Snow, settling, snowman, snow-Misu and Misu's throw-back work in both editions on macOS and Windows evidence: seen working on a Mac test machine and, in the Ana edition, on Windows 11 with the final build; the user merged pull request 92 knowing the Open edition was not tried on Windows (R2)
- [x] c2 One Settings switch turns every seasonal effect off and on and is remembered evidence: on a Mac test machine the switch removed and returned the snow and its value was kept in the save over a restart; test/ui/screens/settings_seasonal_test.dart passes
- [x] c3 Snow never settles where an earlier screen's edges were, pushing snow feels natural, and a shake never stops the snowfall evidence: tests in test/ui/seasonal cover screen changes, resizing and shaking, and on the Mac and Windows test machines snow followed resizes and kept falling after shakes
- [~] c4 Measured cost stays within the budget the spec sets on macOS and Windows struck: a real Mac stays under the 10% limit, but Windows was measured only on a test machine without a graphics chip, at 13% to 20%, and the user merged knowing that
- [x] c5 A pull request is open and ready for the user to merge evidence: https://github.com/SatanshuMishra/project-swiftee/pull/92 is open, not a draft

## Where things stand

The user accepted all nine interview recommendations; they are in the decisions file. Two risky parts are proven in a throwaway copy of the app: window drags on macOS deliver live positions (391 onWindowMoved events in three title-bar drags; Windows is read from the plugin's source only), and settled snow drawn as part of the record never shows through the cover and never leaves the record's edge at three window sizes, still and mid-slide. The approved plan is built on the branch feat/seasonal-snow. The pipeline drive is stopped at the user's request and stays stopped: this session finishes the run by hand. The snow now decides in one place when it reads the words on screen, and a table test in seasonal_host_test.dart walks every situation. On a Mac test machine the build keeps words clear of the snow at the smallest window and the snow flush at full size and back. The whole suite passes on the final code. Trying the build on Windows 11 found that snow could be gathered only in the left column of the menu, on Windows and macOS alike, because the scrollbar's mouse region was read as a button; 63ad618 fixes it with a test on each desktop platform. The user merged pull request 92, the work is on main, and the worktrees and local branches are removed.

## Next step

The work is done and the thread can close; the scratch copies and the com.swiftiequiz.snowtest folder are cleared if the user says so.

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
- R2 No real Windows PC has run the build. On a Windows 11 test machine without a real graphics chip the Ana edition installed over 0.5.6, kept the save, followed drags and shakes, played a round and answered thrown snow, at 13% to 20% of one core; the final build (63ad618) gathers and throws from every open part of the menu there. The Open edition is not tried on Windows. Bears on c1.
- R3 Letters can still turn into striped blocks at launch on the Mac test machine: 6 of 33 launches with snow, all in one run, and none of 33 without. The user's M4 Pro was clear in 13 of 13 launches, so the risk left is a very slow graphics chip. Bears on c1.
- R4 The slow-computer guard ends in a still picture that lasts until the app restarts, seen on the Windows test machine after about half an hour of dragging; still snow cannot be thrown. Bears on c4.
- R5 Two small Windows flaws are left as they are: the pointer stays an arrow over snow, because Flutter has no open hand on Windows, and a thin dark strip shows at the bottom left of the smallest window.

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
