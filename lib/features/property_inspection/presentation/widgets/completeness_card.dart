import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/completeness_providers.dart';

/// The optional Inspection Completeness Assistant: a few short reminders at the top of a screen, when the surveyor has
/// switched the assistant on. It is only a prompt. It adds nothing to the answers or to the report, the surveyor can hide it
/// for the survey, and what is inspected and recorded stays the surveyor's decision.
class CompletenessCard extends ConsumerWidget {
  const CompletenessCard({super.key, required this.surveyId, required this.screenId});

  final String surveyId;
  final String screenId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(completenessRemindersProvider((surveyId: surveyId, screenId: screenId)));
    if (reminders == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Card(
      key: const ValueKey('completeness-card'),
      margin: EdgeInsets.zero,
      color: theme.colorScheme.secondaryContainer.withOpacity(0.45),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.checklist_rounded, size: 20, color: theme.colorScheme.onSecondaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Inspection considerations',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  key: const ValueKey('completeness-dismiss'),
                  onPressed: () => ref.read(completenessDismissedProvider(surveyId).notifier).dismiss(reminders.key),
                  child: const Text('Hide'),
                ),
              ],
            ),
            for (final line in reminders.lines)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 3, right: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(padding: EdgeInsets.only(top: 1), child: Text('• ')),
                    Expanded(child: Text(line, style: theme.textTheme.bodyMedium)),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 4, bottom: 6),
              child: Text(
                'Reminders only. You decide what is appropriate to inspect and record.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
