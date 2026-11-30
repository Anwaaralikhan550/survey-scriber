// Temporary (client list 23 Nov 2026): one full report (every screen answered) through the REAL pipeline, PDF + Word.
// was: five coverage reports through the REAL pipeline
// (InspectionPhraseEngine -> ReportBuilder -> PdfGeneratorService).
// Scenario s ticks every checkbox except one in five, picks dropdown option (s mod n), honours conditionalOn,
// fills text fields with sample text. Writes report text, PDF, a per-sentence JSON (for t6check.py) and a coverage file.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/report_export/data/services/docx_generator_service.dart';
import 'package:survey_scriber/features/report_export/data/services/pdf_generator_service.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

const String _fontCache =
    r'C:\Users\DELL\AppData\Local\Temp\claude\C--Users-DELL--claude\cbb88d3d-2ca7-4db8-b434-9a4f047ceffa\scratchpad';
const String _out = 'tmp/client-edits-2026-11-23/valuation';
const int _scenarios = 5;

bool _term(String term, Map<String, String> a) {
  var t = term.trim();
  var neg = false;
  if (t.startsWith('!')) {
    neg = true;
    t = t.substring(1);
  }
  bool r;
  final eq = t.indexOf('=');
  if (eq > 0) {
    final id = t.substring(0, eq);
    final want = t.substring(eq + 1).split('|').map((e) => e.trim().toLowerCase());
    r = want.contains((a[id] ?? '').trim().toLowerCase());
  } else {
    final v = (a[t] ?? '').trim().toLowerCase();
    r = v.isNotEmpty && v != 'false';
  }
  return neg ? !r : r;
}

bool _visible(InspectionFieldDefinition f, Map<String, String> a) {
  final c = f.conditionalOn;
  if (c == null || c.isEmpty) return true;
  bool r;
  if (c.contains('=') || c.contains('&') || c.startsWith('!')) {
    r = c.split('&').every((t) => _term(t, a));
  } else {
    final v = (a[c] ?? '').trim();
    final want = (f.conditionalValue ?? '').trim().toLowerCase();
    r = want.isEmpty ? v.isNotEmpty && v.toLowerCase() != 'false' : v.toLowerCase() == want;
  }
  return f.conditionalMode == 'hide' ? !r : r;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(pathChannel, (call) async {
    if (call.method == 'getApplicationDocumentsDirectory') return r'E:\survey-scriber\tmp\valuation_export_app_documents';
    return null;
  });

  test('full report with the 23 Nov items, PDF and Word', () async {
    Directory(_out).createSync(recursive: true);
    final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
    final catalog = ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync());
    final builder = ReportBuilder(valuationPhraseEngine: ValuationPhraseEngine.catalog(catalog));

    // Screens whose answers are written by hand below (the client's items); everything else is filled in as in the coverage run.
    final custom = _custom();
    final screens = <InspectionNodeDefinition>[];
    for (final section in tree.sections) {
      for (final n in section.nodes) {
        if (n.type == InspectionNodeType.screen && n.fields.isNotEmpty) screens.add(n);
      }
    }
    final allAnswers = <String, Map<String, String>>{};
    final states = <String, bool>{};
    var counter = 0;
    for (final screen in screens) {
      if (custom.containsKey(screen.id)) {
        allAnswers[screen.id] = custom[screen.id]!;
        states[screen.id] = true;
        continue;
      }
      final a = <String, String>{};
      for (final f in screen.fields) {
        counter++;
        if (f.type == InspectionFieldType.label) continue;
        if (!_visible(f, a)) continue;
        switch (f.type) {
          case InspectionFieldType.checkbox:
            if (counter % 5 != 0) a[f.id] = 'true';
          case InspectionFieldType.dropdown:
            final o = f.options ?? const <String>[];
            if (o.isNotEmpty) a[f.id] = o[counter % o.length];
          case InspectionFieldType.text:
            final l = f.label.toLowerCase();
            a[f.id] = l.contains('year') ? '1965' : (l.contains('price') || l.contains('amount') ? '390500' : 'sample detail');
          case InspectionFieldType.number:
            final l = f.label.toLowerCase();
            a[f.id] = (l.contains('price') || l.contains('amount')) ? '390500' : '2';
          case InspectionFieldType.label:
            break;
        }
      }
      if (a.isNotEmpty) {
        allAnswers[screen.id] = a;
        states[screen.id] = true;
      }
    }
    allAnswers.putIfAbsent('general_details', () => {})['actv_weather'] = const String.fromEnvironment('WEATHER', defaultValue: 'Rainy');
    final survey = Survey(
      id: 'nov23',
      title: '12 Example Avenue, Anytown, AN1 2YT',
      type: SurveyType.valuation,
      status: SurveyStatus.completed,
      createdAt: DateTime(2026, 11, 24),
      address: '12 Example Avenue, Anytown, AN1 2YT',
      clientName: 'Mr & Mrs Sample Client',
    );
    final raw = V2RawReportData(
      survey: survey,
      tree: tree,
      allAnswers: allAnswers,
      screenStates: states,
      photoFilePaths: const [],
      signatureRows: const [],
    );
    final doc = builder.build(raw, const ExportConfig());
    final txt = StringBuffer('TITLE: ${doc.title}\n');
    for (final sec in doc.sections) {
      txt.writeln('\n=== SECTION ${sec.key}: ${sec.title} ===');
      for (final scr in sec.screens) {
        if (scr.phrases.isEmpty) continue;
        txt.writeln('--- ${scr.title} (${scr.screenId}) ---');
        scr.phrases.forEach(txt.writeln);
      }
    }
    File('$_out/report.txt').writeAsStringSync(txt.toString());
    final pdf = await PdfGeneratorService(const ExportConfig()).generatePdf(doc);
    File('$_out/report.pdf').writeAsBytesSync(pdf.bytes);
    final docx = await DocxGeneratorService(const ExportConfig()).generateDocx(doc);
    File('$_out/report.docx').writeAsBytesSync(docx.bytes);
    expect(File('$_out/report.pdf').existsSync(), isTrue);
  }, timeout: const Timeout(Duration(minutes: 20)));
}

/// Hand-written answers for the valuation screens in the client's list.
Map<String, Map<String, String>> _custom() => {};
