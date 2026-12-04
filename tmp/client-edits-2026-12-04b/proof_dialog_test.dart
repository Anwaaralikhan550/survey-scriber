// Not part of the suite: renders the real finished-export dialog (with "Edit on a computer") to a PNG for the proof pack.
//   flutter test tmp/client-edits-2026-12-04b/proof_dialog_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await loader.load();
}

void main() {
  const fonts = 'C:/Users/DELL/flutter/bin/cache/artifacts/material_fonts';
  final out = Directory('tmp/client-edits-2026-12-04b/proof')..createSync(recursive: true);

  Future<void> render(WidgetTester tester, String name, {required ReportType type, required String title, required ExportFormat format}) async {
    await _font('Roboto', ['$fonts/roboto-regular.ttf', '$fonts/roboto-medium.ttf', '$fonts/roboto-bold.ttf']);
    await _font('MaterialIcons', ['$fonts/materialicons-regular.otf']);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final shot = GlobalKey();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => ExportDialog.show(
                    context,
                    surveyId: 's1',
                    surveyTitle: title,
                    reportType: type,
                    config: const ExportConfig(),
                    showEditOnComputer: true,
                  ),
                  child: const Text('open export'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          exportProvider.overrideWith(
            (ref) => _Done(ref, ExportState(result: ExportResult(reportId: 'r1', surveyId: 's1', outputPath: 'report.${format == ExportFormat.docx ? 'docx' : 'pdf'}', format: format))),
          ),
        ],
        child: RepaintBoundary(key: shot, child: MaterialApp.router(routerConfig: router, theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto', colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B3A5C), primary: const Color(0xFF1B3A5C))), debugShowCheckedModeBanner: false)),
      ),
    );
    await tester.tap(find.text('open export'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.text('Edit on a computer'), findsOneWidget);
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(shot));
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('${out.path}/$name.png').writeAsBytesSync(bytes!);
  }

  testWidgets('Inspection report: the dialog the client looked at, now with Edit on a computer', (tester) async {
    await render(tester, 'D01_export_dialog_edit_on_computer_inspection', type: ReportType.inspection, title: 'Inspection - FBSHB1977', format: ExportFormat.docx);
  });

  testWidgets('Valuation report', (tester) async {
    await render(tester, 'D02_export_dialog_edit_on_computer_valuation', type: ReportType.valuation, title: 'Valuation - VL1433', format: ExportFormat.pdf);
  });
}
