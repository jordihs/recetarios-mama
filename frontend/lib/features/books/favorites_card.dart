import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:recetarios/l10n/app_localizations.dart';

/// Permanent shortcut to the Favorites section, shown above the book grid.
/// Not a grid cell — [ResponsiveCardGrid] gives every cell the same size, so
/// a genuinely half-height card has to live outside it (spec 005 research.md
/// R5). Uses the app logo instead of a cover image, and is never favoritable,
/// editable, deletable, or included in book reordering.
class FavoritesCard extends StatelessWidget {
  const FavoritesCard({super.key});

  static const double _height = 72;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/favorites'),
          child: SizedBox(
            height: _height,
            child: Row(
              children: [
                Image.asset(
                  'assets/icon/app_icon.png',
                  width: _height,
                  height: _height,
                  fit: BoxFit.cover,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.favorites,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const Icon(Icons.chevron_right),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
