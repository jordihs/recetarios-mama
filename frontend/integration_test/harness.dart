// Shared harness for the end-to-end suite. Every journey runs the real app
// (real database, router, screens) against its own throwaway data folder,
// never the user's library, with OS dialogs replaced by
// FakePlatformServices.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:recetarios/app/platform_services.dart';
import 'package:recetarios/data/local/app_database.dart';
import 'package:recetarios/data/local/local_repository.dart';
import 'package:recetarios/main.dart' as app;

import '../test/helpers/fake_platform_services.dart';

class AppHarness {
  AppHarness._(this.tester, this.dataDir, this.platform);

  final WidgetTester tester;
  final String dataDir;
  final FakePlatformServices platform;
  AppDatabase? _db;

  /// Creates a fresh data folder under the system temp directory and starts
  /// the app on it. With [realPlatform] the OS dialogs are left in place
  /// (Android tests driving the real document picker with Patrol); [platform]
  /// is then an unused fake.
  static Future<AppHarness> start(WidgetTester tester, {bool realPlatform = false}) async {
    final dir = await Directory.systemTemp.createTemp('recetarios_e2e_');
    // Guard: never run against anything but a temp folder.
    assert(p.isWithin(Directory.systemTemp.path, dir.path));
    final fake = FakePlatformServices();
    if (!realPlatform) fake.install();
    final h = AppHarness._(tester, dir.path, fake);
    addTearDown(h._dispose);
    await h._boot();
    return h;
  }

  Future<void> _boot() async {
    _db = await app.bootstrap(dataDir: dataDir);
    expect(_db, isNotNull, reason: 'database failed to open');
    await settle();
  }

  /// Simulates closing and reopening the app on the same data folder.
  Future<void> restart() async {
    await _db?.close();
    _db = null;
    await _boot();
  }

  Future<void> _dispose() async {
    await _db?.close();
    PlatformServices.reset();
    try {
      await Directory(dataDir).delete(recursive: true);
    } catch (_) {}
  }

  /// Direct access to the data layer, for seeding test data. Call [restart]
  /// afterwards so the UI picks it up.
  LocalRepository get repo => LocalRepository(_db!);

  /// A fresh folder for files the test writes (exports, PDFs).
  Future<String> outputDir() async =>
      (await Directory(p.join(dataDir, 'out')).create(recursive: true)).path;

  /// Pumps until animations settle and pending database work has had time
  /// to land (pumpAndSettle alone returns while awaiting real I/O).
  Future<void> settle() async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  /// Waits (real time) until [finder] matches at least one widget.
  Future<void> waitFor(Finder finder, {Duration timeout = const Duration(seconds: 20)}) async {
    final end = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) {
        final visible = find
            .byType(Text)
            .evaluate()
            .map((e) => (e.widget as Text).data)
            .whereType<String>()
            .take(40)
            .join(' | ');
        throw TestFailure('Timed out waiting for $finder\nOn screen: $visible');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  /// Pumps until [finder] matches nothing (e.g. a list item removed after an
  /// async refresh), failing after [timeout].
  Future<void> waitGone(Finder finder, {Duration timeout = const Duration(seconds: 20)}) async {
    final end = DateTime.now().add(timeout);
    while (finder.evaluate().isNotEmpty) {
      if (DateTime.now().isAfter(end)) throw TestFailure('Timed out waiting for $finder to disappear');
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  /// Like [waitFor], but if [finder] doesn't show up it scrolls the
  /// screen's vertical lists to build and reveal it (forms and lists build
  /// lazily, so off-screen widgets don't exist yet).
  Future<void> reveal(Finder finder) async {
    try {
      await waitFor(finder, timeout: const Duration(seconds: 3));
    } on TestFailure {
      final scrollables = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down);
      // Move scroll positions directly rather than dragging: a drag over an
      // embedded editor would scroll the editor, not the page.
      final states = scrollables
          .evaluate()
          .map((e) => (e as StatefulElement).state as ScrollableState)
          .toList();
      for (final state in states) {
        while (finder.evaluate().isEmpty) {
          final pos = state.position;
          if (pos.pixels >= pos.maxScrollExtent) break;
          pos.jumpTo((pos.pixels + 300).clamp(0, pos.maxScrollExtent));
          await tester.pump(const Duration(milliseconds: 50));
        }
        if (finder.evaluate().isNotEmpty) break;
      }
      await waitFor(finder, timeout: const Duration(seconds: 5));
    }
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
  }

  Future<void> tap(Finder finder) async {
    await reveal(finder);
    await tester.tap(finder.first);
    await settle();
  }

  Future<void> tapText(String text) => tap(find.text(text));
  Future<void> tapTooltip(String tooltip) => tap(find.byTooltip(tooltip));

  /// Opens the overflow (⋮) menu of the current screen's app bar (home or
  /// recipe page).
  Future<void> openAppBarMenu() =>
      tap(find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.more_vert)));

  /// Opens the ⋮ menu on the card showing [title].
  Future<void> openCardMenu(String title) => tap(find.descendant(
        of: find.ancestor(of: find.text(title), matching: find.byType(Card)).first,
        matching: find.byIcon(Icons.more_vert),
      ));

  Future<void> enterText(Finder field, String text) async {
    await waitFor(field);
    await tester.enterText(field.first, text);
    await settle();
  }

  /// Fills the title field of a book/chapter form and saves.
  Future<void> fillFormAndSave(String title) async {
    await enterText(find.byType(TextField), title);
    await tapText('Guardar');
  }

  /// Goes back one screen, like Android's back button or Esc.
  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await settle();
  }
}
