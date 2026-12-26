import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/updates.dart';

/// Shown on the home screen only while a newer version is waiting.
class UpdateButton extends StatelessWidget {
  const UpdateButton({super.key});

  @override
  Widget build(BuildContext context) {
    final updates = AppScope.updatesOf(context);
    if (updates == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) => updates.release == null
          ? const SizedBox.shrink()
          : PillButton(
              label: 'Update',
              icon: Icons.system_update_rounded,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => UpdateDialog(updates),
              ),
            ),
    );
  }
}

class UpdateDialog extends StatelessWidget {
  const UpdateDialog(this.updates, {super.key});

  final Updates updates;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Palette.panel,
    insetPadding: EdgeInsets.all(12.r),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 460.w),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(20.r),
        child: ListenableBuilder(
          listenable: updates,
          builder: (context, _) => _content(context),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final release = updates.release!;
    final isDownloading = updates.stage == UpdateStage.downloading;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12.r,
      children: [
        Text(
          'Version ${release.version} is here',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.w900),
        ),
        if (release.notes.isNotEmpty)
          Text(release.notes, style: TextStyle(fontSize: 15.sp)),
        if (isDownloading)
          LinearProgressIndicator(
            value: updates.progress,
            minHeight: 8.h,
            borderRadius: BorderRadius.circular(4.r),
            semanticsLabel: 'Download',
          )
        else
          Text(
            updates.hasFailed
                ? 'That did not work. Check your internet and try again.'
                : 'Your coins, characters and trophies are kept. If your '
                      'phone asks, allow Badminton to install apps.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.sp,
              color: updates.hasFailed ? Palette.orange : Palette.muted,
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10.r,
          runSpacing: 8.h,
          children: [
            PillButton(
              label: isDownloading
                  ? 'Downloading ${(updates.progress * 100).floor()}%'
                  : updates.stage == UpdateStage.ready
                  ? 'Install'
                  : 'Update now',
              onPressed: isDownloading ? null : updates.install,
            ),
            PillButton(
              label: isDownloading ? 'Hide' : 'Later',
              color: Palette.panelLight,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }
}

/// The installed version in small print.
class VersionLabel extends StatelessWidget {
  const VersionLabel({super.key});

  @override
  Widget build(BuildContext context) {
    final updates = AppScope.updatesOf(context);
    if (updates == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: updates,
      builder: (_, _) => Text(
        updates.installed == null
            ? ''
            : 'Version ${updates.installed!.version}',
        style: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w700,
          shadows: const [Shadow(blurRadius: 4, color: Palette.ink)],
        ),
      ),
    );
  }
}

/// The installed version, with a way to look for a newer one.
class VersionTile extends StatelessWidget {
  const VersionTile(this.updates, {super.key});

  final Updates updates;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: updates,
    builder: (context, _) => ListTile(
      title: Text('Version ${updates.installed?.version ?? ''}'),
      subtitle: Text(switch (updates.stage) {
        UpdateStage.checking => 'Looking for a new version',
        UpdateStage.current => 'You have the newest version',
        UpdateStage.unknown =>
          updates.hasFailed
              ? 'Could not check. Is there internet?'
              : 'Not checked yet',
        _ => 'Version ${updates.release!.version} is ready to download',
      }),
      trailing: updates.release == null
          ? TextButton(onPressed: updates.check, child: const Text('Check'))
          : const UpdateButton(),
    ),
  );
}
