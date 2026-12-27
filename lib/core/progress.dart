import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'athlete_stats.dart';
import 'catalog.dart';
import 'character.dart';
import 'graphics_quality.dart';

/// Everything the game remembers, saved as soon as it changes.
class Progress extends ChangeNotifier {
  Progress(this._prefs);

  final SharedPreferences _prefs;

  int get coins => _prefs.getInt('coins') ?? 0;
  int get wins => _prefs.getInt('wins') ?? 0;
  int get bestEndless => _prefs.getInt('bestEndless') ?? 0;
  int get longestRally => _prefs.getInt('longestRally') ?? 0;
  int get topSmash => _prefs.getInt('topSmash') ?? 0;
  bool get sound => _prefs.getBool('sound') ?? true;
  bool get haptics => _prefs.getBool('haptics') ?? true;
  bool get moveAssist => _prefs.getBool('moveAssist') ?? true;
  bool get tutorialSeen => _prefs.getBool('wheelTutorialSeen') ?? false;

  Racket get racket => rackets.firstWhere(
    (r) => r.id == _prefs.getString('racket'),
    orElse: () => rackets.first,
  );

  Outfit get outfit => outfits.firstWhere(
    (o) => o.id == _prefs.getString('outfit'),
    orElse: () => outfits.first,
  );

  Shoes get shoes => allShoes.firstWhere(
    (s) => s.id == _prefs.getString('shoes'),
    orElse: () => allShoes.first,
  );

  List<Character> get customCharacters => _saved('customCharacters');

  List<Character> get allCharacters => [
    ...customCharacters,
    for (final opponent in opponents) current(opponent.character),
  ];

  /// The same character with the player's latest changes.
  Character current(Character character) =>
      _saved(_listFor(character))
          .where((c) => c.id == character.id)
          .firstOrNull ??
      character;

  bool isEdited(Character character) =>
      _saved('editedCharacters').any((c) => c.id == character.id);

  /// Who the player has chosen to be.
  Character get character {
    final id = _prefs.getString('character');
    return allCharacters.where((c) => c.id == id).firstOrNull ?? current(guest);
  }

  /// The chosen character wearing what was equipped in the shop.
  AthleteLook get look => dressed(character);

  AthleteLook dressed(Character character) => character.look.copyWith(
    shirt: outfit.shirt,
    shorts: outfit.shorts,
    shoes: shoes.color,
    racket: racket == rackets.first ? null : racket.color,
  );

  void selectCharacter(Character character) {
    _prefs.setString('character', character.id);
    notifyListeners();
  }

  /// Adds a character, or replaces the one with the same id.
  void saveCharacter(Character character) {
    // A shop outfit would hide newly chosen kit colours.
    final old = current(character).look;
    final isMe = character.id == this.character.id;
    if (isMe &&
        (old.shirt != character.look.shirt ||
            old.shorts != character.look.shorts)) {
      _prefs.setString('outfit', outfits.first.id);
    }

    final all = _saved(_listFor(character));
    final index = all.indexWhere((c) => c.id == character.id);
    if (index < 0) {
      all.insert(0, character);
    } else {
      all[index] = character;
    }
    _store(_listFor(character), all);
  }

  /// Deletes a created character, or gives a built-in one its first look back.
  void removeCharacter(Character character) {
    final list = _listFor(character);
    _store(list, _saved(list).where((c) => c.id != character.id).toList());
  }

  static String _listFor(Character character) =>
      character.isCustom ? 'customCharacters' : 'editedCharacters';

  List<Character> _saved(String list) => [
    for (final saved in _prefs.getStringList(list) ?? const <String>[])
      ?Character.tryDecode(saved),
  ];

  void _store(String list, List<Character> characters) {
    _prefs.setStringList(list, [for (final c in characters) c.encode()]);
    notifyListeners();
  }

  /// How everything from the shop helps the player.
  AthleteStats get stats => racket.stats * shoes.stats * fairStats;

  /// People play each other as equals, but look after their own racket.
  AthleteStats get fairStats => statsWith(isWorn: isRacketWorn);

  static AthleteStats statsWith({required bool isWorn}) =>
      isWorn ? Racket.wornOut : const AthleteStats();

  bool get isRacketWorn => matchesLeft(racket) == 0;

  int matchesLeft(Racket r) => math.max(0, r.matches - _matchesUsed(r));

  /// Less than the full price when there are matches left.
  int repairCost(Racket r) =>
      (r.repairPrice * (r.matches - matchesLeft(r)) / r.matches).ceil();

  /// False when too expensive.
  bool repairRacket(Racket r) {
    final cost = repairCost(r);
    if (coins < cost) return false;
    _prefs
      ..setInt('coins', coins - cost)
      ..remove(_wearKey(r));
    notifyListeners();
    return true;
  }

  static String _wearKey(Racket r) => 'wear:${r.id}';
  int _matchesUsed(Racket r) => _prefs.getInt(_wearKey(r)) ?? 0;

  List<String> get _owned => _prefs.getStringList('owned') ?? const [];

  bool ownsRacket(Racket r) => r.price == 0 || _owned.contains('r:${r.id}');
  bool ownsOutfit(Outfit o) => o.price == 0 || _owned.contains('o:${o.id}');

  bool ownsShoes(Shoes s) => s.price == 0 || _owned.contains('s:${s.id}');

  bool ownsArena(Arena a) => a.price == 0 || _owned.contains('a:${a.name}');

  /// False when too expensive.
  bool unlockArena(Arena a) {
    if (ownsArena(a)) return true;
    if (coins < a.price) return false;
    _prefs
      ..setInt('coins', coins - a.price)
      ..setStringList('owned', [..._owned, 'a:${a.name}']);
    notifyListeners();
    return true;
  }

  int starsFor(int opponent) => _prefs.getInt('stars$opponent') ?? 0;
  bool isUnlocked(int opponent) => opponent == 0 || starsFor(opponent - 1) > 0;

  /// The tournament being played, as saved text.
  String? get tournament => _prefs.getString('tournament');

  void setTournament(String? saved) {
    if (saved == null) {
      _prefs.remove('tournament');
    } else {
      _prefs.setString('tournament', saved);
    }
    notifyListeners();
  }

  /// The level of every tournament won on this phone, oldest first.
  List<String> get trophies => _prefs.getStringList('trophies') ?? const [];

  /// Every tournament finished on this phone as saved text, oldest first.
  List<String> get tournamentHistory =>
      _prefs.getStringList('tournamentHistory') ?? const [];

  void addToHistory(String record) {
    _prefs.setStringList('tournamentHistory', [...tournamentHistory, record]);
    notifyListeners();
  }

  /// World ranking points from the best result at a professional event.
  int rankingPoints(String event) => _prefs.getInt('ranking:$event') ?? 0;

  void raiseRanking(String event, int points) {
    _raise('ranking:$event', rankingPoints(event), points);
    notifyListeners();
  }

  void winTournament({required String level, required int prize}) {
    _prefs.setStringList('trophies', [...trophies, level]);
    addCoins(prize);
  }

  void addCoins(int amount) {
    _prefs.setInt('coins', coins + amount);
    notifyListeners();
  }

  Color get shuttleColor {
    final saved = _prefs.getInt('shuttleColor');
    return shuttleColors.firstWhere(
      (c) => c.toARGB32() == saved,
      orElse: () => shuttleColors.first,
    );
  }

  void setShuttleColor(Color color) {
    _prefs.setInt('shuttleColor', color.toARGB32());
    notifyListeners();
  }

  bool get commentary => _prefs.getBool('commentary') ?? true;
  void setCommentary(bool on) => _setBool('commentary', on);

  static const int _maxCrashes = 2;

  /// Off by choice, or after 3D has stopped the game while starting.
  bool get is3D => (_prefs.getBool('is3D') ?? true) && _crashes3D < _maxCrashes;
  int get _crashes3D => _prefs.getInt('crashes3D') ?? 0;

  void set3D(bool on) {
    _prefs.setInt('crashes3D', 0);
    _setBool('is3D', on);
  }

  GraphicsQuality get graphics =>
      GraphicsQuality.values.asNameMap()[_prefs.getString('graphics')] ??
      GraphicsQuality.auto;

  /// Also forgets the [graphicsLimit], so that choosing Auto starts afresh.
  void setGraphics(GraphicsQuality quality) {
    _prefs
      ..setString('graphics', quality.name)
      ..remove('graphicsLimit');
    notifyListeners();
  }

  /// The most that Auto may draw, after a match that was not smooth.
  GraphicsProfile? get graphicsLimit =>
      GraphicsProfile.values.asNameMap()[_prefs.getString('graphicsLimit')];

  void limitGraphics(GraphicsProfile most) =>
      _prefs.setString('graphicsLimit', most.name);

  /// Counts as a crash until [finish3DStart] says that it went well.
  Future<void> begin3DStart() => _prefs.setInt('crashes3D', _crashes3D + 1);
  Future<void> finish3DStart() => _prefs.setInt('crashes3D', 0);

  void setSound(bool on) => _setBool('sound', on);
  void setHaptics(bool on) => _setBool('haptics', on);
  void setMoveAssist(bool on) => _setBool('moveAssist', on);
  void markTutorialSeen() => _setBool('wheelTutorialSeen', true);

  void _setBool(String key, bool value) {
    _prefs.setBool(key, value);
    notifyListeners();
  }

  /// Buys the racket if needed, then equips it. False when too expensive.
  bool chooseRacket(Racket r) =>
      _choose('racket', r.id, 'r:${r.id}', r.price, owned: ownsRacket(r));

  bool chooseOutfit(Outfit o) =>
      _choose('outfit', o.id, 'o:${o.id}', o.price, owned: ownsOutfit(o));

  bool chooseShoes(Shoes s) =>
      _choose('shoes', s.id, 's:${s.id}', s.price, owned: ownsShoes(s));

  bool _choose(
    String slot,
    String id,
    String receipt,
    int price, {
    required bool owned,
  }) {
    if (!owned) {
      if (coins < price) return false;
      _prefs.setInt('coins', coins - price);
      _prefs.setStringList('owned', [..._owned, receipt]);
    }
    _prefs.setString(slot, id);
    notifyListeners();
    return true;
  }

  /// Also wears the racket a little.
  void recordMatch({
    required int coinsEarned,
    required int rally,
    required int smash,
    bool won = false,
    int? tourIndex,
    int stars = 0,
    int endlessScore = 0,
  }) {
    _prefs.setInt('coins', coins + coinsEarned);
    _raise(
      _wearKey(racket),
      _matchesUsed(racket),
      math.min(racket.matches, _matchesUsed(racket) + 1),
    );
    if (won) _prefs.setInt('wins', wins + 1);
    _raise('longestRally', longestRally, rally);
    _raise('topSmash', topSmash, smash);
    _raise('bestEndless', bestEndless, endlessScore);
    if (tourIndex != null) {
      _raise('stars$tourIndex', starsFor(tourIndex), stars);
    }
    notifyListeners();
  }

  void _raise(String key, int current, int value) {
    if (value > current) _prefs.setInt(key, value);
  }
}
