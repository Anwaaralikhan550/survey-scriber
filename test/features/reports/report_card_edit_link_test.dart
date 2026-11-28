// Client 28 Nov 2026: "Where is the remote edit link generator in the build?" The Reports list now has it on every
// finished survey (computer button), next to the export button, and the survey's options menu says "Remote editor".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/app/router/routes.dart';
import 'package:survey_scriber/features/reports/presentation/pages/reports_page.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

Survey _survey(SurveyType type) => Survey(
      id: 's-1',
      title: '1 Test Road',
      type: type,
      status: SurveyStatus.completed,
      createdAt: DateTime(2026, 11, 28),
      address: '1 Test Road',
    );

Future<void> _pump(WidgetTester tester, Survey survey, {VoidCallback? onEdit, VoidCallback? onExport}) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ReportCard(survey: survey, onEditOnComputer: onEdit, onExport: onExport)),
    ));

void main() {
  testWidgets('a finished survey has the remote editor button with a clear tooltip', (tester) async {
    await _pump(tester, _survey(SurveyType.valuation), onEdit: () {});
    expect(find.byKey(const Key('report_edit_on_computer')), findsOneWidget);
    expect(find.byTooltip('Edit on a computer (remote editor link)'), findsOneWidget);
    expect(find.byIcon(Icons.computer_rounded), findsOneWidget);
    expect(find.byIcon(Icons.file_download_rounded), findsOneWidget, reason: 'export button still there');
  });

  testWidgets('tapping it opens the link screen, tapping export does not', (tester) async {
    var edit = 0;
    var export = 0;
    await _pump(tester, _survey(SurveyType.inspection), onEdit: () => edit++, onExport: () => export++);
    await tester.tap(find.byKey(const Key('report_edit_on_computer')));
    expect(edit, 1);
    expect(export, 0);
    await tester.tap(find.byIcon(Icons.file_download_rounded));
    expect(export, 1);
    expect(edit, 1);
  });

  testWidgets('without the callback the card has no editor button (nothing half-wired)', (tester) async {
    await _pump(tester, _survey(SurveyType.inspection));
    expect(find.byKey(const Key('report_edit_on_computer')), findsNothing);
  });

  test('the link screen path for Inspection and Valuation', () {
    expect(Routes.surveyDesktopEditingPath('s-1', valuation: true, title: '1 Test Road'),
        '/survey/s-1/desktop-editing?valuation=true&title=1+Test+Road');
    expect(Routes.surveyDesktopEditingPath('s-1', valuation: false), '/survey/s-1/desktop-editing?valuation=false');
  });
}
