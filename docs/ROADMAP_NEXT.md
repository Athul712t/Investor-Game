# Roadmap: v1.1 to v2.0

North star: the most replayable investor-education game there is. A player should open it daily because the games are good, and leave knowing more each time. Retention comes from mastery, collection and streaks, never from tricks that cost the player money or sleep.

Status key: ✔ shipped, ○ planned.

---

## v1.1 "Fresh Paint" ✔ shipped in v1.2.0 (aesthetic only, plus two arcade flow fixes)

Spec: [DESIGN.md](DESIGN.md).

### 1.1.1 Design system (`lib/core`)
- [x] Replace colour tokens with the Bazaar Board palette. Remove violet. Freeze the old palette as `ArcadeColors` for the three existing game canvases.
- [x] Add Baloo 2 as the display face. Rebuild the text theme (display 40/32/26, title 20/17, body 16/14, label 13/11).
- [x] Rebuild `Panel`, `ChunkyButton`, `StatPill`, `FatProgress`, `Badge3D` as outlined pieces with hard shadows. Press responds on touch-down.
- [x] New pieces: `Pressable`, `Tilt3D`, `PopIn`, `CountUp`, `Coin3D`, `OutlinedText`, `PaperBackground` (dot grid).
- [x] `Sound` service and 15 synthesised effects. Mute toggle stored in preferences.
- Done when: no `Gradient` or blurred shadow remains in `lib/core`, the layout test passes at 360x640 and text scale 1.3.

### 1.1.2 Home, shell, profile
- [x] Hero: an isometric **Portfolio Town** drawn in code. One building per completed module and chapter, height grows with level, small idle animation (windows, a moving cloud, a coin above the newest building). Tilts with the finger.
- [x] Header: level medal with roll-up XP, streak flame, spinning `Coin3D` balance.
- [x] Mode tiles as three board tiles (Story, Arcade, Learn), each a different colour block with a painted icon, tilt on touch, pop-in on first paint.
- [x] Daily question as a ticket stub with a perforated edge.
- [x] Custom bottom bar: four ink-outlined tabs, the active one raised and coloured, spring between tabs.
- [x] Profile: player card with medal, stat blocks, high-score ladder, sound toggle.
- Done when: a first-time screenshot of Home has one clear hero, zero gradients, zero emoji in chrome.

### 1.1.3 Learn and quiz
- [x] Module cards as book spines or folders with a progress tab. Lesson rows as numbered stepping stones.
- [x] Lesson cards flip in 3D between front (idea) and back (example) and stack like a deck with the next card peeking.
- [x] Question pieces: option tiles press down, correct tile jumps and turns green, wrong tile shakes and turns red, both with sound.
- [x] Myth/fact card gets a rubber stamp that slams down (scale and rotation spring).
- [x] Summary: medal drop, XP roll-up, three-star rating by accuracy.

### 1.1.4 Story
- [x] Map as a board path: tiles to step along, chapter stops as raised buildings, the player token hops to the current stop.
- [x] Dialogue: flat illustrated backdrop per chapter (paper cut-out layers with parallax on tilt), comic speech bubbles with ink outline and tail.
- [x] Chapter list as a ticket strip. Reward scene: chest opens, coins arc into the balance.

### 1.1.5 Arcade flow
- [x] Non-blocking quiz chip (run never pauses).
- [x] Optional second chance on the results screen.
- [x] "What you learned this run" list on results.
- [x] Host HUD, intro, pause and results in the new style. Score in outlined display type.

Release gate: all tests green, screenshots of every screen reviewed against DESIGN.md, APK published as `v1.1.0`.

---

## v1.2 "Arcade Pack" ✔ shipped in v1.2.0 (more games, sound everywhere)

- [x] **Brick Bank** (breakout): paddle, ball, vault bricks with hit points, falling pickups, multi-ball. Boost orb every 20 bricks.
- [x] **Candle Hop** (one-tap flyer): fly a rocket through gaps between red and green candlesticks. Gap narrows with distance. Coins in the gaps.
- [x] **Coin Slash** (slicer): swipe to slice flying coins, avoid scam bombs, combo multiplier for multi-slices, three lives.
- [x] Sound and haptics wired into all six games and the host (tap, coin, powerup, crash, perfect, merge, win, lose).
- [x] Existing games: visual pass so tiles, blocks and pickups share the outlined-piece look where it fits their world.
- [x] Arcade tab: game shelf with best score, a "new" tag, and a daily featured game. (Double coins for the featured game: not built, moved to v1.3.)
- Release gate: each game has unit tests for its rules and a 600-frame smoke test, is playable one-handed, and holds 60 fps in the web build. APK `v1.2.0`.

---

## v1.2.1 "Smooth" ✔ (performance)

Report: Coin Merge slowed down from about ₹256 and nearly stopped at ₹512.

- Measured in the Dart VM: a 1,500-move soak reaching ₹512 shows flat frame cost (about 0.4 ms to record) and about 9 MB memory growth, so game logic, particles and the text cache are not the cause. Tile art cost is also flat across tiers (coins and crowns both about 6 to 7 ms on a software rasteriser), so the shape-per-tier theory was wrong.
- What those tests cannot cover is sound and haptics, which grow with every move. Fixed:
  - [x] Sound: one preloaded `AudioPool` per effect (was: re-setting the source of one low-latency player on every play), a minimum gap per effect, and no second start while the first is in flight (`lib/core/sfx.dart`).
  - [x] Haptics: shared 45 ms gap, heavy impacts always pass (`Haptics`).
  - [x] Profile > Performance graph: shows Flutter's frame graphs on a real phone, to tell a UI-thread problem from a raster-thread problem.
- Still open: confirm on a phone. Quick test with the old APK: Profile > Sound off, then play to ₹512. If smooth, it was sound. If not, send a screenshot with the performance graph on.
- Next if it persists: render each tile and the vault backdrop once into cached images, and move the runner's blur glows to sprites.

## v1.3.0 "Reel" ✔ (new mode, see [REEL_MODE.md](REEL_MODE.md))

- [x] Vertical reel of games, questions and quick reads. A card must be finished before scrolling on; no way back; the next card is hidden ("?").
- [x] Dying shows the results screen (score, best score, rewards). No dead screen, no second chance, no replay in the reel.
- [x] Every game card shows its best score next to the current score, on the intro, the HUD and the results.
- [x] Questions and reads follow the modules in order; a wrong answer comes back once; the cursor and best streak are saved.
- [x] 96 extra reads and 96 extra questions (draft, written fast, to be audited with the rest of the content).
- [x] Sound: own two-player pool per effect with no per-frame position polling (the cause found for the long-game slowdown). **Not yet confirmed on a phone.**

## v1.4.0 "Quick Games" ✔

- [x] Five games, each over in under a minute: **Pop the Lock** (45 s, 3 lives), **Sort Rush** (30 s), **Scam Whack** (30 s, 3 lives), **Green Candle** (5 rounds), **Piggy Dunk** (45 s, 3 lives). All are in the Arcade shelf and the reel.
- [x] Word decks for Sort Rush and Scam Whack in `assets/content/quick_games.json` (12 decks, 60 real and 60 scam labels; draft, audited with the rest of the content).
- [x] Profile > **Reel mode** slider with 5 stops: Games only, Mostly games, Even mix, Mostly learning, Learning only. Games only also removes quiz chips inside games; Learning only serves no games. Applies the next time the reel opens.
- Not done: a 60 second cap for the older endless games (Bull Run, Candle Hop, Sky Stack) in the reel.

## v1.6.0 "Win Every Level" ✔ (spec: [PUZZLES.md](PUZZLES.md))

Level puzzles where every level can be won: no lives, no fail state, free undo and hints, stars for neat play (hints never cost stars). Levels take about 30 to 90 seconds; difficulty rises gently and plateaus around level 30.
- [x] **Coin Sort** (pour coins until each jar is one colour), **Unblock the Vault** (slide blocks, free the gold bar), **Link the Dots** (join pairs without crossing), **Mini Sudoku** (4x4 then 6x6 with painted symbols), **Tiny Nonogram** (5x5 to 10x10), **Pair Up** (term and meaning memory match, 60 pairs).
- [x] Every generated level is solvable by construction or by a solver, tested for levels 1 to 60.
- [x] Shared level screen with Moves, Undo, Hint, Restart, a win screen with stars and rewards, a levels sheet, progress saved per puzzle.
- [x] Arcade tab gets a **Puzzles** shelf; puzzles also appear as cards in the **Reel** (the player's next level, with a quiet Skip after 2 minutes so the reel never stalls).
- Rewards: first clear of a level pays coins (6 + 2 per star) and XP; replays pay a little XP only. Puzzles count as games played for daily quests.
- Known gaps: puzzles have no Hindi or education tie-ins beyond Pair Up vocabulary; Unblock title is shortened in the header on narrow phones; the reel Skip leaves the level unsolved on purpose.

## v1.5.0 "The Loop" ✔ (spec: [V15_LOOP.md](V15_LOOP.md))

- [x] **Daily quests**: three a day (easy, medium, hard) from today's counters; claiming all three grants a silver chest.
- [x] **Chests** (wood, silver, gold) with visible odds and a 3D lid opening; rewards are coins, head-start tokens, study boosts, power-ups and a streak freeze.
- [x] **40 collectible concept cards** (24 common, 12 rare, 4 gold). Unlocked by learning: common = lesson done, rare = 6 correct answers in the lesson, gold = 15. Chest study boosts add credits.
- [x] **Streak**: freeze (60 coins, hold one), milestones at 3, 7, 14, 30 days (chests), repair after a break by answering 3 questions.
- [x] **Spaced review**: wrong answers return after 1, 3 and 7 days in a short session.
- [x] **Coin shop**: freeze, head-start x3, six town decorations drawn in Portfolio Town, four pawn colours for the Story map.
- [x] **Per-game mastery** (bronze, silver, gold with coin and chest rewards), near-miss and next-level messages on results, **2x coins on Today's pick**, head-start tokens.
- [x] **Opt-in daily reminder** at the player's usual play hour (Android local notification). **Delivery not yet confirmed on a phone.**
- Fixes from the integration pass: double-tap double-charge in the shop and streak freeze, chest reveal without a grant, second chance counted as two games, hidden tabs still animating, Learn layout at large text.
- Known gaps: the repair offer appears after the first activity of the day, not on app open; the "Fund Manager" card emoji is blank on the web build only (a font gap); 60 second cap for the older endless games in the reel is still not built.

## v1.7 "Together" ○ (social and trust)

- [ ] Google sign-in, progress moves between devices. Move to the Firebase SDKs.
- [ ] Cloud Functions validate game results and own XP and coins.
- [ ] Weekly leagues of 30 players by XP, promotion and relegation.
- [ ] Friend codes, friend leaderboard, async challenges with the same seed.
- [ ] Share cards (image) for chapter completions and bests.

## v1.8 "More to Learn" ○ (content depth)

- [ ] Story chapters 4 to 8: reading the label (costs, direct vs regular), storm season (volatility), goal quest (asset allocation), tax basics, the final portfolio.
- [ ] Five new modules: costs and loads, risk and volatility, goals and allocation, taxation basics, reading a factsheet.
- [ ] New question types: order-it, numeric slider, spot the red flag.
- [ ] Adaptive difficulty from answer history.
- [ ] Hindi, then two regional languages. Baloo 2 already covers Devanagari.
- [ ] Content admin tool and Firestore-hosted content with the bundle as fallback.
- [ ] Subject-matter and compliance review of all content. Gate for any public launch.

## v2.0 "Launch" ○

- [ ] 3D showcase game (Unity embedded or a Flame pseudo-3D upgrade), behind a device-tier flag.
- [ ] iOS build and TestFlight.
- [ ] Music, full sound design by a sound designer.
- [ ] Accessibility audit, performance budget on a low-end Android phone.
- [ ] Privacy policy, consent, age gate. Play Store and App Store submission.

---

## Guardrails for "addictive"

- No real-money purchases, no paid randomness, odds always shown.
- Session-length nudge after 30 minutes.
- Notifications are opt-in and capped at one per day.
- Every reward loop is tied to learning or skill, not to waiting.
