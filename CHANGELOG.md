# Changelog

All notable changes to Swiftie Quiz are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/), and this project adheres to
[Semantic Versioning](https://semver.org/).

## [0.7.0] - 2026-12-25

### Added
- Build your own snowmen. Press and hold on an empty spot to roll a snowball, through the snow on the ground or out of the flakes falling past, then let go to set it down. One ball on another makes a snowman with a face and twig arms, and a third dresses it for tonight's era. Up to five can stand at once.
- An invitation to winter. The first time you open the app after this update, a card in the corner of the menu offers to turn on the snow. It stays until you click it or close it.

### Changed
- The snow now waits to be asked. After this update it is off until you click the invitation or turn on Seasonal effects in Settings. If you had already turned it off, you are not asked again.
- Settled snow grows and fills back in smoothly rather than in jumps. Snow you sweep off a shelf stays swept until more lands on it, and sweeping along the bottom of the window pushes a low drift ahead of your cursor where a spike used to shoot up.
- Falling snow no longer swirls around your cursor. Only snow that has settled moves when you brush it.
- Snowballs grow to snowman size the longer you hold, and a quick flick is enough to throw one. Misu throws his back to a different spot each time.
- No snowman stands in the snow when the app opens; the ones you see are the ones you built. The snow Misu rises out of the drift whole and then gets his whiskers, face and scarf one piece at a time, and a snowball dropped on him hits him.

### Fixed
- On macOS, the snow kept moving with Reduce Motion switched on. It now shows as a still picture, and the app's other animations stop too.

## [0.6.0] - 2026-12-24

### Added
- Winter has arrived. Snow falls through the app, settles on the menu, the record and the answers, and piles up along the bottom of the window, where a snowman and a snow Misu dressed for tonight's era stand in it. Brush the snow with your cursor or shake the window to send it flying.
- Snowballs. Press and hold on snow or an empty spot to pack one, then flick it. Hit Misu and he throws one back, but never while a question is waiting for your answer.
- Seasonal effects, a new switch in Settings, turns the snow and any later festive touches on or off. Left on, winter stays until the middle of February and then melts away by March.

### Changed
- The app is now built with Flutter 3.50, the newest version of the toolkit behind it.

### Fixed
- On macOS, letters could turn into striped blocks when a screen opened while the graphics chip was busy. They now stay readable.

## [0.5.6] - 2026-12-23

### Fixed
- Resetting your progress now keeps a backup first, so Restore, under Backups in Settings, can bring your record shelf and stats back. If the backup can't be saved, nothing is reset and the app says why.
- On macOS and Windows, screen readers can read Settings as soon as it opens.
- Screen readers can find and use the update button in the title bar and, on Windows, the Minimise, Maximise and Close buttons.
- A song from a single, an EP or a live album no longer shows that release's track number beside the name of a different album. "Anti-Hero" from its single, for example, now reads Midnights instead of Midnights · track 1.
- On Join a room, when a code is not accepted you can press Enter to try it again or type a new one, without clicking the field first.

## [0.5.5] - 2026-10-10

### Added
- The Ana edition now comes to macOS as its own app, Project Swiftie Ana, which installs beside Project Swiftie and updates to the next Ana build instead of turning into the Open edition. The two apps share one save, so keep only one of them open at a time.

## [0.5.4] - 2026-10-08

### Changed
- Once a Play together server link is saved, Settings shows it as stars and locks the field, so the link can't be read, copied or changed by accident. Clear, inside the field, removes it and lets you paste a new one, and the line under it still says whether the server is connected.
- In the Ana edition, the about line in Settings now reads "Made for Ana by Satanshu with ♥️ and lots of ☕".

### Fixed
- At large text sizes, the era name on the menu's Tonight's era card keeps its words whole instead of breaking mid-word.

## [0.5.3] - 2026-10-08

### Added
- Misu has more to say. Every moment he speaks has four versions in his own voice, so a streak, a missed answer or a finished round no longer gets the same remark every time, and his greeting changes from day to day.
- Leave the app alone for five minutes and Misu drops in once to say something about it. He stays quiet when his visits are off or a Play together game is running.

### Changed
- Misu stays on screen for 8 seconds instead of about 4, and the time only counts while you are using the app. If you switch to another app, step away or have a dialog open, his line waits and gets the full 8 seconds when you come back.

### Fixed
- At large text sizes, Misu's speech bubble keeps a long nickname whole instead of breaking it mid-word.
- The Misu visits setting now calls Misu "he".

## [0.5.2] - 2026-10-07

### Added
- Album covers ship with the app, so every era and release in the song list shows its cover at once, even offline. Covers for releases newer than the app still download, and a download that fails once is tried again.
- Save album covers, under Storage in Settings, keeps downloaded covers on this computer so they show offline next time. It is off by default, and turning it off removes them.
- In Classic and Quick draw rooms, the Play together host chooses which versions play, with the same choices as Set up, and the room shows that choice beside its other settings.

### Changed
- In Set up, sound games now choose Versions (Studio, Live, and Acoustic & remixes) and Re-recorded songs (Taylor's Version, Original or Both), each showing how many songs it will play. A choice with nothing to play in your pick is dimmed and says why. These replace the version cards from 0.5.0.
- A Play together game ends with one Next button that takes each player back to the room, where they can stay for the next game or leave. It replaces Back to menu and Play again.

### Fixed
- A relisten that cannot play no longer counts as heard, so the next listen does not jump to a longer clip the player never heard, and the song is not swapped mid-round.
- At large text sizes, up to the 225 percent Windows allows, headings, song reveals, setup tiles, record names and grids keep their words whole instead of breaking mid-word, and Play together standings fit their rows.
- The Play together server link in Settings fills its row, so long links are no longer cut short.

## [0.5.1] - 2026-10-07

### Fixed
- On Windows, lyrics games load again, and album covers show instead of blank placeholders. Windows had not yet trusted the certificates that the lyrics service and Deezer's cover images use, so the app now brings the trusted certificates it needs.
- When lyrics cannot be reached, the game says so and offers Try again, instead of saying there are not enough songs with lyrics.
- A lyrics game keeps looking for songs with lyrics instead of giving up after the first eight.
- A song whose clip will not load is swapped for another instead of ending the game, and a lookup that fails once is tried again. The game stops only after four songs in a row fail to load.
- A Play together host starting a lyrics game gives up after 30 seconds instead of keeping everyone waiting.
- At large text sizes, the update window and the confirmation dialogs fit on screen, and their buttons stay within reach.

## [0.5.0] - 2026-10-07

### Added
- Play together. Host a room, share its 4-letter code, and up to 8 players hear the same songs at the same time, each under the nickname they already use and a blob avatar drawn fresh every time they join.
- The host picks Classic, Quick draw or Lyrics or Lie, the number of rounds and the difficulty, and either shuffles everything or picks eras and releases. The host can change any of it from the lobby while the room stays open.
- Play together needs a server link. Whoever runs your server shares one, and you paste it under Play together in Settings. Until then the menu row stays off and says where to add it.
- Games played together are one-off: nothing from a room is saved, and they do not count towards your record shelf or stats.
- In Set up, choose which recordings play with cards you can combine: Taylor's Version, Originals, Live takes, and Acoustic and other takes. They replace the single choice between every version, Taylor's Versions only and no live takes.

### Changed
- New albums, singles and editions sort into the right era and version on their own, so a new release lands in place without waiting for an app update. The app looks for new releases whenever it checks for updates.

### Fixed
- The first round of a sound game now waits behind the loader like every other round, so its answers can no longer be picked before the song plays, and no round's timer starts before its song is ready.
- Update notes show as headings and bullet points instead of raw formatting symbols.
- Songs with an unusual label in brackets, such as Mary's Song (Oh My My My), are no longer filed as alternate takes.

## [0.4.1] - 2026-10-06

### Updating from v0.4.0
- On Windows, if an earlier update stopped with "Failed to kill Project Swiftie", try it again. This version's installer gets past the stuck copy, and restarting Windows afterwards frees the memory it held.

### Fixed
- On Windows, closing the app or installing an update after a song has played no longer leaves the app stuck in the background. A stuck copy could not be closed, kept its files locked and stopped the next update until Windows restarted.
- On Windows, an update now installs even when an older copy is stuck, and an update that cannot finish leaves the installed version as it was.
- The window opens inside the usable part of the screen, so on smaller screens, such as a 1366 by 768 laptop, its bottom no longer sits under the Windows taskbar.

### Changed
- The error screen matches the new design, and artwork the old design used is gone, so the app is a little smaller.

## [0.4.0] - 2026-10-06

### Updating from v0.3.0
- Swiftie Quiz is now Project Swiftie. The updater installs it in place like any other update, and your progress, records and settings carry over.
- On a Mac, the app becomes the Open edition. If you never set a nickname, it asks for one once. On Windows, the app stays the edition it is.

### Added
- **A new look.** Every screen is redesigned, with a title bar that blends into the app on macOS and Windows, a vinyl game screen, a round summary and new app icons.
- **Two editions.** The Ana edition is made for Ana. The Open edition is for everyone else and asks for your nickname on first launch.
- **The record shelf.** Unlocked achievements sit on a shelf of records, in place of the cat gallery.
- **Misu.** A cat who drops by now and then.
- **Quick rounds.** Tonight's era plays as a round of ten that ends in a round summary.
- **Every Taylor-led recording.** Shuffle and the era tiles draw from every Taylor-led recording, re-recordings, live and acoustic versions included. The song list ships with the app, so it loads at once.
- **Pick your releases.** Beside the era tiles, pick any album, EP or single, filter by kind, and search by release or song title.
- **Choose which versions play.** Sound games can play every version, Taylor's Versions only, or no live takes.

### Changed
- **Songs and lyrics repeat less.** A song does not come back within ten rounds, even across games, and every version of a song gets its turn. Lyrics games show every song before repeating one, and avoid lines you have already seen.

### Fixed
- **Lyrics games no longer replay their first song** when more lyrics load mid-game.
- Songs without a preview are skipped, and the next song's link is fetched early.
- A retried round keeps its round number.
- Song names drop the Taylor's Version and vault labels, and a reveal names any other version.
- Lyrics or Lie never takes a fake line from the song being asked.
- Windows icons refresh after every install and update.

## [0.3.0] - 2026-10-05

### Updating from v0.2.x
- The in-app updater offers this version like any other update. It installs it in place and reopens the app, and your progress, achievements and settings carry over.
- This version needs macOS 12 or later. On macOS 11, v0.2.4 does not offer it. Earlier versions do, so on macOS 11 decline it, or update to v0.2.4 first.

### Changed
- **Rebuilt in Flutter.** The screens, rules and save file are the same. On a Mac, the app now needs macOS 12 or later.
- **A redrawn cat.** The cat icon and the loading cat have a new design.

### Fixed
- **Every album loads.** The album list now follows Deezer's pages, so albums after the first hundred appear.
- **Song previews keep working in long sessions.** A preview link is refreshed when it expires, instead of failing after about 15 minutes.
- **Lyric lookups are gentler on LRCLIB.** They identify the app and wait when LRCLIB asks it to slow down.

## [0.2.4] - 2026-10-05

### Changed
- **Macs on macOS 11 stay on this version.** The next version of Swiftie Quiz needs macOS 12 or later. On macOS 11 the app no longer offers that update, so it cannot install a version that would not open. Updating to macOS 12 or later brings the update back. Windows, and Macs on macOS 12 or later, update as usual.

## [0.2.3] - 2026-10-05

### Updating from v0.2.2 or v0.2.1
- If this window keeps resetting before the download finishes, open Settings, untick "Automatically check for updates", click "Check now", then click the update badge, Download, and Install & Restart. You can turn automatic checks back on afterwards.
- On macOS, quit and reopen the app once after installing this update. From this version on, it restarts by itself.
- The save format is unchanged, so your progress, achievements and settings carry over.

### Fixed
- **Update checks no longer repeat every few seconds.** The app checks once at launch and then every six hours, as intended. Before, each check started the next one, so the update window kept resetting and a download could be lost before you installed it.
- **Install & Restart now restarts the app on macOS.** The update was installed, but the old version kept running until you quit. The app now reopens on the new version by itself.
- **Progress is no longer undone by an update check.** An achievement, score or setting changed while a check was in progress could be reverted when the check finished.
- **A downloaded update stays ready to install.** A later update check no longer replaces an update you have already downloaded, and cancelling a download no longer leaves a "Restart to install" badge behind.
- **Retry after a failed update check checks again.** Before, it tried to install an update that had never been found and failed with "No update to install".

## [0.2.2] - 2026-10-04

### Fixed
- **Lyrics mode loading.** The 30-second loading timeout is now cleared as
  soon as lyrics finish loading, instead of staying pending in the
  background, and the first round can no longer be scheduled after you
  leave the screen.
- **Timer and loading transitions.** The round timer and the loading
  screen now update in the same frame as the change that drives them,
  instead of briefly showing the previous value.

### Changed
- **Updated foundations.** The app now runs on React 19.3, Tauri 2.12,
  Vite 8, Motion 14 and the Rust 2024 edition, with network requests on
  reqwest 0.13. Gameplay is unchanged.
- **Checked before shipping.** Every release now runs the full test suite
  on macOS, Windows and Linux before it is built, and its update file is
  verified to list both macOS and Windows before it can be published.

### Migrating from v0.2.1
- Installed copies update through the in-app updater as usual. The save
  format is unchanged, so your progress, achievements and settings carry
  over as they are.

## [0.2.1] - 2026-05-02

### Fixed
- **macOS first-install path.** The Tauri bundler now ad-hoc signs the
  bundle (`Contents/_CodeSignature/CodeResources` is generated alongside
  the linker-signed binary) so that Gatekeeper categorizes the app as
  "from an unidentified developer" rather than "damaged." The "Open
  Anyway" button in System Settings → Privacy & Security is now
  reachable on the first install. v0.2.0 erroneously shipped with a
  malformed signature that triggered the "is damaged" message and hid
  the Open Anyway path. (Apple Developer ID and notarization remain
  deferred — adopting them would eliminate the "Open Anyway" step
  entirely; tracked as future work.)

### Changed
- `INSTALL.md` macOS walkthrough refreshed to reflect ad-hoc signing
  and use macOS-version-agnostic dialog wording (Sequoia and Tahoe
  show different text for the same Gatekeeper class).

### Migrating from v0.2.0
- Existing v0.2.0 installs that already worked around the issue
  locally (via `xattr -cr` + `codesign --force --deep --sign -`)
  auto-upgrade silently via the in-app updater. The updater downloads
  the new bundle from inside the running app, which doesn't apply the
  `com.apple.quarantine` xattr, so subsequent updates do not re-trigger
  Gatekeeper at all.

## [0.2.0] - 2026-05-01

### Added
- **Auto-update support.** The app now checks GitHub Releases for new versions
  on launch and every 6 hours while running. When a newer version is available,
  a small badge appears in the corner of the window. Click it to read the
  release notes and choose to download and install — no silent downloads.
- **Save-file backups.** The app keeps the three most recent automatic backups
  of your save file. You can review and restore them from Settings → Backups.
- **Settings → Updates section.** Lets you toggle automatic update checks,
  trigger a check manually, and see when the last check ran.
- **Update verification.** Every downloaded update is cryptographically
  verified against an embedded minisign public key before installation.
  Updates that fail verification are rejected.

### Changed
- Save-file schema bumped from v2 → v3 to add the updater preferences slice
  (auto-check toggle, last-checked timestamp, skipped versions, remind-later
  cooldown). Migration is automatic and your achievements / stats / settings
  are preserved. A timestamped backup is created before any migration runs.

### System requirements
- macOS 11.0 (Big Sur) or later, Apple Silicon (M1+)
- Windows 10 build 1809 or later, x86_64

### Migrating from v0.1.0
You can install v0.2.0 over the top of an existing v0.1.0 install — your save
data is stored outside the install directory and will be preserved
automatically. See [docs/INSTALL.md](docs/INSTALL.md) for first-install
warnings and click-through walkthroughs.

## [0.1.0] - prior

Initial manual distribution. (No public changelog was kept.)
