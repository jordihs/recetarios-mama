import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:recetarios/app/router.dart';
import 'package:recetarios/features/transfer/opened_files.dart';
import 'package:recetarios/l10n/app_localizations.dart';

class RecetariosApp extends StatelessWidget {
  RecetariosApp({super.key});

  final _navigatorKey = GlobalKey<NavigatorState>();
  late final _router = buildRouter(navigatorKey: _navigatorKey);

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Recetarios de mamá',
      routerConfig: _router,
      // Files opened from the OS are imported over whatever screen is open.
      builder: (context, child) => OpenedFilesHandler(
        router: _router,
        navigatorKey: _navigatorKey,
        child: child!,
      ),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8D6E63)),
        useMaterial3: true,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
    );
  }
}
