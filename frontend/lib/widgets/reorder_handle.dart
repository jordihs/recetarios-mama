import 'package:flutter/material.dart';

import 'package:recetarios/l10n/app_localizations.dart';

/// Drag handle for [ReorderableListView] rows: the usual "three lines"
/// affordance, wired to start a drag from just this icon so the rest of
/// the row (image, tap-to-open, favorite star) stays interactive.
class ReorderHandle extends StatelessWidget {
  const ReorderHandle({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ReorderableDragStartListener(
      index: index,
      child: Tooltip(
        message: l10n.reorderHandle,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Icon(Icons.drag_handle),
        ),
      ),
    );
  }
}

/// Removes the item at [oldIndex] and reinserts it at [newIndex]. Meant for
/// [ReorderableListView.onReorderItem], whose newIndex is already the final
/// target position (unlike the deprecated onReorder callback).
List<String> reorderedIds(List<String> ids, int oldIndex, int newIndex) {
  final result = [...ids];
  final moved = result.removeAt(oldIndex);
  result.insert(newIndex, moved);
  return result;
}
