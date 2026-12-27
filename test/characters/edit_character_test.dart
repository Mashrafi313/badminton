import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/character.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/match/application/match_setups.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Character _change(Character c, {String? name, Color? shirt}) => Character(
  id: c.id,
  name: name ?? c.name,
  gender: c.gender,
  look: c.look.copyWith(shirt: shirt),
);

void main() {
  const pink = Color(0xFFEE5A8A);
  final builtIn = opponents[1].character;
  late Progress progress;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    progress = Progress(await SharedPreferences.getInstance());
  });

  test('an edited built-in character changes everywhere', () {
    progress
      ..selectCharacter(builtIn)
      ..saveCharacter(_change(builtIn, name: 'Nova', shirt: pink));
    expect(progress.character.name, 'Nova');
    expect(progress.look.shirt, pink);
    expect(progress.isEdited(builtIn), isTrue);
    expect(progress.allCharacters.length, opponents.length);
    expect(tourSetup(progress, 1).rightName, 'Nova');
  });

  test('resetting brings the original back and keeps it selected', () {
    progress
      ..selectCharacter(builtIn)
      ..saveCharacter(_change(builtIn, name: 'Nova'))
      ..removeCharacter(builtIn);
    expect(progress.character.id, builtIn.id);
    expect(progress.character.name, builtIn.name);
    expect(progress.isEdited(builtIn), isFalse);
  });

  test('the starting player can be edited without choosing anyone', () {
    progress.saveCharacter(_change(guest, name: 'Rafi'));
    expect(progress.character.name, 'Rafi');
  });

  test('a new kit colour is not hidden by a shop outfit', () {
    final outfit = outfits.last;
    progress
      ..addCoins(outfit.price)
      ..chooseOutfit(outfit)
      ..saveCharacter(_change(guest, name: 'Rafi'));
    expect(progress.outfit, outfit, reason: 'a new name keeps the outfit');
    progress.saveCharacter(_change(guest, shirt: pink));
    expect(progress.look.shirt, pink);
    expect(progress.ownsOutfit(outfit), isTrue);
  });

  test('created characters can still be edited and deleted', () {
    const mine = Character(
      id: '${Character.customPrefix}1',
      name: 'Mine',
      gender: Gender.girl,
      look: AthleteLook(),
    );
    progress
      ..saveCharacter(mine)
      ..saveCharacter(_change(mine, name: 'Mine 2'));
    expect(progress.customCharacters.single.name, 'Mine 2');
    progress.removeCharacter(mine);
    expect(progress.customCharacters, isEmpty);
  });
}
