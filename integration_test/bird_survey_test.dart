import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kekoldi_surveys/constants/survey_state.dart';
import 'package:kekoldi_surveys/db/db.dart';
import 'package:kekoldi_surveys/models/bird_survey.dart';
import 'package:kekoldi_surveys/models/bird_survey_segment.dart';
import 'package:kekoldi_surveys/models/sighting.dart';
import 'package:kekoldi_surveys/models/survey_configuration.dart';
import 'package:localstorage/localstorage.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initLocalStorage();
  });

  // The default '1 - 5' trail.
  const pointNames = ['1', '2', '3', '4', '5'];

  BirdSurvey seedPointCount() => BirdSurvey.create(
    trail: '1 - 5',
    leaders: ['Ana'],
    scribe: 'Ben',
    participants: ['Cleo'],
    type: BirdSurveyType.pointCount,
    segments: [for (final name in pointNames) BirdSurveySegment(name: name)],
    configuration: defaultBirdPointCountSurveyConfiguration,
    startTemperature: '22',
  );

  Future<void> openSurveyFromHome(WidgetTester tester) async {
    await tapText(tester, 'Birds');
    await tapText(tester, 'Bird Point Count 1 - 5');
    await tapText(tester, 'View Point Count');
  }

  testWidgets('creates a new bird point count survey', (tester) async {
    await launchFreshApp(tester);

    await tapText(tester, 'Birds');
    await tapText(tester, 'New Bird Survey');

    FloatingActionButton fab() =>
        tester.widget(find.byType(FloatingActionButton));
    expect(fab().onPressed, isNull);

    // The trail dropdown defaults to the first trail ('1 - 5').
    await scrollToAndTapText(tester, 'Point Count');
    await enterTextInSection(tester, 'Add Leader(s)', 'Ana');
    await enterTextInSection(tester, 'Add Scribe', 'Ben');
    await enterTextInSection(tester, 'Add Participants', 'Cleo');
    await enterTextInSection(tester, 'Start Temperature (℃)', '22');

    expect(fab().onPressed, isNotNull);
    await tapFab(tester);

    // Lands back on the Birds tab with the survey listed.
    expect(find.text('Bird Surveys'), findsOneWidget);
    expect(find.text('Bird Point Count 1 - 5'), findsOneWidget);

    final survey = Db().getBirdSurveys().single;
    expect(survey.type, BirdSurveyType.pointCount);
    expect(survey.trail, '1 - 5');
    expect(survey.leaders, ['Ana']);
    expect(survey.scribe, 'Ben');
    expect(survey.participants, ['Cleo']);
    expect(survey.startTemperature, '22');
    expect(survey.segments.map((s) => s.name), pointNames);
    expect(
      survey.segments.map((s) => s.state),
      everyElement(SurveyState.unstarted),
    );
  });

  testWidgets('starts a point, records a bird and completes the point', (
    tester,
  ) async {
    Db().reset();
    seedPointCount();
    await launchApp(tester);
    await openSurveyFromHome(tester);

    await tapText(tester, 'Start Next Point');
    expect(find.text('Start Next Point?'), findsOneWidget);
    await tapText(tester, 'Start Point');

    expect(
      Db().getBirdSurveys().single.segments.first.state,
      SurveyState.inProgress,
    );

    await tapText(tester, 'Add New Bird');
    await chooseSpecies(tester, 'Keel-billed Toucan');
    await scrollToAndTapText(tester, 'Less than 30m');
    await tapText(tester, 'Add Keel-billed Toucan');
    await tapText(tester, 'Add Sighting');

    // Back on the ongoing point with the bird listed.
    expect(find.text('Add New Bird'), findsOneWidget);
    expect(find.textContaining('Keel-billed Toucan'), findsWidgets);

    // Complete the point via the tick in the app bar.
    await tap(tester, find.byIcon(Icons.check));
    await tapText(tester, 'Complete Point');

    // Back on the survey overview; point 1 done, point 2 next.
    expect(find.text('Point Count 1 - Completed'), findsOneWidget);
    expect(find.text('1 observations, 1 unique species'), findsOneWidget);
    expect(find.text('Start Next Point'), findsOneWidget);

    final survey = Db().getBirdSurveys().single;
    final point1 = survey.segments.first;
    expect(point1.state, SurveyState.completed);
    expect(point1.sightings.single.species, 'Keel-billed Toucan');
    expect(point1.sightings.single.data, {'Distance': 'Less than 30m'});
    expect(
      survey.segments.skip(1).map((s) => s.state),
      everyElement(SurveyState.unstarted),
    );
  });

  testWidgets('exports a completed point count survey as CSV by email', (
    tester,
  ) async {
    final spy = ExportPluginSpy()..install(tester);

    Db().reset();
    final survey = seedPointCount();
    for (final segment in survey.segments) {
      segment.start(survey);
      if (segment.name == '1') {
        segment.addSighting(
          Sighting(
            species: 'Keel-billed Toucan',
            data: {'Distance': 'Less than 30m'},
          ),
        );
      }
      if (segment.name == '3') {
        segment.addSighting(
          Sighting(species: 'Bananaquit', data: {'Distance': 'Flyover'}),
        );
      }
      segment.end(survey);
    }
    await launchApp(tester);
    await openSurveyFromHome(tester);

    // With every point done, the next step is weather, then export.
    await tapText(tester, 'Add Weather');
    await addWeather(tester, 'Overcast');
    expect(Db().getBirdSurveys().single.weather, 'Overcast');

    await tapText(tester, 'Export Data');
    await tapText(tester, 'Formatted Data');
    await tapText(tester, 'Choose Recipient');

    await tester.enterText(find.byType(TextFormField), 'surveys@example.com');
    await tester.pumpAndSettle();
    await tapText(tester, 'Send Email');

    expect(spy.sentEmails, hasLength(1));
    final email = spy.sentEmails.single;
    expect(email['recipients'], ['surveys@example.com']);
    expect(email['subject'], startsWith('Bird Point Count 1 - 5'));
    expect(email['body'], contains('The weather was overcast.'));

    final attachments = List<String>.from(email['attachment_paths']);
    expect(attachments, hasLength(1));

    final rows = readCsv(attachments.single);
    expect(rows.first, [
      'Point Number',
      'Point Start time',
      'Species',
      'scientific name',
      'family',
      'order',
      'class',
      'IUCN status',
      'Migratory',
      'Preferred Habitat Category',
      '0-3 Mins Less than 30',
      '0-3 Mins More than30',
      '0-3 Mins Flyover',
      '3+ Mins Less than 30',
      '3+ Mins more than 30',
      '3+ Mins Flyover',
    ]);

    final dataRows = rows.skip(1).toList();
    expect(dataRows, hasLength(2));

    // Point, species and the 0-3 minute distance counts.
    String summarise(List<String> row) =>
        [row[0], row[2], ...row.sublist(10)].join('|');
    expect(dataRows.map(summarise), [
      '1|Keel-billed Toucan|1|||||',
      '3|Bananaquit|||1|||',
    ]);

    // Email sending returns to the Birds tab of the home page.
    expect(find.text('Bird Surveys'), findsOneWidget);
  });
}
