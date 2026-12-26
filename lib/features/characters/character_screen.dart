import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/character.dart';
import '../home/athlete_preview.dart';
import 'character_editor_screen.dart';

/// Opens the character grid and returns the one tapped, or null.
Future<Character?> pickCharacter(
  BuildContext context, {
  required String title,
  required Character selected,
}) => Navigator.of(context).push<Character>(
  MaterialPageRoute(
    builder: (_) => CharacterScreen(title: title, selectedId: selected.id),
  ),
);

class CharacterScreen extends StatelessWidget {
  const CharacterScreen({
    required this.title,
    required this.selectedId,
    super.key,
  });

  final String title;
  final String selectedId;

  Future<void> _create(BuildContext context) async {
    final created = await Navigator.of(context).push<Character>(
      MaterialPageRoute(builder: (_) => const CharacterEditorScreen()),
    );
    // A new character was made to be played, so choose it straight away.
    if (created != null && context.mounted) Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final characters = AppScope.progressOf(context).allCharacters;
    return PageFrame(
      title: title,
      child: GridView.builder(
        padding: EdgeInsets.only(bottom: 16.h),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 150.r,
          mainAxisExtent: 176.r,
          mainAxisSpacing: 12.r,
          crossAxisSpacing: 12.r,
        ),
        itemCount: characters.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) return _CreateCard(onTap: () => _create(context));
          final character = characters[i - 1];
          return _CharacterCard(
            character: character,
            selected: character.id == selectedId,
            onTap: () => Navigator.of(context).pop(character),
            onEdit: character.isCustom
                ? () => Navigator.of(context).push<Character>(
                    MaterialPageRoute(
                      builder: (_) =>
                          CharacterEditorScreen(existing: character),
                    ),
                  )
                : null,
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.onTap,
    required this.child,
    this.borderColor = Colors.transparent,
  });

  final VoidCallback onTap;
  final Widget child;
  final Color borderColor;

  @override
  Widget build(BuildContext context) => Material(
    color: Palette.panel,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18.r),
      side: BorderSide(color: borderColor, width: 3),
    ),
    child: InkWell(onTap: onTap, child: child),
  );
}

class _CreateCard extends StatelessWidget {
  const _CreateCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Card(
    onTap: onTap,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8.r,
      children: [
        Icon(Icons.person_add_alt_1_rounded, size: 44.r, color: Palette.lime),
        const Text(
          'Create your own',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _CharacterCard extends StatelessWidget {
  const _CharacterCard({
    required this.character,
    required this.selected,
    required this.onTap,
    required this.onEdit,
  });

  final Character character;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => _Card(
    onTap: onTap,
    borderColor: selected ? Palette.lime : Colors.transparent,
    child: Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(8.w, 10.h, 8.w, 8.h),
          child: Column(
            children: [
              Expanded(
                child: AthletePreview(look: character.look, animated: false),
              ),
              SizedBox(height: 4.h),
              Text(
                character.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
        if (onEdit != null)
          Positioned(
            left: 0,
            top: 0,
            child: IconButton(
              tooltip: 'Edit ${character.name}',
              onPressed: onEdit,
              icon: Icon(Icons.edit_rounded, size: 20.r),
            ),
          ),
      ],
    ),
  );
}
