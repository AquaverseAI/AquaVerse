import 'package:flutter/services.dart';

/// What the hand feels. Few and always the same, so that each means something:
/// with wet hands or in the sun, the farmer may not look at the screen. The
/// phone's own touch-feedback setting decides whether any of it is felt.
enum Haptic {
  /// Another tab, chip or page.
  select,

  /// A button that starts something.
  press,

  /// It is done: saved, signed in, sent.
  success,

  /// It did not work.
  failure;

  void play() => switch (this) {
        select => HapticFeedback.selectionClick(),
        press => HapticFeedback.lightImpact(),
        success => HapticFeedback.successNotification(),
        failure => HapticFeedback.errorNotification(),
      }
          .ignore();

  /// [action] with this feeling, or null when there is no action.
  VoidCallback? on(VoidCallback? action) => action == null
      ? null
      : () {
          play();
          action();
        };
}
