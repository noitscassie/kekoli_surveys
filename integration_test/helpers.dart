import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kekoldi_surveys/db/db.dart';
import 'package:kekoldi_surveys/main.dart';
import 'package:kekoldi_surveys/widgets/form_item.dart';

/// Clears all stored data and launches the app on the home page.
///
/// NOTE: this wipes the app's local storage, so only run these tests on a
/// simulator/emulator, never on a phone with real survey data on it.
Future<void> launchFreshApp(WidgetTester tester) async {
  Db().reset();
  await launchApp(tester);
}

/// Launches the app without touching stored data, for tests that seed
/// surveys directly before opening the app.
Future<void> launchApp(WidgetTester tester) async {
  // The integration test binding doesn't register the fake keyboard that
  // enterText uses, which breaks text entry outside debug (e.g. --profile).
  if (!tester.testTextInput.isRegistered) tester.testTextInput.register();
  await tester.pumpWidget(const KekoldiSurveys());
  await tester.pumpAndSettle();
}

/// Records calls to the native plugins used when exporting, so the tests can
/// inspect the CSV that would have been shared/emailed without actually
/// leaving the app.
class ExportPluginSpy {
  static const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
  static const _saveFileChannel =
      MethodChannel('com.kekoldi_surveys/save_file');
  static const _emailChannel = MethodChannel('flutter_email_sender');

  final List<Map<String, dynamic>> shares = [];
  final List<String> savedFiles = [];
  final List<Map<String, dynamic>> sentEmails = [];

  void install(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(_shareChannel, (call) async {
      shares.add(Map<String, dynamic>.from(call.arguments as Map));
      return 'success';
    });

    // Android's "Save to device" picker: pretend the user picked a location.
    messenger.setMockMethodCallHandler(_saveFileChannel, (call) async {
      savedFiles.add(call.arguments['path'] as String);
      return true;
    });

    messenger.setMockMethodCallHandler(_emailChannel, (call) async {
      sentEmails.add(Map<String, dynamic>.from(call.arguments as Map));
      return null;
    });

    addTearDown(() {
      messenger.setMockMethodCallHandler(_shareChannel, null);
      messenger.setMockMethodCallHandler(_saveFileChannel, null);
      messenger.setMockMethodCallHandler(_emailChannel, null);
    });
  }
}

/// Reads a CSV file written by the app and parses it into rows.
List<List<String>> readCsv(String path) {
  final contents = File(path).readAsStringSync();

  return const CsvToListConverter(shouldParseNumbers: false, eol: '\r\n')
      .convert(contents)
      .map((row) => row.map((cell) => cell.toString()).toList())
      .toList();
}

Finder get _pageScrollable => find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

/// Scrolls the page's list until [finder] is roughly in the middle of the
/// screen, clear of the fading overlays at the top and bottom of lists.
Future<void> scrollIntoView(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 150, scrollable: _pageScrollable);
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) =>
    tap(tester, find.text(text));

Future<void> tapFab(WidgetTester tester) =>
    tap(tester, find.byType(FloatingActionButton));

/// Taps an option (radio button, list item...) after scrolling it into view.
Future<void> scrollToAndTapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await scrollIntoView(tester, finder);
  await tap(tester, finder);
}

/// The [index]th text field inside the form section titled [label].
Finder fieldInSection(String label, {int index = 0}) => find
    .descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(FormItem)),
      matching: find.byType(TextFormField),
    )
    .at(index);

Future<void> enterTextInSection(
  WidgetTester tester,
  String label,
  String text, {
  int index = 0,
}) async {
  // Bring the section heading into view first so the section gets built.
  await scrollIntoView(tester, find.text(label));
  final field = fieldInSection(label, index: index);
  await scrollIntoView(tester, field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

/// Searches for [species] on the species selector page and picks it.
Future<void> chooseSpecies(WidgetTester tester, String species) async {
  await tester.enterText(find.byType(TextField).first, species);
  await tester.pumpAndSettle();
  await tap(
    tester,
    find.descendant(of: find.byType(ListTile), matching: find.text(species)),
  );
}

/// Fills in and saves the weather page shown at the end of a survey.
Future<void> addWeather(WidgetTester tester, String description) async {
  expect(find.text('Weather Information'), findsOneWidget);
  await enterTextInSection(tester, 'Description', description);
  await tapFab(tester);
}
