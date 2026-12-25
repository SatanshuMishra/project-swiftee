# Seasonal effects: snow refinements

Date: 2026-12-24

## Context

0.6.0 shipped the winter snow described in `2026-12-23-seasonal-effects.md`: snow falling over every screen, settled snow on the edges of what a screen draws and along the bottom of the window, a snowman and a snow-Misu standing on that ground by themselves, a ball gathered from the air under a held mouse button and thrown at Misu, and seasonal effects on for everyone. Playing it showed its faults. Settled snow jumped where it should grow, because it was redrawn four times a second. A swept shelf refilled from the snow beside it with nothing falling on it. Pushing along the ground raised a spike ahead of the pointer. Falling snow fussed around the pointer and slowed the animation. Snowballs were too small to build with, the snowman stood there unasked, the snow-Misu grew sideways into place, and the snow started by itself for players who had never asked for it.

The approved prototype at the link in the spec is the reference, and its numbers are copied. The snow was not rewritten: the pausing, the slow-computer steps, the still picture for reduced motion and the 30 and 60 redraws a second all stay.

## Decision

**A landing eases in.** `SnowBank.add` holds what lands as snow on its way in, and each step lets it arrive at 1.6 a second of what is still to come, so about 80% has arrived after one second. A landing is taken only where the settled snow within four columns either side is below its resting shape, so the pile cannot grow without end. A column of settled snow is 3 pixels wide.

**Settled snow is redrawn when it changes, and only then.** Each bank counts its changes in `SnowBank.revision`, and the scene tells a bank's listeners only in a step in which that count moved. Every easing finishes: an amount still to move below 0.02 pixel moves whole or not at all, so a bank nothing lands on stops changing within 5 seconds and stops being redrawn. This replaces telling every bank four times a second, which made settled snow tick.

**Swept snow stays moved.** Snow no longer flows back into a swept place from beside it beyond a slope limit of 2.1 pixels a column on the ground and 1.5 on an edge. Only snow that lands refills it.

**The pointer pushes a low, wide pile.** On the ground the pointer cuts the snow only down to its own height and lays it over the 16 columns ahead, no column rising above 1.12 times its resting depth plus 4 pixels; 35% of what does not fit is carried into the next push and the rest flies up as loose snow. On an edge it lays the snow over the 9 columns ahead, up to 1.4 times the resting depth plus 1.5 pixels, and the rest starts at least 9 pixels below the edge so it falls away instead of landing back.

**Falling snow ignores the pointer.** The pointer push on flakes is gone from `FlakeField`. Only a held snowball draws in flakes, and only those within 150 pixels of it.

**The snowball is bigger, and it is dropped or thrown.** A press on open space holds a ball of 8 pixels at once. In the air it grows by 900 square pixels a second up to 34 pixels, about four seconds; rolled through settled snow it takes 18 a second of what it overlaps, is full in about one second and clears its path. Letting go throws it only when the fastest speed of the last 140 milliseconds is at least 320 pixels a second and the mean at least 160; the ball leaves at 75% of the mean, capped at 1100 across and 1000 up or down, under a gravity of 950, with aim help inside 20 degrees. Otherwise it drops at a fifth of the mean, at most 90 across and never upwards, under a gravity of 1500. A press shorter than 0.18 second makes nothing.

**Snowmen are built by layers.** `SnowYard` keeps up to five built things, oldest first; a sixth makes the oldest leave within 1.2 seconds. A dropped ball rests on the ground or stacks on the pile under it, biggest at the bottom, each ball above cut to between 55% and 80% of the one below. One ball is a loose snowball, two a snowman with eyes, a carrot nose, a smile, twig arms and buttons, and three a snowman that also wears Tonight's era scarf or cardigan, hand item and hat. A ball over a three-ball snowman is a hit, never a fourth layer. Three hits knock a snowman down for good and one bursts a loose snowball. Built things show on every screen with snow, at half size during a round and not in Play together, are drawn behind the screen's words and controls, and are never saved. No snowman stands by itself any more.

**The snow-Misu rises and is then dressed.** He rises whole out of the settled snow over 0.95 second on the curve Cubic(0.2, 0.9, 0.3, 1), never scaled sideways. Then his whiskers, eyes, nose and scarf go on in that order, the first 0.12 second after he stands and each next 0.09 second later; face pieces pop in over 0.26 second and the scarf drops on over 0.44 second. A snowman is dressed the same way, its first piece 0.3 second after its last ball lands. A landing ball squashes to 80% of its height and springs back within 0.36 second, keeping its width. He begins to rise 2 seconds after snow that began at once, 15 seconds after snow that began gently and 7 seconds after he is knocked down. The shade edge of his body now meets the shade edge of his head in one line. A ball dropped on him hits him as a thrown one does.

**Misu throws back somewhere new.** The ball Misu returns lands at a random place between 15% and 85% of the window's width and 14% and 65% of its height, at least 180 pixels from his last one. His one-time hint reads "Hold to roll a snowball. Drop it to build, flick it to throw." and shows once more to everyone.

**Seasonal effects are off until the player says yes.** `seasonalEffects` is false by default and the save moves to version 8 with one new setting, `seasonalAnswers`, a list of strings. The step from version 7 turns seasonal effects off for everyone, records `winter` only for players who had turned them off, and takes `winter` out of `seasonalHints`; see `docs/adr/0003-seasonal-effects-wait-for-a-yes.md`. The Season invitation, a toast card that never expires, shows on the menu and the round summary while a season runs, seasonal effects are off and the player has not answered. Clicking it, or using the Settings switch, saves `winter` for good; closing it saves this winter's key, such as `winter-2026`, and a player who closes it in two winters is not asked again. Snow turned on while the app is open comes in gently: flakes rise to their full number over 3 seconds, and after 1.2 seconds the settled snow builds to its joining share over 12 seconds. Snow already on when the app starts shows at once.

**Built things keep clear of words.** A snowball or snowman the player builds is drawn behind the screen and is cut away within 6 pixels of every word, the same gap settled snow keeps, so the words in front of it stay readable in both themes. `ClearOfWordsClipper` in `snow_layers.dart` makes the cut from the scene's word boxes, and it is in the tree only while something is built.

**The hint waits its turn.** When Misu's snowball hint falls due while another visit shows, it comes up one beat, 520 ms, after that visit ends, as his reply to a hit does, and it is saved as seen only then. Shown in the same instant the visit ended, the screen took the two changes out of order and the hint was lost.

**A toast card that can be clicked and its close button are two buttons side by side.** The close button sits beside the card's own button, at the same pixels, and no longer inside it, so the keyboard rings one of them at a time.

## Left out

- Saving snowmen between launches, snowballs resting on shelves or rows, snow in Play together, sound and any new season.
- Proof of cost on a real computer. The limits stay at 10% of one processor core more than without snow while snow falls on the menu and 20% while the player sweeps settled snow and rolls, drops and throws snowballs. Because settled snow is now redrawn whenever it changes rather than four times a second, both are measured again on the finished app, in a profile build on the owner's Mac, as the app's own processor time over 60 seconds, three times each, before the pull request is ready. 0.6.0 measured 8.9% and 16.7%.
- Reduce Motion on a Mac. Flutter's macOS engine does not pass the system's Reduce Motion setting to the app, so on a Mac the snow keeps moving with that setting on, as it does in 0.6.0. The still picture shows wherever the setting reaches the app.
