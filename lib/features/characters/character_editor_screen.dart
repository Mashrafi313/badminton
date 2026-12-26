import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../../core/character.dart';
import '../home/athlete_preview.dart';

/// Opens the editor and returns the saved character, or null.
Future<Character?> editCharacter(BuildContext context, Character character) =>
    Navigator.of(context).push<Character>(
      MaterialPageRoute(
        builder: (_) => CharacterEditorScreen(existing: character),
      ),
    );

/// Creates a character, or edits [existing]. Returns the saved character.
class CharacterEditorScreen extends StatefulWidget {
  const CharacterEditorScreen({this.existing, super.key});

  final Character? existing;

  @override
  State<CharacterEditorScreen> createState() => _CharacterEditorScreenState();
}

class _CharacterEditorScreenState extends State<CharacterEditorScreen> {
  static const _skins = [
    Color(0xFFF5D0B0),
    Color(0xFFE8B48C),
    Color(0xFFD69A6C),
    Color(0xFFB87850),
    Color(0xFF8D5A3B),
    Color(0xFF6A4028),
  ];
  static const _hairs = [
    Color(0xFF15100E),
    Color(0xFF3A2418),
    Color(0xFF7A4A28),
    Color(0xFFB5652B),
    Color(0xFFE0B85A),
    Color(0xFFD7384B),
    Color(0xFF9AA3AE),
  ];
  static const _kit = [
    Color(0xFF23C4B8),
    Color(0xFF3D8BFF),
    Color(0xFF9B6BFF),
    Color(0xFFEE5A8A),
    Color(0xFFFF4F5E),
    Color(0xFFFF9F43),
    Color(0xFFFFD23F),
    Color(0xFFB4F04C),
    Color(0xFFF4F4F4),
    Color(0xFF14324F),
    Color(0xFF16181F),
  ];

  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name,
  );
  late Gender _gender = widget.existing?.gender ?? Gender.boy;
  late AthleteLook _look =
      widget.existing?.look ??
      AthleteLook(skin: _skins[1], hair: _hairs[0], shirt: _kit[0]);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Suggests a matching hairstyle, which can still be changed to any other.
  void _setGender(Gender gender) => setState(() {
    if (gender == _gender) return;
    _gender = gender;
    _look = _look.copyWith(
      hairStyle: gender == Gender.girl ? HairStyle.ponytail : HairStyle.short,
    );
  });

  void _setLook(AthleteLook look) => setState(() => _look = look);

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name first');
      return;
    }
    final character = Character(
      id:
          widget.existing?.id ??
          '${Character.customPrefix}${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      gender: _gender,
      look: _look,
    );
    AppScope.progressOf(context).saveCharacter(character);
    Navigator.of(context).pop(character);
  }

  Future<void> _remove(Character character) async {
    final (question, action) = character.isCustom
        ? ('Delete ${character.name}?', 'Delete')
        : ('Go back to the original ${_original(character).name}?', 'Reset');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action, style: const TextStyle(color: Palette.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    AppScope.progressOf(context).removeCharacter(character);
    Navigator.of(context).pop();
  }

  static Character _original(Character character) => opponents
      .map((o) => o.character)
      .firstWhere((c) => c.id == character.id, orElse: () => guest);

  /// Puts the character's own colour first when it isn't one of [colors].
  static List<Color> _with(Color? own, List<Color> colors) =>
      own == null || colors.contains(own) ? colors : [own, ...colors];

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final own = existing?.look;
    final canRemove =
        existing != null &&
        (existing.isCustom || AppScope.progressOf(context).isEdited(existing));
    return PageFrame(
      title: existing == null ? 'Create character' : 'Edit character',
      child: Row(
        spacing: 16.r,
        children: [
          Expanded(
            flex: 2,
            child: Column(
              children: [
                Expanded(child: AthletePreview(look: _look)),
                SizedBox(height: 8.h),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8.r,
                  children: [
                    PillButton(
                      label: 'Save',
                      icon: Icons.check_rounded,
                      onPressed: _save,
                    ),
                    if (canRemove)
                      IconButton(
                        tooltip: existing.isCustom ? 'Delete' : 'Reset',
                        color: Palette.red,
                        onPressed: () => _remove(existing),
                        icon: Icon(
                          existing.isCustom
                              ? Icons.delete_rounded
                              : Icons.restart_alt_rounded,
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 12.h),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: ListView(
              padding: EdgeInsets.only(top: 6.h, bottom: 16.h),
              children: [
                TextField(
                  controller: _name,
                  maxLength: Character.maxNameLength,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Name',
                    errorText: _error,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                ),
                ChoiceRow(
                  label: 'Gender',
                  options: {for (final g in Gender.values) g: g.label},
                  selected: _gender,
                  onSelected: _setGender,
                ),
                ChoiceRow(
                  label: 'Hair',
                  options: {for (final h in HairStyle.values) h: h.label},
                  selected: _look.hairStyle,
                  onSelected: (h) => _setLook(_look.copyWith(hairStyle: h)),
                ),
                _ColorRow(
                  label: 'Hair colour',
                  colors: _with(own?.hair, _hairs),
                  selected: _look.hair,
                  onSelected: (c) => _setLook(_look.copyWith(hair: c)),
                ),
                _ColorRow(
                  label: 'Skin',
                  colors: _with(own?.skin, _skins),
                  selected: _look.skin,
                  onSelected: (c) => _setLook(_look.copyWith(skin: c)),
                ),
                _ColorRow(
                  label: 'Shirt',
                  colors: _with(own?.shirt, _kit),
                  selected: _look.shirt,
                  onSelected: (c) => _setLook(_look.copyWith(shirt: c)),
                ),
                _ColorRow(
                  label: 'Shorts',
                  colors: _with(own?.shorts, _kit),
                  selected: _look.shorts,
                  onSelected: (c) => _setLook(_look.copyWith(shorts: c)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 70.w,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      Expanded(
        child: Wrap(
          children: [
            for (final (i, color) in colors.indexed)
              Semantics(
                button: true,
                selected: color == selected,
                label: '$label ${i + 1}',
                child: InkResponse(
                  radius: 24.r,
                  onTap: () => onSelected(color),
                  child: Container(
                    width: 34.w,
                    height: 34.h,
                    margin: EdgeInsets.all(7.r),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color == selected
                            ? Palette.lime
                            : const Color(0x59FFFFFF),
                        width: color == selected ? 4.w : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
