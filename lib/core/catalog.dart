import 'package:flutter/painting.dart';

import '../features/match/domain/athlete.dart';
import 'character.dart';

class Racket {
  const Racket(
    this.id,
    this.name,
    this.price,
    this.color,
    this.stats, {
    required this.matches,
    required this.repairPrice,
  });

  /// How the player does with a worn out racket, compared to a good one.
  static const wornOut = AthleteStats(power: 0.75, control: 0.6);

  final String id;
  final String name;
  final int price;
  final Color color;
  final AthleteStats stats;

  /// How many matches it lasts before it has to be repaired.
  final int matches;
  final int repairPrice;
}

class Outfit {
  const Outfit(this.id, this.name, this.price, this.shirt, this.shorts);

  final String id;
  final String name;
  final int price;

  /// Null keeps the character's own colours.
  final Color? shirt;
  final Color? shorts;
}

class Shoes {
  const Shoes(this.id, this.name, this.price, this.color, this.stats);

  final String id;
  final String name;
  final int price;
  final Color color;
  final AthleteStats stats;
}

/// The colours a shuttle comes in, white first.
const shuttleColors = [
  Color(0xFFFFFFFF),
  Color(0xFFFFE03D),
  Color(0xFFB4F04C),
  Color(0xFFFF9F43),
  Color(0xFFFF7EB6),
  Color(0xFF6FC3FF),
];

enum Arena {
  hall('Sports hall'),
  beach('Sunset beach'),
  city('Night city'),
  village('Village gully'),
  teaGarden('Tea garden', price: 300),
  forest('Pine forest', price: 500),
  waterfall('Waterfall', price: 800),
  snow('Snowy peaks', price: 1200);

  const Arena(this.label, {this.price = 0});
  final String label;

  /// Coins to unlock it, or 0 when it is there from the start.
  final int price;
}

/// A character's place in the World tour.
class Opponent {
  const Opponent({
    required this.character,
    required this.style,
    required this.skill,
    required this.points,
    required this.arena,
  });

  final Character character;
  final String style;
  final double skill;
  final int points;
  final Arena arena;

  String get name => character.name;
}

/// Plays until a character has been chosen.
const guest = Character(
  id: 'guest',
  name: 'You',
  gender: Gender.boy,
  look: AthleteLook(),
);

const rackets = [
  Racket(
    'classic',
    'Classic',
    0,
    Color(0xFFF4F7FA),
    AthleteStats(),
    matches: 5,
    repairPrice: 15,
  ),
  Racket(
    'feather',
    'Featherlight',
    250,
    Color(0xFF7CF29A),
    AthleteStats(speed: 1.1, power: 0.98, control: 1.05),
    matches: 6,
    repairPrice: 30,
  ),
  Racket(
    'precision',
    'Precision',
    450,
    Color(0xFF6FC3FF),
    AthleteStats(speed: 1.03, control: 1.5),
    matches: 7,
    repairPrice: 45,
  ),
  Racket(
    'thunder',
    'Thunder',
    700,
    Color(0xFFFFC93C),
    AthleteStats(power: 1.18, control: 1.1),
    matches: 8,
    repairPrice: 60,
  ),
  Racket(
    'phoenix',
    'Phoenix',
    1400,
    Color(0xFFFF6B4A),
    AthleteStats(speed: 1.1, power: 1.16, control: 1.4),
    matches: 10,
    repairPrice: 100,
  ),
];

const outfits = [
  Outfit('own', 'Own kit', 0, null, null),
  Outfit('teal', 'Teal', 60, Color(0xFF23C4B8), Color(0xFF14324F)),
  Outfit('bangladesh', 'Bangladesh', 80, Color(0xFF006A4E), Color(0xFFF42A41)),
  Outfit('coral', 'Coral', 80, Color(0xFFFF6F61), Color(0xFF5A1E3C)),
  Outfit('sun', 'Sunbeam', 120, Color(0xFFFFC42E), Color(0xFF2B3A67)),
  Outfit('violet', 'Violet', 160, Color(0xFF9B6BFF), Color(0xFF241447)),
  Outfit('mono', 'Midnight', 220, Color(0xFF2A2F3A), Color(0xFFE8ECF2)),
  Outfit('gold', 'Champion', 600, Color(0xFFE9B949), Color(0xFF1C1C1C)),
];

const allShoes = [
  Shoes('white', 'Classic white', 0, Color(0xFFF7F8FA), AthleteStats()),
  Shoes('ocean', 'Ocean', 100, Color(0xFF3D8BFF), AthleteStats(speed: 1.02)),
  Shoes('lime', 'Lime', 200, Color(0xFFB4F04C), AthleteStats(speed: 1.03)),
  Shoes('flame', 'Flame', 350, Color(0xFFFF6B4A), AthleteStats(speed: 1.04)),
  Shoes('violet', 'Violet', 500, Color(0xFF9B6BFF), AthleteStats(speed: 1.05)),
  Shoes('gold', 'Champion', 800, Color(0xFFE9B949), AthleteStats(speed: 1.06)),
];

const opponents = [
  Opponent(
    character: Character(
      id: 'mashrafi',
      name: 'Mashrafi',
      gender: Gender.boy,
      look: AthleteLook(
        skin: Color(0xFFE0A878),
        hair: Color(0xFF2B1D16),
        hairStyle: HairStyle.short,
        shirt: Color(0xFFFF9F43),
        shorts: Color(0xFF394867),
      ),
    ),
    style: 'Just started playing',
    skill: 0.05,
    points: 7,
    arena: Arena.hall,
  ),
  Opponent(
    character: Character(
      id: 'efty',
      name: 'Efty',
      gender: Gender.girl,
      look: AthleteLook(
        skin: Color(0xFFE8B48C),
        hair: Color(0xFF241612),
        hairStyle: HairStyle.ponytail,
        shirt: Color(0xFFEE5A8A),
        shorts: Color(0xFFFFFFFF),
      ),
    ),
    style: 'Loves long clears',
    skill: 0.13,
    points: 7,
    arena: Arena.hall,
  ),
  Opponent(
    character: Character(
      id: 'towsif',
      name: 'Towsif',
      gender: Gender.boy,
      look: AthleteLook(
        skin: Color(0xFFC98A5E),
        hair: Color(0xFF15100E),
        hairStyle: HairStyle.short,
        shirt: Color(0xFF3D8BFF),
        shorts: Color(0xFF10203F),
      ),
    ),
    style: 'Steady and patient',
    skill: 0.22,
    points: 7,
    arena: Arena.village,
  ),
  Opponent(
    character: Character(
      id: 'safran',
      name: 'Safran',
      gender: Gender.boy,
      look: AthleteLook(
        skin: Color(0xFFD69A6C),
        hair: Color(0xFF3A2418),
        hairStyle: HairStyle.spiky,
        shirt: Color(0xFFB4F04C),
        shorts: Color(0xFF26413C),
      ),
    ),
    style: 'Quick on the feet',
    skill: 0.31,
    points: 7,
    arena: Arena.beach,
  ),
  Opponent(
    character: Character(
      id: 'nadim',
      name: 'Nadim',
      gender: Gender.boy,
      look: AthleteLook(
        skin: Color(0xFFB87850),
        hair: Color(0xFF15100E),
        hairStyle: HairStyle.short,
        shirt: Color(0xFFF4F4F4),
        shorts: Color(0xFFD7263D),
      ),
    ),
    style: 'Never gives up',
    skill: 0.4,
    points: 7,
    arena: Arena.village,
  ),
  Opponent(
    character: Character(
      id: 'muntasir',
      name: 'Muntasir',
      gender: Gender.boy,
      look: AthleteLook(
        skin: Color(0xFFE0A878),
        hair: Color(0xFF1B1210),
        hairStyle: HairStyle.bald,
        shirt: Color(0xFFFF6F61),
        shorts: Color(0xFF2B3A67),
      ),
    ),
    style: 'Sneaky drop shots',
    skill: 0.49,
    points: 7,
    arena: Arena.beach,
  ),
  Opponent(
    character: Character(
      id: 'meherab',
      name: 'Meherab',
      gender: Gender.boy,
      look: AthleteLook(
        skin: Color(0xFFC98A5E),
        hair: Color(0xFF2B1D16),
        hairStyle: HairStyle.spiky,
        shirt: Color(0xFFFFD23F),
        shorts: Color(0xFF540D6E),
      ),
    ),
    style: 'Jumps for everything',
    skill: 0.58,
    points: 11,
    arena: Arena.city,
  ),
  Opponent(
    character: Character(
      id: 'ayat',
      name: 'Ayat',
      gender: Gender.boy,
      look: AthleteLook(
        skin: Color(0xFFE8B48C),
        hair: Color(0xFF1B1210),
        hairStyle: HairStyle.short,
        shirt: Color(0xFF2EC4B6),
        shorts: Color(0xFF1A1A2E),
      ),
    ),
    style: 'Reads every shot',
    skill: 0.67,
    points: 11,
    arena: Arena.city,
  ),
  Opponent(
    character: Character(
      id: 'mimha',
      name: 'Mimha',
      gender: Gender.girl,
      look: AthleteLook(
        skin: Color(0xFFEDBE9C),
        hair: Color(0xFF3A2418),
        hairStyle: HairStyle.bun,
        shirt: Color(0xFF9B6BFF),
        shorts: Color(0xFFFFFFFF),
      ),
    ),
    style: 'Hits every line',
    skill: 0.76,
    points: 11,
    arena: Arena.city,
  ),
  Opponent(
    character: Character(
      id: 'tonoya',
      name: 'Tonoya',
      gender: Gender.girl,
      look: AthleteLook(
        skin: Color(0xFFD69A6C),
        hair: Color(0xFF15100E),
        hairStyle: HairStyle.ponytail,
        shirt: Color(0xFFFF4F5E),
        shorts: Color(0xFF10203F),
        racket: Color(0xFF7CF29A),
      ),
    ),
    style: 'Lightning reflexes',
    skill: 0.84,
    points: 11,
    arena: Arena.hall,
  ),
  Opponent(
    character: Character(
      id: 'lily',
      name: 'Lily',
      gender: Gender.girl,
      look: AthleteLook(
        skin: Color(0xFFF0C4A0),
        hair: Color(0xFF5A3420),
        hairStyle: HairStyle.bun,
        shirt: Color(0xFF4CC3FF),
        shorts: Color(0xFF241447),
        racket: Color(0xFFFFC93C),
      ),
    ),
    style: 'Heavy smashes',
    skill: 0.92,
    points: 11,
    arena: Arena.beach,
  ),
  Opponent(
    character: Character(
      id: 'maya',
      name: 'Maya',
      gender: Gender.girl,
      look: AthleteLook(
        skin: Color(0xFFE0A878),
        hair: Color(0xFF15100E),
        hairStyle: HairStyle.long,
        shirt: Color(0xFF16181F),
        shorts: Color(0xFF16181F),
        racket: Color(0xFFFF4D6D),
      ),
    ),
    style: 'Undefeated champion',
    skill: 1,
    points: 11,
    arena: Arena.city,
  ),
];
