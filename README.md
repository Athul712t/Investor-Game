<p align="center"><img src="docs/icon.png" width="96" alt="Investor Game icon"></p>

# Investor Game

Learn how mutual funds work by playing. Three modes share one profile, one economy and one question bank:

| Mode | What it is |
|---|---|
| **Story** | "From Pocket Money to Portfolio": three chapters of dialogue, lessons, games and decisions |
| **Arcade** | Eleven games: Bull Run, Sky Stack, Coin Merge, Brick Bank, Candle Hop, Coin Slash, Pop the Lock, Sort Rush, Scam Whack, Green Candle, Piggy Dunk. A quiz chip offers a power-up without pausing the run; a second chance after a crash is optional |
| **Puzzles** | Six level puzzles you win every time (Coin Sort, Unblock the Vault, Link the Dots, Mini Sudoku, Tiny Nonogram, Pair Up): free undo and hints, stars for neat play, also in the reel |
| **Loop** | Daily quests, chests, a 40-card concept album, streak freeze and repair, spaced review, a coin shop and game mastery medals |
| **Learn** | Pure education: 3 modules, 12 lessons, 60 questions in five formats |

<p>
<img src="docs/screens/home.png" width="160" alt="Home with Portfolio Town">
<img src="docs/screens/story.png" width="160" alt="Story board map">
<img src="docs/screens/learn.png" width="160" alt="Learn tab">
<img src="docs/screens/lesson.png" width="160" alt="Lesson card deck">
<img src="docs/screens/arcade.png" width="160" alt="Arcade shelf">
</p>
<p>
<img src="docs/screens/runner.png" width="160" alt="Bull Run">
<img src="docs/screens/merge.png" width="160" alt="Coin Merge">
<img src="docs/screens/breaker.png" width="160" alt="Brick Bank">
<img src="docs/screens/slice.png" width="160" alt="Coin Slash">
<img src="docs/screens/quizchip.png" width="160" alt="Quiz chip during a run">
</p>

## Try it

Android: download the APK from the latest [release](../../releases) and install it (allow installs from your browser when asked). Releases are signed with a debug key, for testing only.

From source:

```bash
flutter pub get
flutter test
flutter run            # or: flutter run -d chrome
```

## How it is built

Flutter, Flame (games), Riverpod (state), go_router (navigation). Every visual is drawn in code and every sound is synthesised by `tool/gen_sfx.py`. The look is specified in [docs/DESIGN.md](docs/DESIGN.md).

```
lib/
  core/        theme tokens, shared widgets, profile store, content repo, cloud backup, router
  domain/      plain data types (questions, lessons, game config and result)
  features/
    home_hub/  shell, home, daily question
    content/   Learn tab, lesson player, QuestionView (mcq, true/false, myth/fact, match, scenario)
    games/     _shared (ArcadeGame base, GameRun, registry), runner, stack, merge, breaker, flap, slice, lock, sort, whack, candle, dunk
    story/     chapter map, chapter steps, dialogue, reward
    profile/
assets/content/  modules.json (lessons and questions), story.json (chapters)
```

- **Adding a game:** extend `ArcadeGame`, add one entry to `games_registry.dart`. The host supplies the HUD, pause, boost questions, revive and results.
- **Adding content:** edit `assets/content/modules.json`. `test/widget_test.dart` validates every question.
- **Player data** is stored on the device. When online, the app signs in anonymously to Firebase and backs the profile up to Firestore (`users/{uid}`), using REST calls in `lib/core/cloud.dart`.

## Releases

Pushing a branch named `release/vX.Y.Z` builds the APK and publishes a GitHub Release with that tag.

## Known limits

- The finance content is a draft. It needs review by a subject-matter expert and a compliance reviewer before any public launch.
- Rewards are computed on the device, so scores are not cheat-proof. Server-side validation needs Cloud Functions.
- Anonymous accounts only: progress does not move between devices yet.
- Not yet built: iOS release, music, Hindi and other languages.

Plans: [next versions](docs/ROADMAP_NEXT.md), [design spec](docs/DESIGN.md), [original roadmap](docs/ROADMAP.md).

*For education only. Not investment advice. Mutual fund investments are subject to market risks.*
