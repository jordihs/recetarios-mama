import 'package:flutter/material.dart';

/// Shown while the app opens its database (app-platform: Startup feedback).
class BootSplash extends StatelessWidget {
  const BootSplash({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Iniciando la aplicación…'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown when the database cannot be opened (app-platform: Startup feedback).
class BootFailure extends StatelessWidget {
  const BootFailure({super.key, required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No se ha podido abrir la base de datos.\n$error',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
