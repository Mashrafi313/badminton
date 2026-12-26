import 'dart:ui';

import '../../core/character.dart';

const _names = [
  ('Arif', Gender.boy),
  ('Nabila', Gender.girl),
  ('Rafi', Gender.boy),
  ('Sadia', Gender.girl),
  ('Tanvir', Gender.boy),
  ('Farah', Gender.girl),
  ('Imran', Gender.boy),
  ('Jannat', Gender.girl),
  ('Sakib', Gender.boy),
  ('Riya', Gender.girl),
  ('Hasan', Gender.boy),
  ('Nusrat', Gender.girl),
  ('Zayan', Gender.boy),
  ('Anika', Gender.girl),
  ('Rakib', Gender.boy),
  ('Samia', Gender.girl),
  ('Fahim', Gender.boy),
  ('Tasnim', Gender.girl),
  ('Omar', Gender.boy),
  ('Lamia', Gender.girl),
  ('Shuvo', Gender.boy),
  ('Mitu', Gender.girl),
  ('Adnan', Gender.boy),
  ('Priya', Gender.girl),
  ('Yusuf', Gender.boy),
  ('Orpa', Gender.girl),
  ('Rony', Gender.boy),
  ('Zara', Gender.girl),
  ('Sami', Gender.boy),
  ('Tania', Gender.girl),
  ('Nafis', Gender.boy),
  ('Ishrat', Gender.girl),
];

const _skins = [Color(0xFFE8B088), Color(0xFFC98B5E), Color(0xFF9A6540)];
const _hairs = [Color(0xFF2B1D16), Color(0xFF14100E), Color(0xFF5A3A22)];
const _boyStyles = [HairStyle.short, HairStyle.spiky, HairStyle.bald];
const _girlStyles = [HairStyle.ponytail, HairStyle.bun, HairStyle.long];
const _shirts = [
  Color(0xFFE4572E),
  Color(0xFF3B82F6),
  Color(0xFFFFC93C),
  Color(0xFF8E5BD6),
  Color(0xFF2FA866),
  Color(0xFFF06BA8),
  Color(0xFFF4F4F4),
];
const _shorts = [
  Color(0xFF14324F),
  Color(0xFF2B2B33),
  Color(0xFFF4F4F4),
  Color(0xFF7A1F2B),
];

/// Computer players who fill the empty places in a tournament. There are
/// enough for the largest one.
final List<Character> extraPlayers = [
  for (final (i, (name, gender)) in _names.indexed)
    Character(
      id: 'extra-$i',
      name: name,
      gender: gender,
      look: AthleteLook(
        skin: _skins[i % _skins.length],
        hair: _hairs[i ~/ 2 % _hairs.length],
        hairStyle: (gender == Gender.boy
            ? _boyStyles
            : _girlStyles)[i ~/ 2 % 3],
        shirt: _shirts[i % _shirts.length],
        shorts: _shorts[i % _shorts.length],
      ),
    ),
];
