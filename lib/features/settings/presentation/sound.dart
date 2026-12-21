import 'dart:async';

import 'package:flutter/services.dart';

/// نغمة قصيرة على الإجابة: نغمة النظام للصح، وتنبيه للغلط.
///
/// The old game played two tones, one for a right answer and one for a wrong
/// one, and had a switch to turn them off. The app uses the phone's own system
/// sounds, so there is no audio file to ship and it works on every device.
///
/// A device with no sound channel must never break the round, so both calls
/// swallow their own errors: the answer matters more than the tone.
void playAnswerTone({required bool soundOn, required bool correct}) {
  if (!soundOn) return;
  unawaited(
    SystemSound.play(correct ? SystemSoundType.click : SystemSoundType.alert)
        .catchError((Object _) {}),
  );
  if (!correct) {
    unawaited(HapticFeedback.mediumImpact().catchError((Object _) {}));
  }
}
