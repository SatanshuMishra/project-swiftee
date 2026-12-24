# Seasonal effects: winter snow

Date: 2026-12-23

## Context

The app gets a winter season: snow falls over every screen, settles on the edges of the things a screen draws, piles up along the bottom of the window, and two snow figures, a snowman and a snow-Misu dressed for tonight's era, stand on that ground. The player can gather a ball from the air, throw it at Misu or at the snow-Misu, and Misu throws one back. An approved prototype showed the look, and also its faults: settled snow drawn on a separate layer above the screen floated off its edges when a screen scrolled, moved or was resized, showed through the album cover, and drew the outline of the record across the sleeve.

The snow must never get in the way of playing and must stay cheap: the app is played for long stretches on laptops, and on Windows it has to stay smooth.

## Decision

**One switch turns every seasonal effect on and off.** Settings shows "Seasonal effects", stored as `seasonalEffects` in the save and on by default. Turning it off removes the scene at once: no snow, no figures, no timer.

**The season comes from the date.** Winter runs at full strength through December, January and the first two weeks of February, then melts away over the rest of February: fewer flakes, thinner settled snow and smaller figures, until March has none. `lib/domain/engine/season.dart` decides it and `lib/state/season_controller.dart` checks it again at midnight and whenever the app comes back to the front.

**Settled snow is drawn as part of the thing it lies on.** A widget that should carry snow wraps itself in `SnowLedge`, which paints the snow inside its own render box, so the snow scrolls, slides, scales, tilts and clips with that box and disappears with it. Nothing outside the widget keeps a copy of where its edges were, so no screen change, scroll, resize, theme change or text size change can leave snow behind. A ledge can start drawing part way along, so the snow on a record stops where the sleeve covers it. Flakes land on a ledge by the ledge's own transform, read when they land.

**Flakes come from two pools.** A pool of up to 150 natural flakes falls from the top, lands, and starts again; a separate pool of up to 240 loose pieces holds snow that was pushed, shaken or burst off something, so throwing snow around never takes flakes from the snowfall, and snow pushed off a ledge is never lost. The positions sit in typed arrays that are allocated once and drawn in one atlas call per layer; that hot path is the only place the snow mutates in place. The picture of the three flake shapes is worked out pixel by pixel in Dart and handed to the graphics engine whole. Drawing it off screen with `toImageSync` while the first letters loaded turned those letters into striped blocks on a slow graphics chip.

**The snow redraws on a Timer at 30 a second, not a Ticker.** A Ticker would redraw at every display refresh. Measured as the share of one processor core on an M4 Pro, the same drawing cost 8.9% at 30 redraws a second, 16.7% at 60 and 25.9% at 120, and the number of flakes hardly changed it. The snow steps every 33 milliseconds while it only falls, and every 16 while the player is pushing it, a ball is in the air or the window has just moved.

**The snow pauses whenever nobody can see it.** No timer runs and no frame is asked for while the app is behind another window, hidden or minimised, while a dialog is open, after five minutes without input, and whenever there is no season. It carries on from where it stopped. When the computer asks for reduced motion, the scene is one still picture with settled snow and figures: no timer, no balls and no hint from Misu.

**A slow computer gets less snow.** The host reads each frame's build and raster time. When the middle cost of 90 frames stays over 4 milliseconds for three groups in a row, the snow thins to half the flakes and redraws at 20 a second while it only falls; when it then stays over 6 milliseconds, it becomes the still picture.

## Left out

- Other seasons. A season is a value of `SeasonalEvent`; adding one means adding its dates and its look.
- Snow figures on screens other than the menu, the round summary and the rounds. Play together has the snow but no figures, and players do not see each other's snowballs.
- Separate switches for the snowfall, the figures and the snowballs.
- Proof on a real computer. The cost above was measured on a copy of the drawing, not on the finished app on a Mac, and nothing has been tried on Windows yet, including what the window plugin reports while the window is dragged by its title bar. Both are checked with the packaged app before release.
