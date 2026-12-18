import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/utils/logger.dart';
import '../../../../shared/services/pdf_upload_service.dart';
import '../../../ai/presentation/providers/ai_inspection_providers.dart';
import '../../../property_inspection/presentation/providers/inspection_providers.dart';
import '../../../property_valuation/domain/valuation_answer_validator.dart';
import '../../../property_valuation/presentation/providers/valuation_providers.dart';
import '../../../report_editing/data/report_document_uploader.dart';
import '../../../report_editing/data/report_editing_api.dart';
import '../../../report_editing/presentation/providers/desktop_edit_store_provider.dart';
import '../../data/services/export_service.dart';
import '../../data/services/report_builder.dart';
import '../../../surveys/presentation/providers/survey_lifecycle.dart';
import '../../data/services/report_data_service.dart';
import '../../domain/models/export_config.dart';
import '../../domain/models/report_structure.dart';

// ── PDF upload provider (moved from deleted pdf_export_provider.dart) ─────

final pdfUploadServiceProvider = Provider<PdfUploadService>((ref) {
  return PdfUploadService(ref.watch(apiClientProvider));
});

// ── Service providers ────────────────────────────────────────────────

final reportDataServiceProvider = Provider<ReportDataService>((ref) {
  return ReportDataService(
    inspectionRepo: ref.watch(inspectionRepositoryProvider),
    valuationRepo: ref.watch(valuationRepositoryProvider),
    surveysDao: ref.watch(surveysDaoProvider),
    mediaDao: ref.watch(mediaDaoProvider),
    signatureDao: ref.watch(signatureDaoProvider),
  );
});

/// Order and headings of a Level 3 report (assets/property_inspection/level3_report_structure.json).
final level3ReportStructureProvider = FutureProvider<ReportStructure>((ref) async {
  return ReportStructure.parse(
    await rootBundle.loadString('assets/property_inspection/level3_report_structure.json'),
  );
});

final reportBuilderProvider = Provider<ReportBuilder>((ref) {
  return ReportBuilder(
    inspectionPhraseEngine: ref.watch(inspectionPhraseEngineProvider),
    valuationPhraseEngine: ref.watch(valuationPhraseEngineProvider),
    level3Structure: ref.watch(level3ReportStructureProvider).valueOrNull,
  );
});

final exportServiceProvider = Provider<ExportService>((ref) {
  return ExportService(
    dataService: ref.watch(reportDataServiceProvider),
    builder: ref.watch(reportBuilderProvider),
    reportsDao: ref.watch(generatedReportsDaoProvider),
    uploadService: ref.watch(pdfUploadServiceProvider),
    syncManager: ref.watch(syncManagerProvider),
    aiClient: ref.watch(aiInspectionClientProvider),
    piiRedactor: ref.watch(piiRedactorProvider),
    recommendationsDao: ref.watch(surveyRecommendationsDaoProvider),
    desktopEdits: ref.watch(desktopEditStoreProvider),
    documentUploader: ReportDocumentUploader(
      api: ReportEditingApi(ref.watch(dioProvider)),
      store: ref.watch(desktopEditStoreProvider),
    ),
  );
});

// ── State ────────────────────────────────────────────────────────────

class ExportState {
  const ExportState({
    this.isExporting = false,
    this.progress,
    this.result,
    this.errorMessage,
    this.canRetry = true,
  });

  final bool isExporting;
  final ExportProgress? progress;
  final ExportResult? result;
  final String? errorMessage;

  /// False when exporting again cannot help (answers must be corrected first).
  final bool canRetry;

  bool get hasError => errorMessage != null;
  bool get isComplete => result != null;

  ExportState copyWith({
    bool? isExporting,
    ExportProgress? progress,
    ExportResult? result,
    String? errorMessage,
  }) =>
      ExportState(
        isExporting: isExporting ?? this.isExporting,
        progress: progress ?? this.progress,
        result: result ?? this.result,
        errorMessage: errorMessage ?? this.errorMessage,
      );
}

// ── Notifier ─────────────────────────────────────────────────────────

class ExportNotifier extends StateNotifier<ExportState> {
  ExportNotifier(this._ref) : super(const ExportState());

  final Ref _ref;
  bool _cancelled = false;

  /// Read the export service on demand (lazy).
  ///
  /// This is intentionally NOT passed via constructor + ref.watch because
  /// [exportServiceProvider] has a deep dependency chain (8+ providers
  /// including a FutureProvider for phrase texts).  When ANY dependency
  /// stabilises after async init — auth token loading, phrase text asset
  /// loading, database init — ref.watch would invalidate this notifier,
  /// destroying in-flight export state and causing the "Preparing..." hang
  /// on first tap after app open.  Reading on demand breaks the chain.
  ExportService get _exportService => _ref.read(exportServiceProvider);

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  void _setState(ExportState newState) {
    if (mounted) state = newState;
  }

  void _updateState(ExportState Function(ExportState) updater) {
    if (mounted) state = updater(state);
  }

  Future<String?> exportInspection(
    String surveyId, {
    ExportConfig config = const ExportConfig(),
  }) async {
    return _export(
      surveyId,
      () async {
        // Ensure phrase texts are loaded so report export uses the same
        // inspection phrase engine as the live preview pipeline.
        await _ref.read(inspectionPhraseTextsProvider.future);
        // Same for the Level 3 section order; the service is read after it, so it carries it.
        await _ref.read(level3ReportStructureProvider.future);
        return _exportService.exportInspection(
          surveyId,
          config,
          onProgress: (p) => _updateState((s) => s.copyWith(progress: p)),
        );
      },
    );
  }

  Future<String?> exportValuation(
    String surveyId, {
    ExportConfig config = const ExportConfig(),
  }) async {
    return _export(
      surveyId,
      () => _exportService.exportValuation(
        surveyId,
        config,
        onProgress: (p) => _updateState((s) => s.copyWith(progress: p)),
      ),
    );
  }

  Future<String?> _export(
    String surveyId,
    Future<ExportResult> Function() doExport,
  ) async {
    if (state.isExporting) return null;

    _cancelled = false;
    _setState(const ExportState(isExporting: true));

    try {
      final result = await doExport();
      await _ref.read(surveyLifecycleProvider).markReportGenerated(surveyId);
      if (_cancelled) return result.outputPath;

      _setState(ExportState(result: result));
      return result.outputPath;
    } catch (e) {
      AppLogger.e('Export', 'Export failed: $e');
      final hint = e.toString();
      final message = e is ValuationReportValidationException
          ? 'Please correct these answers first:\n${e.errors.join('\n')}\n\n'
              'Open each screen named above, correct it, then export again.'
          : hint.contains("won't fit") || hint.contains('exceed a page')
              ? 'Report content too large for a single page. '
                  'Please try reducing AI narrative length or splitting sections.'
              : hint.contains('Unable to download') ||
                      hint.contains('SocketException') ||
                      hint.contains('Failed host lookup')
                  ? 'The first PDF on a phone needs internet to load its fonts. '
                      'Please connect and try again, or export as DOCX.'
                  : hint.contains('timeout') || hint.contains('Timeout')
                      ? 'Export timed out. Please check your connection and try again.'
                      : hint.contains('No space') || hint.contains('storage')
                          ? 'Not enough storage space to generate the report.'
                          : 'Failed to export report. Please try again.';
      _setState(ExportState(
        errorMessage: message,
        canRetry: e is! ValuationReportValidationException,
      ));
      return null;
    } finally {
      // Guarantee loading state is reset even if _setState was skipped
      // (e.g. notifier disposed during async export).
      if (mounted && state.isExporting) {
        _setState(const ExportState(
          errorMessage: 'Export interrupted unexpectedly.',
        ));
      }
    }
  }

  void reset() => _setState(const ExportState());
}

// ── Provider ─────────────────────────────────────────────────────────

// Not autoDispose — the export is a long-running operation that must survive
// navigation transitions (bottom sheet pop → dialog mount).  The dialog calls
// reset() explicitly before each new export to ensure a clean state.
//
// Uses ref (not ref.watch(exportServiceProvider)) so the notifier is NEVER
// invalidated by upstream dependency changes during an in-flight export.
// See ExportNotifier._exportService getter for full explanation.
final exportProvider =
    StateNotifierProvider<ExportNotifier, ExportState>((ref) {
  return ExportNotifier(ref);
});
