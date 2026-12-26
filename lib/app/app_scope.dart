import 'package:flutter/widgets.dart';

import '../core/game_audio.dart';
import '../core/progress.dart';
import '../core/updates.dart';

/// Gives screens the saved progress, rebuilding them when it changes.
class AppScope extends InheritedNotifier<Progress> {
  const AppScope({
    required Progress progress,
    required this.audio,
    required super.child,
    this.updates,
    super.key,
  }) : super(notifier: progress);

  final GameAudio audio;

  /// Null where the game can't update itself.
  final Updates? updates;

  static Progress progressOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static Updates? updatesOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.updates;

  static GameAudio audioOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.audio;
}
