import 'package:flutter/material.dart';

/// Shows the result of an action, replacing any message still on screen,
/// so a new result is never queued behind an older one.
void showResultSnackBar(
  ScaffoldMessengerState messenger, {
  required Key key,
  required String message,
}) {
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(key: key, content: Text(message)));
}
