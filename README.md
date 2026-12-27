# Badminton

A fast side-view badminton game built with Flutter and Flame. It needs Flutter 3.47.5 (Dart 3.13.4).

```bash
~/fvm/versions/3.47.5/bin/flutter run --release
```

## Modes

- **World tour**: twelve opponents, each harder than the last, with up to three stars per match
- **Quick match**: choose both characters, the level, points and arena
- **Endless rally**: three lives, and the coach keeps improving
- **Two players**: two Android phones on the same Wi-Fi, a hotspot or Bluetooth. Tap the microphone to talk to each other; it starts off. Over the internet, meet anyone or send a friend a room code (without voice). This needs a server, see below
- **Pro tour**: nine events in the style of the professional season, from Challenge to Super 1000 and the finals. A seeded draw of 32, straight knockout, best of three games. Results earn world ranking points, which open the bigger events
- **Your own tournament**: 8, 16 or 32 players in groups of four, then knockout rounds (round of 16, quarterfinal, semifinal, final). Computer players fill the empty places. The champion wins a trophy and prize money. Matches between two people can use one phone or two
- **History**: every finished tournament, and how many each player has won

Every tournament stays in one arena, chosen just before it starts. The village and the tea garden are open from the start. The pine forest, waterfall and snowy peaks are unlocked with coins.

Settings has a graphics quality: Auto, Low, Medium, High or Ultra. Auto is the default. It chooses from the phone's memory, graphics chip and performance class (`lib/core/phone_power.dart`), and goes one level down for good after a match that was not smooth. Choosing Auto again starts afresh. `lib/core/graphics_quality.dart` says what each level draws.

Matches have spoken English commentary with captions. It can be turned off in Settings.

Play as any of the twelve characters, or create your own with a name, gender, hair, skin and kit. The pencil edits any character, and built-in ones can be reset.

The four shot buttons depend on where the shuttle is met: Clear becomes a lift from low down, Drop becomes a net shot near the net or a block against a smash, and Smash becomes a drive when the shuttle is too low. Long rallies tire players out (the blue bar). Great points are replayed in slow motion, except between two phones.

## Keyboard

| | Move | Jump | Smash | Clear | Drop | Trick |
|---|---|---|---|---|---|---|
| One player | A D or ← → | W, Space or ↑ | F or J | G or K | H or L | T or I |
| Player 1 | A D | W or Space | F | G | H | T |
| Player 2 | ← → | ↑ | J | K | L | I |

## Code

- `lib/features/match/domain`: rules, physics, shots and AI in plain Dart
- `lib/features/match/game`: Flame rendering, camera, replays and effects. `athlete_animator.dart` decides how a player moves and `athlete_painter.dart` draws them
- `lib/features/match/application`: puts a match together from saved progress
- `lib/features/match/scene`: the 3D view. `scene/athlete` builds the players and `athlete_model.dart` moves them
- `lib/features/match/ui`: touch controls, score display and overlays
- `lib/features/bluetooth`: finding the other phone and keeping both in step. The host's phone runs the match; the guest's follows it
- `lib/features/arenas`: choosing and unlocking arenas
- `lib/features/characters`: choosing and editing characters, and their preview for menus
- `lib/features/tournament`: the draw, group tables, knockout rounds, trophies and setup
- `lib/features/tournament/pro_tour.dart`: the events and the world ranking
- `lib/core/internet_link.dart`: the internet connection, and `server/`: the server that passes messages between two phones
- `android/.../PhoneLink.kt`: what every two-phone connection shares. `BluetoothMatch.kt` and `WifiMatch.kt` find the other phone
- `android/.../VoiceChat.kt`: recording and playing voice, sent between the game messages (`PeerFrames.kt`)
- `lib/app/scaling.dart`: the screen the layouts were drawn for. Sizes use `.w`, `.h`, `.r` and `.sp` from flutter_screenutil, so they scale with the device
- `lib/core`: saved progress, sound, and the lists of opponents and shop items
- `lib/core/updates.dart`: finds and installs new versions from the releases of github.com/Mashrafi313/badminton
- `tool/make_release.py`: builds the two files to upload for a release (see below)
- `tool/cut_recordings.py`: cuts the match sounds from public domain (CC0) recordings, with credits (needs numpy and ffmpeg)
- `tool/make_sounds.py`: generates the menu and score sounds (needs numpy)
- `tool/make_commentary.py`: records the lines in `lib/core/commentary.dart` with the Kokoro voice model (setup is explained in the file)
- `tool/make_icons.py`: draws the logo and every app icon (needs Pillow)

## Internet play

Two phones on the internet can't reach each other directly, so a small server passes their messages on. It stores nothing. Without a server address, the game hides internet play.

1. Host `server/` anywhere that runs a Docker container and allows WebSockets. It listens on `PORT` (8080 by default). Run only one copy, since players on different copies can't meet
2. Build with its address, such as `--dart-define=RELAY_URL=wss://your-server`

To try it on your own network: `cd server && dart run bin/relay.dart`, then use `ws://<computer's address>:8080`.

## Releasing a new version

1. Raise `version` in `pubspec.yaml`. The number after the `+` must go up every time
2. Run `RELAY_URL=wss://your-server python3 tool/make_release.py "What is new in this version"`
3. On github.com/Mashrafi313/badminton, make a new release with a new tag such as `v1.4.0`, and attach `Badminton.apk` and `version.json` from `dist/release`

Phones offer the update the next time the game opens. Always sign with the same key: Android refuses an update signed with another one. The key is `~/.android/debug.keystore`, so keep a backup of it.
