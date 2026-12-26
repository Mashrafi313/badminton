import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import 'update_dialog.dart';

Future<void> showSettingsDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const SettingsDialog());

class SettingsDialog extends StatelessWidget {
  const SettingsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    return Dialog(
      backgroundColor: Palette.panel,
      insetPadding: EdgeInsets.all(12.r),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 460.w),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: 12.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: const Text('Sound'),
                value: progress.sound,
                onChanged: progress.setSound,
              ),
              SwitchListTile(
                title: const Text('Commentary'),
                value: progress.commentary,
                onChanged: progress.setCommentary,
              ),
              SwitchListTile(
                title: const Text('Vibration'),
                value: progress.haptics,
                onChanged: progress.setHaptics,
              ),
              SwitchListTile(
                title: const Text('Movement help'),
                subtitle: const Text(
                  'You jog to the shuttle when you are not steering',
                ),
                value: progress.moveAssist,
                onChanged: progress.setMoveAssist,
              ),
              SwitchListTile(
                title: const Text('3D graphics'),
                subtitle: const Text('Turn off if matches are not smooth'),
                value: progress.is3D,
                onChanged: progress.set3D,
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: ColorRow(
                  label: 'Shuttle',
                  colors: shuttleColors,
                  selected: progress.shuttleColor,
                  onSelected: progress.setShuttleColor,
                ),
              ),
              if (AppScope.updatesOf(context) case final updates?)
                VersionTile(updates),
              Padding(
                padding: EdgeInsets.all(12.r),
                child: Text(
                  '${progress.wins} wins   '
                  'Longest rally ${progress.longestRally}   '
                  'Top smash ${progress.topSmash} km/h',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Palette.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
