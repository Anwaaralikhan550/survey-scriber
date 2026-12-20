// Client 15 Dec 2026: "I was in a building for 2.5 hours and it only recorded 22m."
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survey_scriber/shared/presentation/widgets/survey_duration_timer.dart';

const _id = 's1';
final _key = SurveyDurationTimer.accumulatedSecondsKey(_id);

Future<void> _mount(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SurveyDurationTimer(surveyId: _id))));
  await tester.pump();
}

Future<int?> _saved() async => (await SharedPreferences.getInstance()).getInt(_key);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the running count is saved while the page stays open (no pause needed for an export to read it)', (tester) async {
    await _mount(tester);
    await tester.pump(const Duration(minutes: 10));
    expect(find.text('00:10:00'), findsOneWidget);
    expect(await _saved(), 600);
    await tester.pump(const Duration(seconds: 45));
    expect(find.text('00:10:45'), findsOneWidget);
    final saved = await _saved();
    expect(saved, 630);
    expect(645 - saved!, lessThanOrEqualTo(SurveyDurationTimer.saveEverySeconds));
  });

  testWidgets('a short inactive (camera, permission dialog) does not lose time', (tester) async {
    await _mount(tester);
    await tester.pump(const Duration(seconds: 60));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 60));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('00:03:00'), findsOneWidget);
  });

  testWidgets('paused (screen locked, another app in front) stops the count and resumed carries on', (tester) async {
    await _mount(tester);
    await tester.pump(const Duration(seconds: 60));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 30));
    expect(await _saved(), 60);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('00:01:30'), findsOneWidget);
  });

  testWidgets('a restart carries on from the saved seconds and ignores the old start stamp (no days added)', (tester) async {
    final threeDaysAgo = DateTime.now().subtract(const Duration(days: 3)).millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({_key: 120, 'survey_timer_start_$_id': threeDaysAgo});
    await _mount(tester);
    expect(find.text('00:02:00'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).containsKey('survey_timer_start_$_id'), isFalse);
  });

  testWidgets('leaving the page saves the exact count', (tester) async {
    await _mount(tester);
    await tester.pump(const Duration(seconds: 47));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    await tester.pump();
    expect(await _saved(), 47);
  });
}
