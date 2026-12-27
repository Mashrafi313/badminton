import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'graphics_quality.dart';

/// What a phone says about its own graphics, to choose a quality for it.
@immutable
class PhonePower {
  const PhonePower({
    required this.hasSmoothEdges,
    this.memoryMb,
    this.isLowMemory = false,
    this.performanceClass,
    this.vulkanLevel,
  });

  static const _methods = MethodChannel('badminton/phone');

  /// Phones that only have OpenGL can't smooth edges in hardware, and are
  /// nearly always slow.
  final bool hasSmoothEdges;

  /// Null when the phone doesn't say. A bit less than on the box, as the
  /// system keeps some for itself.
  final int? memoryMb;

  /// Android itself saves memory on this phone.
  final bool isLowMemory;

  /// Android's own test of fast phones: the version whose demands the phone
  /// meets, or 0. Null on other systems.
  final int? performanceClass;

  /// What the graphics chip can do, from 0. Null on other systems.
  final int? vulkanLevel;

  static const int _tiny = 2600;
  static const int _small = 3700;
  static const int _middle = 5400;
  static const int _large = 7200;

  /// The class that the fastest phones have had since 2022.
  static const int _fastClass = 33;

  /// Asks the phone. What it can't answer stays unknown.
  static Future<PhonePower> read({required bool hasSmoothEdges}) async {
    try {
      final facts = await _methods.invokeMapMethod<String, Object?>('power');
      return PhonePower(
        hasSmoothEdges: hasSmoothEdges,
        memoryMb: facts?['memoryMb'] as int?,
        isLowMemory: facts?['isLowMemory'] as bool? ?? false,
        performanceClass: facts?['performanceClass'] as int?,
        vulkanLevel: facts?['vulkanLevel'] as int?,
      );
    } on Object catch (error) {
      debugPrint('The phone did not describe itself: $error');
      return PhonePower(hasSmoothEdges: hasSmoothEdges);
    }
  }

  /// The best quality that should run smoothly.
  GraphicsProfile get profile {
    final memory = memoryMb;
    if (isLowMemory || (memory != null && memory < _tiny)) {
      return GraphicsProfile.low;
    }
    if (!hasSmoothEdges) return GraphicsProfile.medium;
    if (memory == null) return GraphicsProfile.high;
    if (memory < _small) return GraphicsProfile.medium;
    return switch (performanceClass) {
      // Apple's chips are fast for the memory they come with.
      null => memory >= _large ? GraphicsProfile.ultra : GraphicsProfile.high,
      >= _fastClass when memory >= _large => GraphicsProfile.ultra,
      > 0 => GraphicsProfile.high,
      // Not tested by its maker, so only trust a capable chip.
      _ =>
        memory >= _middle && (vulkanLevel ?? 0) >= 1
            ? GraphicsProfile.high
            : GraphicsProfile.medium,
    };
  }
}
