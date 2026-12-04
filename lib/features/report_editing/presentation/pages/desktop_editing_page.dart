import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../report_export/domain/models/report_document.dart';
import '../../../report_export/presentation/widgets/export_bottom_sheet.dart';
import '../../data/report_editing_api.dart';
import '../providers/desktop_editing_controller.dart';
import '../providers/desktop_editing_providers.dart';

/// Owner screen for desktop editing (spec section 7 Screen H): make, copy, share and cancel the edit link,
/// see the cloud and phone versions, and synchronise the browser's edits into this phone's reports.
class DesktopEditingPage extends ConsumerStatefulWidget {
  const DesktopEditingPage({required this.surveyId, required this.isValuation, this.surveyTitle = 'Survey', this.canManageHold = false, super.key});

  /// Admin and Manager may place and release a legal hold.
  final bool canManageHold;
  final String surveyId;
  final bool isValuation;
  final String surveyTitle;

  @override
  ConsumerState<DesktopEditingPage> createState() => _DesktopEditingPageState();
}

class _DesktopEditingPageState extends ConsumerState<DesktopEditingPage> with WidgetsBindingObserver {
  late final DesktopEditingArgs _args = DesktopEditingArgs(surveyId: widget.surveyId, isValuation: widget.isValuation);
  bool _conflictDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = ref.read(desktopEditingProvider(_args).notifier);
      c.refresh();
      c.startPolling();
    });
    ref.listenManual(desktopEditingProvider(_args), (previous, next) {
      if (next.conflicts.isNotEmpty && !_conflictDialogOpen) _askAboutConflicts(next.conflicts);
    });
  }

  /// After a synchronise: screens changed on the computer and on the phone since they last agreed. The owner decides each one.
  Future<void> _askAboutConflicts(List<ScreenConflict> conflicts) async {
    _conflictDialogOpen = true;
    final keep = await showDialog<Set<String>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _ConflictDialog(conflicts: conflicts),
    );
    _conflictDialogOpen = false;
    if (keep != null && mounted) await ref.read(desktopEditingProvider(_args).notifier).resolveConflicts(keep);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.read(desktopEditingProvider(_args).notifier).refresh(quiet: true);
  }

  static String _when(DateTime d) {
    final l = d.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h = l.hour.toString().padLeft(2, '0');
    final m = l.minute.toString().padLeft(2, '0');
    return '${l.day} ${months[l.month - 1]} $h:$m';
  }

  static String _left(DateTime to, DateTime now) {
    final d = to.difference(now);
    if (d.isNegative) return 'expired';
    if (d.inHours >= 24) return '${d.inDays}d ${d.inHours % 24}h left';
    if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m left';
    return '${d.inMinutes}m left';
  }

  Future<void> _confirmCancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel the link?'),
        content: const Text('The link stops working at once, for everyone who has it. Changes already saved stay in the report.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep link')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel link'),
          ),
        ],
      ),
    );
    if (ok ?? false) await ref.read(desktopEditingProvider(_args).notifier).cancelLink();
  }

  Future<void> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove the edited wording?'),
        content: const Text('Your PDF and Word reports go back to the wording the app writes from your answers. The report in SurveyScriber is not changed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok ?? false) await ref.read(desktopEditingProvider(_args).notifier).discardEdits();
  }

  Future<void> _confirmApprove() async {
    final version = ref.read(desktopEditingProvider(_args)).cloudVersion;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Give final approval to version $version?'),
        content: const Text('You approve exactly the version this phone has. Only you can do this. If anyone changes the report afterwards, the approval no longer stands.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not yet')),
          FilledButton(key: const Key('confirm_approve'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Approve')),
        ],
      ),
    );
    if (ok ?? false) await ref.read(desktopEditingProvider(_args).notifier).approveFinal();
  }

  Future<void> _askChanges() async {
    final comment = await showDialog<String>(context: context, builder: (ctx) => const _ChangesDialog());
    if (comment != null) await ref.read(desktopEditingProvider(_args).notifier).requestChanges(comment);
  }

  Future<void> _confirmFinalise() async {
    final version = ref.read(desktopEditingProvider(_args)).cloudVersion;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Finalise version $version?'),
        content: const Text('The report is locked. Every browser link ends at once and nobody can change the report unless you reopen it. Your PDF and Word reports are made from this version.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not yet')),
          FilledButton(key: const Key('confirm_finalise'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Finalise')),
        ],
      ),
    );
    if (ok ?? false) await ref.read(desktopEditingProvider(_args).notifier).finaliseReport();
  }

  Future<void> _askReopen() async {
    final reason = await showDialog<String>(context: context, builder: (ctx) => const _ReopenDialog());
    if (reason != null) await ref.read(desktopEditingProvider(_args).notifier).reopenReport(reason);
  }

  Future<void> _askHold({required bool release}) async {
    final reason = await showDialog<String>(context: context, builder: (ctx) => _HoldDialog(release: release));
    if (reason == null || !mounted) return;
    final c = ref.read(desktopEditingProvider(_args).notifier);
    await (release ? c.releaseLegalHold(reason) : c.placeLegalHold(reason));
  }

  Future<void> _downloadArchive() async {
    final path = await ref.read(desktopEditingProvider(_args).notifier).downloadArchive();
    if (path == null || !mounted) return;
    await Share.shareXFiles([XFile(path, mimeType: 'application/zip')], subject: 'Archive: ${widget.surveyTitle}');
  }

  void _export(String title) => ExportBottomSheet.show(
        context,
        surveyId: widget.surveyId,
        surveyTitle: title,
        reportType: widget.isValuation ? ReportType.valuation : ReportType.inspection,
        showEditOnComputer: false,
      );

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start the review again?'),
        content: const Text('The report goes back to Draft and every approval is withdrawn. Nothing is deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep as it is')),
          FilledButton(key: const Key('confirm_reset'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Back to Draft')),
        ],
      ),
    );
    if (ok ?? false) await ref.read(desktopEditingProvider(_args).notifier).resetReview();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(desktopEditingProvider(_args));
    final c = ref.read(desktopEditingProvider(_args).notifier);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();

    Widget card(List<Widget> children) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: AppSpacing.borderRadiusLg,
            border: Border.all(color: scheme.outlineVariant.withOpacity(0.5)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        );

    final linkLive = s.linkActive && (s.linkExpiresAt == null || s.linkExpiresAt!.isAfter(now));

    return Scaffold(
      appBar: AppBar(title: const Text('Edit on a computer')),
      body: s.loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => c.refresh(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(widget.surveyTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    'Make a private link that opens this report in a browser. Whoever has the link can edit the wording and ratings until it expires. You stay in charge: you can cancel it, and you decide when the report is final.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  if (s.offline)
                    _Banner(icon: Icons.cloud_off_rounded, color: scheme.errorContainer, onColor: scheme.onErrorContainer, text: 'You are offline. What you see may be out of date.'),
                  if (s.error != null) _Banner(icon: Icons.error_outline_rounded, color: scheme.errorContainer, onColor: scheme.onErrorContainer, text: s.error!, key: const Key('error_banner')),
                  if (s.notice != null) _Banner(icon: Icons.check_circle_outline_rounded, color: scheme.primaryContainer, onColor: scheme.onPrimaryContainer, text: s.notice!, key: const Key('notice_banner')),
                  card([
                    Text('Versions', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    _Row('In SurveyScriber', s.cloudVersion == null ? 'Not sent yet' : 'Version ${s.cloudVersion}'),
                    _Row('On this phone', s.appVersion == null ? 'Not sent yet' : 'Version ${s.appVersion}'),
                    if (s.finalised) const _Row('Report', 'Finalised'),
                    if (s.restoredFromArchive) const _Row('History', 'Restored from archive', key: Key('restored_row')),
                    if (s.heldBackChanges > 0) ...[
                      const SizedBox(height: 8),
                      _Banner(
                        key: const Key('held_back_banner'),
                        icon: Icons.pause_circle_outline_rounded,
                        color: scheme.errorContainer,
                        onColor: scheme.onErrorContainer,
                        text: '${s.heldBackChanges} of your changes to this report were not sent, because it was edited on a computer first. '
                            'Nothing is lost. Tap Synchronise to take those edits; your changes are then sent.',
                      ),
                    ],
                    if (s.updateAvailable) ...[
                      const SizedBox(height: 8),
                      _Banner(
                        key: const Key('update_banner'),
                        icon: Icons.sync_rounded,
                        color: scheme.tertiaryContainer,
                        onColor: scheme.onTertiaryContainer,
                        text: 'A newer version (${s.cloudVersion}) was saved from the editor. This phone has version ${s.appVersion}.',
                      ),
                    ],
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      key: const Key('synchronise'),
                      onPressed: s.busy || !s.hasCloudReport ? null : c.synchronise,
                      icon: const Icon(Icons.sync_rounded),
                      label: Text(s.updateAvailable ? 'Synchronise (version ${s.cloudVersion})' : 'Synchronise'),
                    ),
                    if (s.hasEdits) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.edit_note_rounded, size: 18, color: scheme.primary),
                          const SizedBox(width: 6),
                          const Expanded(child: Text('Your PDF and Word reports use the edited wording.')),
                        ],
                      ),
                      TextButton(key: const Key('discard_edits'), onPressed: s.busy ? null : _confirmDiscard, child: const Text('Remove edited wording')),
                    ],
                  ]),
                  const SizedBox(height: 12),
                  if (s.review != null)
                    card([
                      Text('Review', key: const Key('review_card'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      _ReviewSummary(review: s.review!, appVersion: s.appVersion),
                      if (!s.review!.finalised) ...[
                        const SizedBox(height: 12),
                        if (s.updateAvailable || s.appVersion != s.cloudVersion)
                          const Text('Synchronise first, so you approve exactly what you have read.', key: Key('approve_needs_sync')),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (!s.review!.ownerApproved)
                              FilledButton.icon(
                                key: const Key('approve_final'),
                                onPressed: s.busy || s.updateAvailable || s.appVersion != s.cloudVersion ? null : _confirmApprove,
                                icon: const Icon(Icons.verified_rounded),
                                label: const Text('Give final approval'),
                              ),
                            if (s.review!.ownerApproved)
                              FilledButton.icon(
                                key: const Key('finalise_report'),
                                onPressed: s.busy || s.updateAvailable || s.appVersion != s.cloudVersion ? null : _confirmFinalise,
                                icon: const Icon(Icons.lock_rounded),
                                label: const Text('Finalise report'),
                              ),
                            if (s.review!.status != 'DRAFT')
                              OutlinedButton.icon(
                                key: const Key('request_changes'),
                                onPressed: s.busy || s.updateAvailable || s.appVersion != s.cloudVersion ? null : _askChanges,
                                icon: const Icon(Icons.reply_rounded),
                                label: const Text('Send back'),
                              ),
                            if (s.review!.status != 'DRAFT')
                              OutlinedButton.icon(
                                key: const Key('reset_review'),
                                onPressed: s.busy || s.updateAvailable || s.appVersion != s.cloudVersion ? null : _confirmReset,
                                icon: const Icon(Icons.restart_alt_rounded),
                                label: const Text('Back to Draft'),
                              ),
                          ],
                        ),
                      ],
                      if (!s.finalised && s.review!.rounds.any((r) => r.reopenedAt != null)) ...[
                        const SizedBox(height: 12),
                        _Rounds(rounds: s.review!.rounds),
                      ],
                    ]),
                  const SizedBox(height: 12),
                  if (s.finalised && s.review != null) ...[
                    card([
                      Text('Final report', key: const Key('final_card'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      Text(
                        'Version ${s.review!.finalVersion ?? s.review!.version} is final${s.review!.finalisedAt == null ? '' : ', finalised on ${_date(s.review!.finalisedAt!)}'}. Edit round ${s.review!.cycle}. The report is locked and no browser link is live.',
                        key: const Key('final_text'),
                      ),
                      if (s.appVersion != s.cloudVersion) ...[
                        const SizedBox(height: 8),
                        const Text('Synchronise first: the final reports must be made from the final version.', key: Key('final_needs_sync')),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            key: const Key('export_final'),
                            onPressed: s.busy || s.appVersion != s.cloudVersion ? null : () => _export(widget.surveyTitle),
                            icon: const Icon(Icons.picture_as_pdf_rounded),
                            label: const Text('Export PDF or Word'),
                          ),
                          OutlinedButton.icon(
                            key: const Key('reopen_report'),
                            onPressed: s.busy || s.appVersion != s.cloudVersion ? null : _askReopen,
                            icon: const Icon(Icons.lock_open_rounded),
                            label: const Text('Reopen report'),
                          ),
                        ],
                      ),
                      if (s.review!.rounds.any((r) => r.reopenedAt != null)) ...[
                        const SizedBox(height: 12),
                        _Rounds(rounds: s.review!.rounds),
                      ],
                    ]),
                    const SizedBox(height: 12),
                  ],
                  if (!s.finalised)
                  card([
                    Text('Edit link', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    if (!linkLive) ...[
                      const Text('No link is live. A link works for 72 hours.'),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        key: const Key('generate_link'),
                        onPressed: s.busy || s.finalised ? null : c.generateLink,
                        icon: s.busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.link_rounded),
                        label: const Text('Generate link'),
                      ),
                    ] else ...[
                      _Row('Expires', s.linkExpiresAt == null ? '' : '${_when(s.linkExpiresAt!)} (${_left(s.linkExpiresAt!, now)})'),
                      const SizedBox(height: 8),
                      if (s.linkUrl != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
                          child: SelectableText(s.linkUrl!, key: const Key('link_url'), style: theme.textTheme.bodySmall),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              key: const Key('copy_link'),
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(text: s.linkUrl!));
                                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied'), behavior: SnackBarBehavior.floating));
                              },
                              icon: const Icon(Icons.copy_rounded),
                              label: const Text('Copy'),
                            ),
                            OutlinedButton.icon(
                              key: const Key('share_link'),
                              onPressed: () => Share.share(s.linkUrl!, subject: 'Edit the report: ${widget.surveyTitle}'),
                              icon: const Icon(Icons.share_rounded),
                              label: const Text('Share'),
                            ),
                          ],
                        ),
                      ] else
                        const _Banner(
                          icon: Icons.info_outline_rounded,
                          color: Color(0xFFFFF4E5),
                          onColor: Color(0xFF7A4B00),
                          text: 'A link is live, but its address is not stored on this phone. Cancel it and make a new one to share it.',
                          key: Key('address_missing'),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            key: const Key('update_cloud'),
                            onPressed: s.busy ? null : c.updateCloudCopy,
                            icon: const Icon(Icons.cloud_upload_outlined),
                            label: const Text('Send my latest changes'),
                          ),
                          OutlinedButton.icon(
                            key: const Key('cancel_link'),
                            style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
                            onPressed: s.busy ? null : _confirmCancel,
                            icon: const Icon(Icons.link_off_rounded),
                            label: const Text('Cancel link'),
                          ),
                        ],
                      ),
                    ],
                  ]),
                  if (!s.finalised) const SizedBox(height: 12),
                  Text(
                    'Only you can finalise the report. Anyone with the link can read and edit it while the link is live, so share it only with people you trust.',
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  if (s.retention != null) ...[
                    card([
                      Text('How long SurveyScriber keeps this report', key: const Key('retention_title'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      _RetentionBody(info: s.retention!),
                      if (widget.canManageHold) ...[
                        const SizedBox(height: 12),
                        s.retention!.holdActive
                            ? OutlinedButton.icon(key: const Key('release_hold'), onPressed: s.busy ? null : () => _askHold(release: true), icon: const Icon(Icons.lock_open_rounded), label: const Text('Release legal hold'))
                            : OutlinedButton.icon(key: const Key('place_hold'), onPressed: s.busy ? null : () => _askHold(release: false), icon: const Icon(Icons.gavel_rounded), label: const Text('Place legal hold')),
                      ],
                    ]),
                    const SizedBox(height: 12),
                  ],
                  if (s.hasCloudReport) ...[
                    card([
                      Text('Archive', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      const Text(
                        'One ZIP file with the report, its original and final documents, pictures and full history. Keep it in your own secure storage. Downloading it does not extend how long SurveyScriber keeps the report.',
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('download_archive'),
                        onPressed: s.busy ? null : _downloadArchive,
                        icon: const Icon(Icons.archive_outlined),
                        label: const Text('Download complete archive'),
                      ),
                    ]),
                  ],
                ],
              ),
            ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.onColor, required this.text, super.key});
  final IconData icon;
  final Color color;
  final Color onColor;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: onColor),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: TextStyle(color: onColor))),
          ],
        ),
      );
}


String _statusName(String status) => const {
      'DRAFT': 'Draft',
      'SUBMITTED_FOR_REVIEW': 'Submitted for review',
      'UNDER_REVIEW': 'Under review',
      'AMENDMENTS_REQUIRED': 'Changes requested',
      'REVIEWER_APPROVED': 'Approved by a reviewer',
      'OWNER_FINAL_APPROVAL': 'Final approval given',
      'FINALISING': 'Being finalised',
      'FINALISED': 'Finalised',
    }[status] ??
    status;

String _statusText(ReviewInfo r) {
  switch (r.status) {
    case 'DRAFT':
      return 'Nobody has asked for a review yet. You can give final approval yourself when you are happy with the report.';
    case 'SUBMITTED_FOR_REVIEW':
      return 'Submitted for review at version ${r.submittedVersion ?? r.version}. A reviewer has not decided yet.';
    case 'UNDER_REVIEW':
      return 'A reviewer is looking at the report.';
    case 'AMENDMENTS_REQUIRED':
      return 'Changes were requested. The editors need to make them and submit the report again.';
    case 'REVIEWER_APPROVED':
      return '${r.reviewerApprovalName == null ? 'A reviewer' : '${r.reviewerApprovalName} (name not verified)'} approved version ${r.reviewerApprovalVersion ?? r.version}. The final approval is yours.';
    case 'OWNER_FINAL_APPROVAL':
      return 'You gave final approval to version ${r.ownerApprovalVersion ?? r.version}.';
    default:
      return 'This report has been finalised and can no longer be changed.';
  }
}

class _ReviewSummary extends StatelessWidget {
  const _ReviewSummary({required this.review, required this.appVersion});
  final ReviewInfo review;
  final int? appVersion;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final good = review.status == 'REVIEWER_APPROVED' || review.status == 'OWNER_FINAL_APPROVAL' || review.finalised;
    final warn = review.status == 'AMENDMENTS_REQUIRED';
    final colour = warn ? scheme.error : (good ? const Color(0xFF1F7A46) : scheme.primary);
    final amend = review.lastAmendment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: colour.withOpacity(0.1), borderRadius: BorderRadius.circular(999), border: Border.all(color: colour.withOpacity(0.5))),
          child: Text(_statusName(review.status), key: const Key('review_status'), style: TextStyle(color: colour, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 8),
        Text(_statusText(review), key: const Key('review_text')),
        if (amend != null && review.status == 'AMENDMENTS_REQUIRED') ...[
          const SizedBox(height: 8),
          Container(
            key: const Key('review_amend'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: scheme.errorContainer.withOpacity(0.5), borderRadius: BorderRadius.circular(8)),
            child: Text('"${amend.comment ?? ''}" (${amend.who()}, version ${amend.version})'),
          ),
        ],
        const SizedBox(height: 8),
        Text('Report version ${review.version}${appVersion != null && appVersion != review.version ? ' (this phone has $appVersion)' : ''}', style: TextStyle(color: scheme.onSurfaceVariant)),
      ],
    );
  }
}

/// Owns its text controller so it is disposed with the dialog, after the closing animation.
class _ChangesDialog extends StatefulWidget {
  const _ChangesDialog();

  @override
  State<_ChangesDialog> createState() => _ChangesDialogState();
}

class _ChangesDialogState extends State<_ChangesDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Send back with a comment'),
        content: TextField(
          key: const Key('changes_comment'),
          controller: _controller,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 2000,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'What needs to change?', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirm_changes'),
            onPressed: _controller.text.trim().isEmpty ? null : () => Navigator.pop(context, _controller.text.trim()),
            child: const Text('Send back'),
          ),
        ],
      );
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _date(DateTime d) {
  final l = d.toLocal();
  return '${l.day} ${_months[l.month - 1]} ${l.year}';
}

/// Earlier final versions that were reopened, newest first, with the reason.
class _Rounds extends StatelessWidget {
  const _Rounds({required this.rounds});
  final List<FinalRound> rounds;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reopened = rounds.where((r) => r.reopenedAt != null).toList();
    return Column(
      key: const Key('earlier_rounds'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Earlier final versions', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
        for (final r in reopened)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Round ${r.cycle}: version ${r.version}, finalised ${_date(r.finalisedAt)}, reopened ${_date(r.reopenedAt!)}. "${r.reopenReason ?? ''}"'),
          ),
      ],
    );
  }
}

/// Asks why a final report is being reopened. Owns its controller so it is disposed with the dialog.
class _ReopenDialog extends StatefulWidget {
  const _ReopenDialog();

  @override
  State<_ReopenDialog> createState() => _ReopenDialogState();
}

class _ReopenDialogState extends State<_ReopenDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Reopen this report?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('It becomes a draft again and a new edit round starts. The final version you made is kept. Previous approvals no longer stand.'),
            const SizedBox(height: 12),
            TextField(
              key: const Key('reopen_reason'),
              controller: _controller,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Why are you reopening it?', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep it final')),
          FilledButton(
            key: const Key('confirm_reopen'),
            onPressed: _controller.text.trim().length < 3 ? null : () => Navigator.pop(context, _controller.text.trim()),
            child: const Text('Reopen'),
          ),
        ],
      );
}

/// "Changed on both sides": the owner chooses, per screen, whose wording stays. Nothing is decided silently.
class _ConflictDialog extends StatefulWidget {
  const _ConflictDialog({required this.conflicts});
  final List<ScreenConflict> conflicts;

  @override
  State<_ConflictDialog> createState() => _ConflictDialogState();
}

class _ConflictDialogState extends State<_ConflictDialog> {
  final Set<String> _keepMine = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('conflict_dialog'),
      title: const Text('Changed here and on the computer'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('These screens were changed on the computer and also on this phone. Choose whose wording to use for each. You can change your mind by synchronising again.'),
            const SizedBox(height: 8),
            for (final c in widget.conflicts)
              SwitchListTile(
                key: Key('keep_${c.key}'),
                contentPadding: EdgeInsets.zero,
                title: Text(c.title),
                subtitle: Text(_keepMine.contains(c.key) ? 'Keep my wording' : "Use the computer's wording"),
                value: _keepMine.contains(c.key),
                onChanged: (v) => setState(() => v ? _keepMine.add(c.key) : _keepMine.remove(c.key)),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(key: const Key('conflicts_apply'), onPressed: () => Navigator.pop(context, _keepMine), child: const Text('Apply')),
      ],
    );
  }
}


/// What the cloud will do with the report and when (spec section 15), in plain words.
class _RetentionBody extends StatelessWidget {
  const _RetentionBody({required this.info});
  final ReportRetentionInfo info;

  static String _date(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final u = d.toUtc();
    return '${u.day} ${m[u.month - 1]} ${u.year}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = <Widget>[];
    if (info.holdActive) {
      lines.add(_Banner(
        key: const Key('hold_banner'),
        icon: Icons.gavel_rounded,
        color: scheme.tertiaryContainer,
        onColor: scheme.onTertiaryContainer,
        text: 'Legal hold: this report will not be deleted while the hold stands. Reason: ${info.holdReason ?? 'not given'}.',
      ));
    } else if (info.policy == null) {
      lines.add(const Text('The report is being reviewed or finalised, so it is kept while that work goes on.', key: Key('retention_protected')));
    } else if (info.deleteAt != null) {
      final left = info.daysLeft ?? 0;
      final days = '$left day${left == 1 ? '' : 's'}';
      lines.add(Text(
        info.policy == 'FINALISED'
            ? 'This final report stays in SurveyScriber until ${_date(info.deleteAt!)} ($days left): 60 days after it was finalised.'
            : 'This draft stays until ${_date(info.deleteAt!)} ($days left): 30 days after the last change. Working on it starts the 30 days again; opening it does not.',
        key: const Key('retention_text'),
      ));
      if (info.graceUntil != null) {
        lines.add(Text('A legal hold was released, so it is kept until at least ${_date(info.graceUntil!)}.', key: const Key('retention_grace')));
      }
      if (info.warningDays.isNotEmpty) {
        final sent = info.warningsSent;
        lines.add(Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Reminders come on day ${info.warningDays.join(', ')}${sent.isEmpty ? '' : ' (sent: day ${sent.join(', ')})'}.',
            key: const Key('retention_reminders'),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ));
      }
    }
    lines.add(Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        'Downloading the archive does not extend or pause this. Keep your own copy: you are responsible for your long-term record.',
        key: const Key('retention_archive_note'),
        style: TextStyle(color: scheme.onSurfaceVariant),
      ),
    ));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: lines);
  }
}

class _HoldDialog extends StatefulWidget {
  const _HoldDialog({required this.release});
  final bool release;

  @override
  State<_HoldDialog> createState() => _HoldDialogState();
}

class _HoldDialogState extends State<_HoldDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _c.text.trim().length >= 3;
    return AlertDialog(
      key: const Key('hold_dialog'),
      title: Text(widget.release ? 'Release the legal hold?' : 'Place a legal hold?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.release
              ? 'The normal retention rules apply again after a short grace period. The owner is told.'
              : 'The report will not be deleted while the hold stands. The owner is told, with your reason. The hold is recorded with your name and the time.'),
          const SizedBox(height: 12),
          TextField(key: const Key('hold_reason'), controller: _c, maxLength: 500, maxLines: 3, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Reason (required)', border: OutlineInputBorder())),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(key: const Key('hold_confirm'), onPressed: ok ? () => Navigator.of(context).pop(_c.text.trim()) : null, child: Text(widget.release ? 'Release' : 'Place hold')),
      ],
    );
  }
}
