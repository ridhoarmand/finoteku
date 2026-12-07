import 'package:flutter/widgets.dart';

/// Hides the keyboard and waits until it is gone (insets back to 0, at most ~600 ms).
/// Call before a form saves and leaves its screen: leaving while the keyboard is still
/// animating closed left Android's keyboard inset stuck in the app (content pushed up
/// until a restart).
Future<void> closeKeyboard(BuildContext context) async {
  FocusManager.instance.primaryFocus?.unfocus();
  for (var i = 0; i < 30; i++) {
    if (!context.mounted || MediaQuery.viewInsetsOf(context).bottom == 0) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
