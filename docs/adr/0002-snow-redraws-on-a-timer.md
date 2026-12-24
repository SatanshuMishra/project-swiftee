# Falling snow redraws on a timer, 30 times a second

In a copy of this app on an M4 Pro, 80 flakes used 8.9% of one processor core at 30 redraws a second, 16.7% at 60 and 25.9% at 120, while 260 flakes at 60 used about the same as 80. The number of redraws decides the cost and the number of flakes hardly does, so the snow runs on its own timer, 30 times a second and 60 while a player plays with it, and not on Flutter's Ticker, which follows the screen and reaches 120 on this Mac.

## Consequences

- Fewer flakes do not make the snow cheaper; fewer redraws or a still picture do.
- The timer has to be stopped by hand whenever nobody can see the snow.
