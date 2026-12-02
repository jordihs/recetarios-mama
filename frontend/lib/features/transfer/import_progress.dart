import 'package:flutter/material.dart';

/// Runs [work] behind a dialog with a spinner and [label] that the user can't
/// dismiss, so a long import doesn't look like a frozen app. The dialog closes
/// when [work] ends, whether it succeeds or throws; its result or error is
/// passed on.
Future<T> showImportProgress<T>(
  BuildContext context,
  String label,
  Future<T> Function() work,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 24),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    ),
  );
  try {
    return await work();
  } finally {
    navigator.pop();
  }
}
