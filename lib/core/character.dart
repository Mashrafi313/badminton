import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

enum Gender {
  boy('Boy'),
  girl('Girl');

  const Gender(this.label);
  final String label;
}

enum HairStyle {
  short('Short'),
  spiky('Spiky'),
  bald('Shaved'),
  ponytail('Ponytail'),
  bun('Bun'),
  long('Long');

  const HairStyle(this.label);
  final String label;
}

class AthleteLook {
  const AthleteLook({
    this.skin = const Color(0xFFE8B088),
    this.hair = const Color(0xFF2B1D16),
    this.hairStyle = HairStyle.short,
    this.shirt = const Color(0xFF23C4B8),
    this.shorts = const Color(0xFF14324F),
    this.shoes = const Color(0xFFF7F8FA),
    this.racket = const Color(0xFFF4F7FA),
  });

  final Color skin;
  final Color hair;
  final HairStyle hairStyle;
  final Color shirt;
  final Color shorts;
  final Color shoes;
  final Color racket;

  /// Reversed kit, for when both players chose the same character.
  AthleteLook get awayKit => copyWith(shirt: shorts, shorts: shirt);

  AthleteLook copyWith({
    Color? skin,
    Color? hair,
    HairStyle? hairStyle,
    Color? shirt,
    Color? shorts,
    Color? shoes,
    Color? racket,
  }) => AthleteLook(
    skin: skin ?? this.skin,
    hair: hair ?? this.hair,
    hairStyle: hairStyle ?? this.hairStyle,
    shirt: shirt ?? this.shirt,
    shorts: shorts ?? this.shorts,
    shoes: shoes ?? this.shoes,
    racket: racket ?? this.racket,
  );

  List<Object> get _parts => [
    skin,
    hair,
    hairStyle,
    shirt,
    shorts,
    shoes,
    racket,
  ];

  @override
  bool operator ==(Object other) =>
      other is AthleteLook && listEquals(other._parts, _parts);

  @override
  int get hashCode => Object.hashAll(_parts);
}

/// Someone who can be played as or against.
class Character {
  const Character({
    required this.id,
    required this.name,
    required this.gender,
    required this.look,
  });

  static const String customPrefix = 'custom-';
  static const int maxNameLength = 12;

  final String id;
  final String name;
  final Gender gender;
  final AthleteLook look;

  bool get isCustom => id.startsWith(customPrefix);

  String encode() => jsonEncode({
    'id': id,
    'name': name,
    'gender': gender.name,
    'skin': look.skin.toARGB32(),
    'hair': look.hair.toARGB32(),
    'hairStyle': look.hairStyle.name,
    'shirt': look.shirt.toARGB32(),
    'shorts': look.shorts.toARGB32(),
    'shoes': look.shoes.toARGB32(),
    'racket': look.racket.toARGB32(),
  });

  /// Null when the saved text can't be read, so one bad entry is only skipped.
  static Character? tryDecode(String source) {
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      Color color(String key) => Color(json[key] as int);
      // Not there when saved by an older version.
      Color? newColor(String key) => json[key] == null ? null : color(key);
      return Character(
        id: json['id'] as String,
        name: json['name'] as String,
        gender: Gender.values.byName(json['gender'] as String),
        look: AthleteLook(
          skin: color('skin'),
          hair: color('hair'),
          hairStyle: HairStyle.values.byName(json['hairStyle'] as String),
          shirt: color('shirt'),
          shorts: color('shorts'),
        ).copyWith(shoes: newColor('shoes'), racket: newColor('racket')),
      );
    } on Object {
      return null;
    }
  }
}
