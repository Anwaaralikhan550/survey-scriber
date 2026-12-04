// Client, 3 Dec 2026 ("Where is the computer icon for remote edit link?"): the finished export dialog offers "Edit on a
// computer", which opens the page that makes the remote editor link. It is not offered on the editor page itself.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:survey_scriber/app/router/routes.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_document.dart';
import 'package:survey_scriber/features/report_export/presentation/providers/export_providers.dart';
import 'package:survey_scriber/features/report_export/presentation/widgets/export_dialog.dart';

class _Done extends ExportNotifier {
  _Done(super.ref, this.done);

  final ExportState done;

  @override
  Future<String?> exportValuation(String surveyId, {ExportConfig config = const ExportConfig()}) async {
    state = done;
    return null;
  }

  @override
  Future<String?> exportInspection(String surveyId, {ExportConfig config = const ExportConfig()}) async {
    state = done;
    return null;
  }

  @override
  void reset() {}
}

const _result = ExportResult(reportId: 'r1', surveyId: 's1', outputPath: 'report.pdf', format: ExportFormat.pdf);

/// The address the editor page was opened with (the test page prints it).
Uri _openedEditor(WidgetTester tester) {
  final text = tester.widget<Text>(find.textContaining('EDITOR ')).data!;
  return Uri.parse(text.substring('EDITOR '.length));
}

Future<void> _pump(
  WidgetTester tester, {
  ReportType type = ReportType.valuation,
  String title = 'Valuation - VL1',
  bool showEditOnComputer = true,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => ExportDialog.show(
                context,
                surveyId: 's1',
                surveyTitle: title,
                reportType: type,
                config: const ExportConfig(),
                showEditOnComputer: showEditOnComputer,
              ),
              child: const Text('open export'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/survey/:id/desktop-editing',
        builder: (_, state) => Scaffold(body: Text('EDITOR ${state.uri}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [exportProvider.overrideWith((ref) => _Done(ref, const ExportState(result: _result)))],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.tap(find.text('open export'));
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('the finished dialog has Edit on a computer next to View All Reports and Done', (tester) async {
    await _pump(tester);
    expect(find.text('Edit on a computer'), findsOneWidget);
    expect(find.byIcon(Icons.computer_rounded), findsOneWidget);
    expect(find.text('View All Reports'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('it opens the editor-link page of this survey (valuation)', (tester) async {
    await _pump(tester);
    await tester.ensureVisible(find.byKey(const Key('export_edit_on_computer')));
    await tester.tap(find.byKey(const Key('export_edit_on_computer')));
    await tester.pumpAndSettle();
    final uri = _openedEditor(tester);
    expect(uri.path, '/survey/s1/desktop-editing');
    expect(uri.queryParameters['valuation'], 'true');
    expect(uri.queryParameters['title'], 'Valuation - VL1');
    expect(find.textContaining('EDITOR /survey/s1/desktop-editing'), findsOneWidget);
    expect(Routes.surveyDesktopEditingPath('s1', valuation: true, title: 'Valuation - VL1'), uri.toString());
  });

  testWidgets('an inspection survey opens it as an inspection', (tester) async {
    await _pump(tester, type: ReportType.inspection, title: 'Inspection - FBSHB1977');
    await tester.ensureVisible(find.byKey(const Key('export_edit_on_computer')));
    await tester.tap(find.byKey(const Key('export_edit_on_computer')));
    await tester.pumpAndSettle();
    final uri = _openedEditor(tester);
    expect(uri.queryParameters['valuation'], 'false');
    expect(uri.queryParameters['title'], 'Inspection - FBSHB1977');
  });

  testWidgets('it is not offered when the dialog comes from the editor page', (tester) async {
    await _pump(tester, showEditOnComputer: false);
    expect(find.text('Edit on a computer'), findsNothing);
    expect(find.text('View All Reports'), findsOneWidget);
  });
}
