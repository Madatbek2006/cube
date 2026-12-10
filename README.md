# Cubeway: 3D Cube Arrow Puzzle

A relaxing 3D puzzle game built with Flutter on top of **tiny3d**, my own 3D engine.
Tap a cube and it flies off along its arrow, but only if the way is clear.
Spin the shape, find the free cubes and clear it down to the last one.

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Languages](https://img.shields.io/badge/EN%20·%20RU%20·%20UZ-555)

<p>
  <img src="docs/screenshots/01_level1.jpg" width="24%" alt="First level">
  <img src="docs/screenshots/02_level_map.jpg" width="24%" alt="Level map">
  <img src="docs/screenshots/04_daily.jpg" width="24%" alt="Daily puzzle">
  <img src="docs/screenshots/07_aurora_level90.jpg" width="24%" alt="Northern lights world">
</p>

## Features

- **Six worlds**: clear sky, mint morning, sunset, dusk, starry night and northern lights. Each has its own 3D sky, cube palette and music.
- **Procedural levels**: shapes grow from a single cube to pyramids, rings and tori made of hundreds of cubes. Every generated level is guaranteed to be solvable.
- **Daily puzzle** with a streak counter and an optional evening reminder, plus a seasonal winter event.
- **Progression**: stars, 16 achievements, stats and a skin collection (cube styles, arrow styles, burst effects).
- **Helpers**: undo and a hammer that smashes a blocking cube. Drag to rotate the shape, + and − to zoom.
- Offline, no timer, no way to lose. English, Russian and Uzbek.

## Tech stack

| Area | Used |
|---|---|
| UI | Flutter, custom game-style widgets (cube buttons, sheets, medals) |
| 3D | [tiny3d](#engine): camera, lighting, ambient occlusion, sky environment |
| Game logic | Level generator, chapters, progress and daily puzzle in plain Dart |
| Storage | `shared_preferences` |
| Audio | `audioplayers` |
| Localization | Flutter `gen-l10n` with ARB files |
| Tests | Level generator, chapters, ambient occlusion, render smoke test and a performance benchmark |

## Project structure

```
lib/
├── game/   # TapAwayGame, cube entities, level generator, chapters, progress, skins, sky, sfx
├── l10n/   # ARB files and generated localizations
└── ui/     # splash, home, level map, game screen, collection, dialogs
store/      # Google Play listing texts, screenshots and promo videos
```

## Engine

The game runs on **tiny3d**, a reusable 3D engine for Flutter that I am building in a separate
repository. It is connected as a path dependency (`tiny3d: path: ../tiny3d`) and is not public yet,
so this repository cannot be built on its own for now.

## License

Proprietary. All rights reserved, see [LICENSE](LICENSE).
