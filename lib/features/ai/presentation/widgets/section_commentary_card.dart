import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/entities/section_ai_enhancement.dart';
import '../../data/section_ai_store.dart';
import '../providers/section_commentary_providers.dart';

/// The AI commentary of one screen of a Level 3 survey: ask for it, read it, edit it, accept or turn it down.
///
/// Nothing here changes what the surveyor recorded, and nothing is printed in the report until the surveyor accepts it.
class SectionCommentaryCard extends ConsumerWidget {
  const SectionCommentaryCard({super.key, required this.surveyId, required this.screenId});

  final String surveyId;
  final String screenId;

  static const defaultDisclaimer =
      'This commentary is written by AI from what you recorded. It is a draft: check it, edit it, and accept it only if you stand behind it.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (surveyId: surveyId, screenId: screenId);
    final state = ref.watch(sectionCommentaryProvider(key));
    final controller = ref.read(sectionCommentaryProvider(key).notifier);
    final theme = Theme.of(context);
    final e = state.enhancement;

    final (String label, Color color, IconData icon) status = switch (e?.status) {
      null when state.queued => ('Queued: waiting for internet', theme.colorScheme.tertiary, Icons.cloud_queue_rounded),
      null => ('No commentary yet', theme.colorScheme.outline, Icons.edit_note_rounded),
      AiEnhancementStatus.suggested => ('Waiting for your review', theme.colorScheme.tertiary, Icons.hourglass_top_rounded),
      AiEnhancementStatus.approved when state.isStale => ('Observation changed: review again', theme.colorScheme.error, Icons.warning_amber_rounded),
      AiEnhancementStatus.approved => ('Accepted', theme.colorScheme.primary, Icons.check_circle_outline_rounded),
      AiEnhancementStatus.rejected => ('Not used', theme.colorScheme.outline, Icons.block_rounded),
    };

    final String buttonLabel;
    final VoidCallback? onPressed;
    if (state.queued && (e == null || e.status == AiEnhancementStatus.rejected)) {
      // Asked for with no connection: nothing more to press until it is written.
      buttonLabel = 'Queued';
      onPressed = null;
    } else if (e == null) {
      buttonLabel = 'Develop commentary';
      onPressed = state.busy || !state.hasRecord
          ? null
          : () async {
              await controller.generate();
              if (context.mounted && ref.read(sectionCommentaryProvider(key)).enhancement != null) {
                showSectionCommentarySheet(context, surveyId: surveyId, screenId: screenId);
              }
            };
    } else if (e.status == AiEnhancementStatus.rejected) {
      buttonLabel = 'Try again';
      onPressed = state.busy || !state.hasRecord ? null : () => controller.generate(again: true);
    } else {
      buttonLabel = e.status == AiEnhancementStatus.suggested ? 'Review' : 'View or edit';
      onPressed = state.busy ? null : () => showSectionCommentarySheet(context, surveyId: surveyId, screenId: screenId);
    }

    return Card(
      key: const ValueKey('section-commentary-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('AI commentary (Level 3)', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(status.$3, size: 18, color: status.$2),
                const SizedBox(width: 6),
                Expanded(child: Text(status.$1, style: theme.textTheme.bodyMedium?.copyWith(color: status.$2, fontWeight: FontWeight.w600))),
              ],
            ),
            if (e == null) ...[
              const SizedBox(height: 6),
              Text(
                state.hasRecord || !state.ready
                    ? 'Develops analytical commentary from what you recorded on this screen. You review and accept it before it goes in the report.'
                    : 'Record something on this screen first: the commentary is written from it.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            if (state.queued) ...[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey('section-commentary-queued'),
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: theme.colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  'There is no internet connection. The request is saved on this phone and is sent when it is online again. '
                  'The commentary then waits here for your review. Keep working: nothing you recorded is affected.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSecondaryContainer),
                ),
              ),
            ],
            if (state.message != null) ...[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey('section-commentary-message'),
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: theme.colorScheme.errorContainer, borderRadius: BorderRadius.circular(8)),
                child: Text(state.message!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onErrorContainer)),
              ),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: onPressed,
                icon: state.busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(state.busy ? 'Working...' : buttonLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showSectionCommentarySheet(BuildContext context, {required String surveyId, required String screenId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SectionCommentarySheet(surveyId: surveyId, screenId: screenId),
  );
}

/// The commentary open for review: the text is the surveyor's to edit; accepting it is the surveyor's decision.
class SectionCommentarySheet extends ConsumerStatefulWidget {
  const SectionCommentarySheet({super.key, required this.surveyId, required this.screenId});

  final String surveyId;
  final String screenId;

  @override
  ConsumerState<SectionCommentarySheet> createState() => _SectionCommentarySheetState();
}

class _SectionCommentarySheetState extends ConsumerState<SectionCommentarySheet> {
  final _text = TextEditingController();
  int _loadedRev = -1;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final key = (surveyId: widget.surveyId, screenId: widget.screenId);
    final state = ref.watch(sectionCommentaryProvider(key));
    final controller = ref.read(sectionCommentaryProvider(key).notifier);
    final theme = Theme.of(context);
    final e = state.enhancement;

    // The text box follows the stored commentary whenever it changes underneath (a new suggestion).
    if (e != null && e.rev != _loadedRev && !state.busy) {
      _loadedRev = e.rev;
      _text.text = e.workingText;
    }

    Future<void> approve() async {
      final entered = _text.text.trim();
      if (entered.isEmpty) return;
      if (e != null && entered != e.workingText.trim()) await controller.edit(entered);
      await controller.approve();
      if (context.mounted && ref.read(sectionCommentaryProvider(key)).message == null) Navigator.of(context).pop();
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Text('AI commentary', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded), tooltip: 'Close'),
              ],
            ),
            Text(
              state.disclaimer ?? SectionCommentaryCard.defaultDisclaimer,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Text(
              'What you recorded stays exactly as it is. This text is added beside it.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (state.isStale) ...[
              const SizedBox(height: 10),
              Container(
                key: const ValueKey('section-commentary-stale'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: theme.colorScheme.errorContainer, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  'You changed what is recorded on this screen after this was written. Check that the text still fits, or write it again.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (e == null)
              const Text('There is no commentary for this screen yet.')
            else
              TextField(
                key: const ValueKey('section-commentary-text'),
                controller: _text,
                minLines: 6,
                maxLines: 14,
                maxLength: SectionAiStore.maxTextLength,
                decoration: const InputDecoration(border: OutlineInputBorder(), alignLabelWithHint: true, labelText: 'Commentary (you can edit it)'),
              ),
            if (state.message != null) ...[
              const SizedBox(height: 8),
              Text(state.message!, key: const ValueKey('section-commentary-message'), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: const ValueKey('section-commentary-accept'),
                  onPressed: e == null || state.busy ? null : approve,
                  child: Text(e?.status == AiEnhancementStatus.approved ? 'Accept again' : 'Accept'),
                ),
                OutlinedButton(
                  key: const ValueKey('section-commentary-reject'),
                  onPressed: e == null || state.busy
                      ? null
                      : () async {
                          await controller.reject();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                  child: const Text('Do not use'),
                ),
                TextButton(
                  key: const ValueKey('section-commentary-again'),
                  onPressed: state.busy || !state.hasRecord ? null : () => controller.generate(again: true),
                  child: Text(state.busy ? 'Working...' : 'Write it again'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
