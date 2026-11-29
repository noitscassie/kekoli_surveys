import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/intl.dart';
import 'package:kekoldi_surveys/constants/survey_state.dart';
import 'package:kekoldi_surveys/db/db.dart';
import 'package:kekoldi_surveys/models/biodiversity_survey.dart';
import 'package:kekoldi_surveys/models/sighting.dart';
import 'package:localstorage/localstorage.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initLocalStorage();
  });

  BiodiversitySurvey seedSurvey() => BiodiversitySurvey.create(
    trail: 'Ocelot',
    leaders: ['Ana'],
    scribe: 'Ben',
    participants: ['Cleo'],
    configuration: Db().getSurveyConfiguration(),
    startTemperature: '24',
  );

  testWidgets('creates a new biodiversity survey', (tester) async {
    await launchFreshApp(tester);

    await tapText(tester, 'New Biodiversity Survey');
    expect(find.text('Add New Survey'), findsOneWidget);

    // Can't submit until leader, scribe and a participant are filled in.
    FloatingActionButton fab() =>
        tester.widget(find.byType(FloatingActionButton));
    expect(fab().onPressed, isNull);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'First leader'),
      'Ana',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Scribe'), 'Ben');
    await enterTextInSection(tester, 'Add participants', 'Cleo');
    await enterTextInSection(tester, 'Start Temperature (℃)', '24');

    expect(fab().onPressed, isNotNull);
    await tapFab(tester);

    // Back on the home page with the new survey listed.
    expect(find.text('Biodiversity Surveys'), findsOneWidget);
    expect(find.text('Ocelot Survey'), findsOneWidget);
    expect(find.text('Unstarted'), findsOneWidget);

    final survey = Db().getBiodiversitySurveys().single;
    expect(survey.trail, 'Ocelot');
    expect(survey.leaders, ['Ana']);
    expect(survey.scribe, 'Ben');
    expect(survey.participants, ['Cleo']);
    expect(survey.startTemperature, '24');
    expect(survey.state, SurveyState.unstarted);
  });

  testWidgets('starts a survey and records a sighting', (tester) async {
    Db().reset();
    seedSurvey();
    await launchApp(tester);

    await tapText(tester, 'Ocelot Survey');
    await tapText(tester, 'View Survey');

    await tapText(tester, 'Start Survey');
    expect(find.text('Start Survey?'), findsOneWidget);
    await tapText(tester, 'Start');

    expect(Db().getBiodiversitySurveys().single.state, SurveyState.inProgress);

    await tapText(tester, 'Add New Sighting');
    await chooseSpecies(tester, 'Green Iguana');

    expect(find.text('Green Iguana'), findsOneWidget); // page title
    await enterTextInSection(tester, 'Quantity', '2');
    await scrollToAndTapText(tester, 'Female');
    await scrollToAndTapText(tester, 'Adult');
    await scrollToAndTapText(tester, 'Visual');
    await enterTextInSection(tester, 'Comments', 'Basking on a rock');

    await tapText(tester, 'Add Green Iguana');
    // Confirmation dialog summarises the sighting.
    expect(find.text('Add Sighting'), findsOneWidget);
    await tapText(tester, 'Add Sighting');

    // Back on the ongoing survey, with the sighting listed.
    expect(find.text('Add New Sighting'), findsOneWidget);
    expect(find.textContaining('Green Iguana'), findsWidgets);

    final sighting = Db().getBiodiversitySurveys().single.sightings.single;
    expect(sighting.species, 'Green Iguana');
    expect(sighting.data, {
      'Quantity': '2',
      'Height': Sighting.unknown,
      'Substrate': Sighting.unknown,
      'Sex': 'Female',
      'Age': 'Adult',
      'Type Of Observation': 'Visual',
      'Comments': 'Basking on a rock',
    });
  });

  testWidgets('completes a survey and shares formatted CSV', (tester) async {
    final spy = ExportPluginSpy()..install(tester);

    Db().reset();
    final survey = seedSurvey()..start();
    survey.addSighting(
      Sighting(
        species: 'Green Iguana',
        data: {
          ...survey.configuration.asAttributes,
          'Quantity': '2',
          'Sex': 'Female',
          'Age': 'Adult',
          'Type Of Observation': 'Visual',
          'Comments': 'Basking on a rock',
        },
      ),
    );
    await launchApp(tester);

    await tapText(tester, 'Ocelot Survey');
    await tapText(tester, 'View Survey');

    // Complete the survey via the tick in the app bar, then add weather.
    await tap(tester, find.byIcon(Icons.check));
    await tapText(tester, 'Complete Survey');
    await addWeather(tester, 'Sunny');

    expect(Db().getBiodiversitySurveys().single.state, SurveyState.completed);

    await tapText(tester, 'Export Data');
    await tapText(tester, 'Formatted Data');
    await tapText(tester, 'Choose Recipient');

    await tap(tester, find.byType(PopupMenuButton<String>));
    await tapText(tester, 'Share CSV File');

    expect(spy.shares, hasLength(1));
    final share = spy.shares.single;
    expect(share['subject'], startsWith('Ocelot Survey'));
    expect(share['mimeTypes'], ['text/csv']);

    final paths = List<String>.from(share['paths']);
    expect(paths.single, endsWith('/exports/ocelot_survey_${DateFormat('ddMMy').format(survey.startAt!)}.csv'));

    final rows = readCsv(paths.single);
    expect(rows.first, [
      'Species',
      'scientific name',
      'family',
      'order',
      'class',
      'IUCN status',
      'Migratory',
      'Habitat Preferred',
      '#',
      'Height',
      'Substrate',
      'Sex',
      'Adult/Juvenile',
      'Type of Obs',
      'Comments',
    ]);
    expect(rows.skip(1).toList(), [
      [
        'Green Iguana',
        '', '', '', '', '', '', '', // blank columns for the spreadsheet
        '2',
        'Unknown',
        'Unknown',
        'Female',
        'Adult',
        'Visual',
        'Basking on a rock',
      ],
    ]);
  });

  testWidgets('offers Save to Device on Android only', (tester) async {
    final spy = ExportPluginSpy()..install(tester);

    Db().reset();
    final survey = seedSurvey()..start();
    survey.addSighting(Sighting(species: 'Green Iguana', data: {
      ...survey.configuration.asAttributes,
      'Type Of Observation': 'Visual',
    }));
    survey.end();
    survey.setWeather(newWeather: 'Sunny');
    await launchApp(tester);

    await tapText(tester, 'Ocelot Survey');
    await tapText(tester, 'View Survey');
    await tapText(tester, 'Export Data');
    await tapText(tester, 'Species Only');
    await tapText(tester, 'Choose Recipient');
    await tap(tester, find.byType(PopupMenuButton<String>));

    if (!Platform.isAndroid) {
      // iOS's share sheet already has "Save to Files".
      expect(find.text('Save CSV to Device'), findsNothing);
      return;
    }

    await tapText(tester, 'Save CSV to Device');

    expect(spy.savedFiles, hasLength(1));
    expect(readCsv(spy.savedFiles.single), [
      ['Species'],
      ['Green Iguana'],
    ]);
    expect(find.text('CSV saved'), findsOneWidget);
  });
}
