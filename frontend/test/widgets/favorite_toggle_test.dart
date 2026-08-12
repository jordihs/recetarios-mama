import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recetarios/app/providers.dart';
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/favorite_toggle.dart';

Widget _wrap(Widget child, {Set<String> favoriteRecipeIds = const {}}) {
  return ProviderScope(
    overrides: [
      favoriteRecipeIdsProvider.overrideWith((ref) async => favoriteRecipeIds),
      favoriteChapterIdsProvider.overrideWith((ref) async => favoriteRecipeIds),
    ],
    child: MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('renders outline icon when the item is not a favorite', (tester) async {
    await tester.pumpWidget(
      _wrap(const FavoriteToggle(id: 'r1', kind: FavoriteKind.recipe)),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsNothing);
  });

  testWidgets('renders filled icon when the item is already a favorite', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const FavoriteToggle(id: 'r1', kind: FavoriteKind.recipe),
        favoriteRecipeIds: {'r1'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsNothing);
  });

  testWidgets('two toggles watching the same id render the same state', (tester) async {
    await tester.pumpWidget(
      _wrap(
        Column(children: const [
          FavoriteToggle(id: 'c1', kind: FavoriteKind.chapter),
          FavoriteToggle(id: 'c1', kind: FavoriteKind.chapter),
        ]),
        favoriteRecipeIds: {'c1'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.favorite), findsNWidgets(2));
    expect(find.byIcon(Icons.favorite_border), findsNothing);
  });

  testWidgets('tooltip offers to add when not yet a favorite', (tester) async {
    await tester.pumpWidget(
      _wrap(const FavoriteToggle(id: 'r1', kind: FavoriteKind.recipe)),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Añadir a favoritos'), findsOneWidget);
  });

  testWidgets('tooltip offers to remove when already a favorite', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const FavoriteToggle(id: 'r1', kind: FavoriteKind.recipe),
        favoriteRecipeIds: {'r1'},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
  });
}
