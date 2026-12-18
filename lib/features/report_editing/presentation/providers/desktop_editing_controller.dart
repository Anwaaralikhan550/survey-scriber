import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../report_export/domain/models/report_document.dart';
import '../../data/desktop_edit_store.dart';
import '../../data/photo_sync_service.dart';
import '../../data/report_archive_client.dart';
import '../../data/report_editing_api.dart';
import '../../domain/report_blocks_mapper.dart';

/// Where the owner's desktop editing stands for one survey (spec section 7 Screen H and section 12).
class DesktopEditingState {
  const DesktopEditingState({
    this.loading = true,
    this.busy = false,
    this.offline = false,
    this.error,
    this.notice,
    this.linkUrl,
    this.linkActive = false,
    this.linkExpiresAt,
    this.linkId,
    this.cloudVersion,
    this.cloudStatus,
    this.appVersion,
    this.hasEdits = false,
    this.checkedAt,
    this.review,
    this.heldBackChanges = 0,
    this.conflicts = const [],
    this.restoredFromArchive = false,
    this.retention,
  });

  final bool loading;
  final bool busy;
  final bool offline;
  final String? error;
  final String? notice;

  /// The address to share. Only present on the phone that generated it.
  final String? linkUrl;
  final bool linkActive;
  final DateTime? linkExpiresAt;
  final String? linkId;

  /// Version of the report in the cloud, and of the copy on this phone.
  final int? cloudVersion;
  final String? cloudStatus;
  final int? appVersion;

  /// Browser edits are applied to this phone's PDF/Word.
  final bool hasEdits;
  final DateTime? checkedAt;

  /// The review workflow state of the cloud report (null until it has been read).
  final ReviewInfo? review;

  /// Changes made on the phone that the cloud refused because the report was edited on a computer first (kept, not lost).
  final int heldBackChanges;

  /// After a synchronise: screens changed on the computer AND on the phone since they last agreed. The owner decides each.
  final List<ScreenConflict> conflicts;

  /// The cloud report was restored from a SurveyScriber archive.
  final bool restoredFromArchive;

  /// How long the cloud keeps this report, its reminders and any legal hold (null until read).
  final ReportRetentionInfo? retention;

  bool get hasCloudReport => cloudVersion != null;
  bool get updateAvailable => cloudVersion != null && appVersion != null && cloudVersion! > appVersion!;
  bool get finalised => cloudStatus == 'FINALISING' || cloudStatus == 'FINALISED';
  bool get linkAddressMissing => linkActive && linkUrl == null;

  DesktopEditingState copyWith({
    bool? loading,
    bool? busy,
    bool? offline,
    Object? error = _keep,
    Object? notice = _keep,
    Object? linkUrl = _keep,
    bool? linkActive,
    Object? linkExpiresAt = _keep,
    Object? linkId = _keep,
    Object? cloudVersion = _keep,
    Object? cloudStatus = _keep,
    Object? appVersion = _keep,
    bool? hasEdits,
    DateTime? checkedAt,
    Object? review = _keep,
    int? heldBackChanges,
    List<ScreenConflict>? conflicts,
    bool? restoredFromArchive,
    Object? retention = _keep,
  }) {
    return DesktopEditingState(
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      offline: offline ?? this.offline,
      error: identical(error, _keep) ? this.error : error as String?,
      notice: identical(notice, _keep) ? this.notice : notice as String?,
      linkUrl: identical(linkUrl, _keep) ? this.linkUrl : linkUrl as String?,
      linkActive: linkActive ?? this.linkActive,
      linkExpiresAt: identical(linkExpiresAt, _keep) ? this.linkExpiresAt : linkExpiresAt as DateTime?,
      linkId: identical(linkId, _keep) ? this.linkId : linkId as String?,
      cloudVersion: identical(cloudVersion, _keep) ? this.cloudVersion : cloudVersion as int?,
      cloudStatus: identical(cloudStatus, _keep) ? this.cloudStatus : cloudStatus as String?,
      appVersion: identical(appVersion, _keep) ? this.appVersion : appVersion as int?,
      hasEdits: hasEdits ?? this.hasEdits,
      checkedAt: checkedAt ?? this.checkedAt,
      review: identical(review, _keep) ? this.review : review as ReviewInfo?,
      heldBackChanges: heldBackChanges ?? this.heldBackChanges,
      conflicts: conflicts ?? this.conflicts,
      restoredFromArchive: restoredFromArchive ?? this.restoredFromArchive,
      retention: identical(retention, _keep) ? this.retention : retention as ReportRetentionInfo?,
    );
  }

  static const Object _keep = Object();
}

/// One report screen that was changed both on the computer and on the phone since they last agreed.
class ScreenConflict {
  const ScreenConflict({required this.key, required this.title});
  final String key;
  final String title;
}

class DesktopEditingController extends StateNotifier<DesktopEditingState> {
  DesktopEditingController({
    required this.surveyId,
    required this.reportType,
    required this.api,
    required this.store,
    required this.buildDocument,
    this.photos,
    this.heldBack,
    this.releaseHeldBack,
    this.archive,
    this.archiveDir,
    DateTime Function()? now,
  })  : _now = now ?? DateTime.now,
        super(const DesktopEditingState());

  final String surveyId;

  /// `L2` or `VALUATION`, as the backend names them.
  final String reportType;
  final ReportEditingApi api;
  final DesktopEditStore store;
  final ReportArchiveClient? archive;
  final Future<Directory> Function()? archiveDir;

  /// The phone's report as it would be exported right now.
  final Future<ReportDocument> Function() buildDocument;

  /// Keeps the phone's photos and the cloud's in step. Null where photos are not wanted (tests).
  final PhotoSyncService? photos;

  /// How many of this survey's changes the cloud refused (stale push), and a way to send them again. Null in tests.
  final Future<int> Function()? heldBack;
  final Future<void> Function()? releaseHeldBack;
  final DateTime Function() _now;
  Timer? _poll;
  bool _disposed = false;

  static const _cloudAhead = 'The report in SurveyScriber has changes that are not on this phone yet. Tap Synchronise first, so nothing is overwritten.';

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    super.dispose();
  }

  void _set(DesktopEditingState s) {
    if (!_disposed) state = s;
  }

  /// Poll for newer cloud versions while the screen is open (spec section 12).
  void startPolling({Duration every = const Duration(seconds: 30)}) {
    _poll?.cancel();
    _poll = Timer.periodic(every, (_) => refresh(quiet: true));
  }

  void stopPolling() => _poll?.cancel();

  /// Read what the phone and the cloud say. Network failure keeps the local picture and says so.
  Future<void> refresh({bool quiet = false}) async {
    if (!quiet) _set(state.copyWith(loading: true, error: null));
    try {
      await _refresh();
    } on Object catch (e) {
      // A background check must never throw into the timer; say so only when the user asked.
      _set(state.copyWith(loading: false, error: quiet ? state.error : 'Could not read the saved state: $e'));
    }
  }

  /// The retention state is a courtesy: when it cannot be read the page simply does not show it.
  Future<ReportRetentionInfo?> _retention() async {
    try {
      return await api.retention(surveyId);
    } on ReportEditingException {
      return state.retention;
    }
  }

  Future<void> _refresh() async {
    final record = await store.read(surveyId);
    final url = await store.vault.read(surveyId);
    final held = await heldBack?.call() ?? 0;
    var next = state.copyWith(appVersion: record.appVersion, hasEdits: record.hasEdits, linkUrl: url, loading: false, heldBackChanges: held);
    try {
      final cloud = await api.latest(surveyId);
      if (cloud == null) {
        next = next.copyWith(cloudVersion: null, cloudStatus: null, linkActive: false, linkExpiresAt: null, linkId: null, offline: false, review: null);
      } else {
        final link = await api.currentLink(surveyId);
        if (!link.active && url != null) await store.vault.write(surveyId, null);
        ReviewInfo? review = ReviewInfo(status: cloud.status, version: cloud.version);
        if (cloud.status != 'DRAFT') {
          try {
            review = await api.review(surveyId);
          } on ReportEditingException {
            /* the status from the cheap call is enough to show */
          }
        }
        next = next.copyWith(
          review: review,
          cloudVersion: cloud.version,
          cloudStatus: cloud.status,
          restoredFromArchive: cloud.restoredFromArchive,
          linkActive: link.active,
          linkId: link.linkId,
          linkExpiresAt: link.expiresAt,
          linkUrl: link.active ? url : null,
          offline: false,
          checkedAt: _now(),
          retention: await _retention(),
        );
      }
    } on ReportEditingException catch (e) {
      next = e.isNetwork ? next.copyWith(offline: true) : next.copyWith(error: e.message);
    }
    _set(next);
  }

  /// Upload this phone's report so the cloud copy matches it. Never overwrites cloud edits the phone has not seen.
  Future<CloudReportInfo> _upload() async {
    final cloud = state.cloudVersion;
    final record = await store.read(surveyId);
    if (cloud != null && record.appVersion != cloud) throw const ReportEditingException(code: 'VERSION_CONFLICT', message: _cloudAhead);
    var doc = await buildDocument();
    if (record.hasEdits) doc = ReportBlocksMapper.applyEdits(doc, record.syncedSections!);
    final up = await api.uploadSnapshot(
      surveyId,
      baseVersion: cloud == null ? null : record.appVersion,
      // A Level 3 survey is filed as L3 whatever the screen was opened with.
      reportType: reportType == 'L2' && doc.surveyMeta.isLevel3 ? 'L3' : reportType,
      sections: ReportBlocksMapper.toSections(doc),
    );
    await store.saveUploaded(surveyId, up.version, baseline: ReportBlocksMapper.screenTexts(ReportBlocksMapper.toSections(doc)));
    // File the phone's uploaded photos under report sections (only photos nobody organised yet).
    final filed = await photos?.push(surveyId, doc, up.version);
    if (filed != null) {
      await store.saveUploaded(surveyId, filed);
      return CloudReportInfo(version: filed, status: up.status, updatedAt: up.updatedAt);
    }
    return up;
  }

  /// Runs one action. Each action updates the state from the answers it already got, because the API
  /// allows only a few requests a second: no extra "read it all again" round trip afterwards.
  Future<void> _guarded(Future<void> Function() body, {String? done}) async {
    if (state.busy) return;
    _set(state.copyWith(busy: true, error: null, notice: null));
    try {
      await body();
      _set(state.copyWith(busy: false, notice: done));
    } on ReportEditingException catch (e) {
      if (e.isConflict) {
        await refresh(quiet: true);
        _set(state.copyWith(busy: false, error: _cloudAhead));
      } else if (e.code == 'INVALID_STATE') {
        await refresh(quiet: true);
        _set(state.copyWith(busy: false, error: '${e.message} The status was refreshed.'));
      } else if (e.code == 'RATE_LIMITED') {
        _set(state.copyWith(busy: false, error: 'Too many requests at once. Wait a few seconds and try again.'));
      } else if (e.isNetwork) {
        _set(state.copyWith(busy: false, offline: true, error: 'No connection to SurveyScriber. Try again when you are online.'));
      } else if (e.code == 'ACTIVE_LINK_EXISTS') {
        await refresh(quiet: true);
        _set(state.copyWith(busy: false, error: 'A link is already live for this report. Cancel it first to make a new one.'));
      } else if (e.code == 'REPORT_FINALISED') {
        await refresh(quiet: true);
        _set(state.copyWith(busy: false, error: 'This report has been finalised and can no longer be edited.'));
      } else {
        _set(state.copyWith(busy: false, error: e.message));
      }
    } catch (e) {
      _set(state.copyWith(busy: false, error: 'Something went wrong: $e'));
    }
  }

  /// Upload the report, then make the one live link for it.
  Future<void> generateLink() => _guarded(() async {
        final up = await _upload();
        _set(state.copyWith(cloudVersion: up.version, appVersion: up.version));
        final link = await api.createLink(surveyId);
        await store.vault.write(surveyId, link.url);
        _set(state.copyWith(linkActive: true, linkId: link.linkId, linkUrl: link.url, linkExpiresAt: link.expiresAt));
      }, done: 'Link created. Share it with the person who will edit the report.');

  /// Send the phone's latest wording to the cloud while a link is live.
  Future<void> updateCloudCopy() => _guarded(() async {
        final up = await _upload();
        _set(state.copyWith(cloudVersion: up.version, appVersion: up.version));
      }, done: 'The report in SurveyScriber now matches this phone.');

  Future<void> cancelLink() => _guarded(() async {
        final id = state.linkId;
        if (id == null) return;
        await api.cancelLink(surveyId, id);
        await store.vault.write(surveyId, null);
        _set(state.copyWith(linkActive: false, linkId: null, linkUrl: null, linkExpiresAt: null));
      }, done: 'Link cancelled. It no longer opens the report.');

  /// Take the cloud report, with the browser's edits, as this phone's copy (spec section 12). A screen changed on the computer AND
  /// on the phone since they last agreed is listed in [DesktopEditingState.conflicts] for the owner to decide; nothing is
  /// overwritten silently. Changes the cloud refused earlier are sent again afterwards.
  Future<void> synchronise() async {
    PhotoSyncSummary? summary;
    await _guarded(() async {
      final before = await store.read(surveyId);
      final synced = await api.sync(surveyId);
      final theirs = ReportBlocksMapper.screenTexts(synced.sections);
      final conflicts = <ScreenConflict>[];
      if (before.baseline.isNotEmpty) {
        final mine = ReportBlocksMapper.screenTexts(ReportBlocksMapper.toSections(await buildDocument()));
        final titles = {for (final s in synced.sections) s['key'] as String: '${s['title'] ?? s['key']}'};
        for (final key in theirs.keys) {
          final base = before.baseline[key];
          if (base == null) continue;
          final computerChanged = theirs[key] != base;
          final phoneChanged = mine[key] != null && mine[key] != base;
          if (computerChanged && phoneChanged && mine[key] != theirs[key]) conflicts.add(ScreenConflict(key: key, title: titles[key] ?? key));
        }
      }
      await store.saveSynced(surveyId, synced.version, synced.sections, baseline: theirs);
      await releaseHeldBack?.call();
      _set(state.copyWith(cloudVersion: synced.version, cloudStatus: synced.status, appVersion: synced.version, hasEdits: true, heldBackChanges: 0, conflicts: conflicts));
      summary = await photos?.pull(surveyId);
    }, done: 'Synchronised. Your PDF and Word reports now use the edited wording.');
    final s = summary;
    if (s != null && s.changedAnything && state.error == null) {
      _set(state.copyWith(notice: '${state.notice ?? 'Synchronised.'} Photos: ${s.describe()}.'));
    } else if (s != null && s.failed > 0 && state.error == null) {
      _set(state.copyWith(notice: '${state.notice ?? 'Synchronised.'} ${s.describe()}. Synchronise again to retry.'));
    }
  }

  /// The owner's decision for the screens in [DesktopEditingState.conflicts]: the ones in [keepMine] keep the phone's wording,
  /// the others take the computer's.
  Future<void> resolveConflicts(Set<String> keepMine) async {
    await store.saveKept(surveyId, keepMine.toList());
    final kept = keepMine.length;
    final taken = state.conflicts.length - kept;
    _set(state.copyWith(
      conflicts: const [],
      notice: 'Done. $kept screen${kept == 1 ? '' : 's'} keep your wording, $taken take${taken == 1 ? 's' : ''} the computer\'s.',
    ));
  }

  static const _approveNeedsSync = 'Synchronise first, so you approve exactly what you have read.';

  void _requireInSync() {
    if (state.updateAvailable || state.appVersion == null || state.cloudVersion == null || state.appVersion != state.cloudVersion) {
      throw const ReportEditingException(code: 'VERSION_CONFLICT', message: _approveNeedsSync);
    }
  }

  void _setReview(ReviewInfo r) => _set(state.copyWith(review: r, cloudStatus: r.status, cloudVersion: r.version));

  /// The owner's final approval of the version this phone has (spec section 14: only the owner can give it).
  Future<void> approveFinal({String? comment}) => _guarded(() async {
        _requireInSync();
        _setReview(await api.ownerApprove(surveyId, expectedVersion: state.cloudVersion!, comment: comment));
      }, done: 'Final approval given for version ${state.cloudVersion}.');

  /// Send the report back to the editors with a note saying what to change.
  Future<void> requestChanges(String comment) => _guarded(() async {
        _requireInSync();
        _setReview(await api.requestChanges(surveyId, expectedVersion: state.cloudVersion!, comment: comment));
      }, done: 'Sent back with your comment.');

  /// The owner finalises the version they approved: the report is locked and every browser link ends.
  Future<void> finaliseReport() => _guarded(() async {
        _requireInSync();
        final version = state.cloudVersion!;
        await api.finalise(surveyId, expectedVersion: version);
        _setReview(await api.review(surveyId));
        _set(state.copyWith(linkActive: false, linkId: null, linkExpiresAt: null, linkUrl: null));
        await store.vault.write(surveyId, null);
      }, done: 'The report is final. Every browser link has ended and nobody can change it unless you reopen it.');

  /// Open a final report again as a new edit round. [reason] is kept with the earlier final version.
  Future<void> reopenReport(String reason) => _guarded(() async {
        _requireInSync();
        await api.reopen(surveyId, expectedVersion: state.cloudVersion!, reason: reason.trim());
        _setReview(await api.review(surveyId));
      }, done: 'The report is open again as a draft. The earlier final version is kept.');

  /// Start again from Draft; every approval is withdrawn.
  Future<void> resetReview() => _guarded(() async {
        _requireInSync();
        _setReview(await api.resetReview(surveyId, expectedVersion: state.cloudVersion!));
      }, done: 'The report is a draft again. Earlier approvals no longer stand.');

  /// Admin or Manager: a documented legal hold. [reason] is kept with who and when; the owner is told.
  Future<void> placeLegalHold(String reason) => _guarded(() async {
        await api.placeLegalHold(surveyId, reason.trim());
        _set(state.copyWith(retention: await api.retention(surveyId)));
      }, done: 'Legal hold placed. The report will not be deleted while it stands. The owner has been told.');

  Future<void> releaseLegalHold(String reason) => _guarded(() async {
        await api.releaseLegalHold(surveyId, reason.trim());
        _set(state.copyWith(retention: await api.retention(surveyId)));
      }, done: 'Legal hold released. The normal retention rules apply again after a short grace period.');

  /// Downloads the complete archive ZIP of the report as the cloud holds it and returns the saved file's path (null when it failed;
  /// the reason is in [DesktopEditingState.error]). Downloading does not change the report or its retention period.
  Future<String?> downloadArchive() async {
    String? saved;
    await _guarded(() async {
      final client = archive;
      final dir = archiveDir;
      if (client == null || dir == null) throw const ReportEditingException(code: 'ERROR', message: 'Archive download is not available here.');
      final file = await client.download(surveyId, await dir());
      saved = file.path;
    }, done: 'The archive is ready. Keep it in your own secure storage.');
    return saved;
  }

  /// Go back to the wording the phone generates from the answers.
  Future<void> discardEdits() => _guarded(() async {
        await store.clearEdits(surveyId);
        _set(state.copyWith(hasEdits: false));
      }, done: 'Edits removed from this phone. The report is built from your answers again.');
}
