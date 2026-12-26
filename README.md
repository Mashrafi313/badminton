# Badminton

A fast side-view badminton game built with Flutter and Flame. It needs Flutter 3.47.5 (Dart 3.13.4).

```bash
~/fvm/versions/3.47.5/bin/flutter run --release
```

## Modes

- **World tour**: twelve opponents, each harder than the last, with up to three stars per match
- **Quick match**: choose both characters, the level, points and arena
- **Endless rally**: three lives, and the coach keeps improving
- **Two players**: two Android phones on the same Wi-Fi, a hotspot or Bluetooth. Tap the microphone to talk to each other; it starts off
- **Tournament**: 8, 16 or 32 players in groups of four, then knockout rounds (round of 16, quarterfinal, semifinal, final). Computer players fill the empty places. The champion wins a trophy and prize money. Matches between two people can use one phone or two

Matches have spoken English commentary with captions. It can be turned off in Settings.

Play as any of the twelve characters, or create your own with a name, gender, hair, skin and kit.

## Keyboard

| | Move | Jump | Smash | Clear | Drop | Trick |
|---|---|---|---|---|---|---|
| One player | A D or ← → | W, Space or ↑ | F or J | G or K | H or L | T or I |
| Player 1 | A D | W or Space | F | G | H | T |
| Player 2 | ← → | ↑ | J | K | L | I |

## Code

- `lib/features/match/domain`: rules, physics, shots and AI in plain Dart
- `lib/features/match/game`: Flame rendering and effects
- `lib/features/match/ui`: touch controls, score display and overlays
- `lib/features/bluetooth`: finding the other phone and keeping both in step. The host's phone runs the match; the guest's follows it
- `lib/features/tournament`: the draw, group tables, knockout rounds, trophies and setup
- `android/.../PhoneLink.kt`: what every two-phone connection shares. `BluetoothMatch.kt` and `WifiMatch.kt` find the other phone
- `android/.../VoiceChat.kt`: recording and playing voice, sent between the game messages (`PeerFrames.kt`)
- `lib/app/scaling.dart`: the screen the layouts were drawn for. Sizes use `.w`, `.h`, `.r` and `.sp` from flutter_screenutil, so they scale with the device
- `lib/core`: saved progress, sound, and the lists of opponents and shop items
- `lib/core/updates.dart`: finds and installs new versions from the releases of github.com/Mashrafi313/badminton
- `tool/make_release.py`: builds the two files to upload for a release (see below)
- `tool/make_sounds.py`: generates every sound effect (needs numpy)
- `tool/make_commentary.py`: records the lines in `lib/core/commentary.dart` with the Kokoro voice model (setup is explained in the file)
- `tool/make_icons.py`: draws the logo and every app icon (needs Pillow)

## Releasing a new version

1. Raise `version` in `pubspec.yaml`. The number after the `+` must go up every time
2. Run `python3 tool/make_release.py "What is new in this version"`
3. On github.com/Mashrafi313/badminton, make a new release with a new tag such as `v1.4.0`, and attach `Badminton.apk` and `version.json` from `dist/release`

Phones offer the update the next time the game opens. Always sign with the same key: Android refuses an update signed with another one. The key is `~/.android/debug.keystore`, so keep a backup of it.
