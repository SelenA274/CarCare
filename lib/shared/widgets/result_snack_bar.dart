import 'package:flutter/material.dart';

import '../../app/motion.dart';

/// Shows the result of an action, replacing any message still on screen,
/// so a new result is never queued behind an older one. A [success] is also
/// felt as a light vibration. Returns the message's controller, to know when
/// it closed.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showResultSnackBar(
  ScaffoldMessengerState messenger, {
  required Key key,
  required String message,
  bool success = true,
}) {
  if (success) AppHaptics.success();
  messenger.removeCurrentSnackBar();
  return messenger.showSnackBar(SnackBar(key: key, content: Text(message)));
}
