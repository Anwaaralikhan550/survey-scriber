import 'dart:async';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/database/database_providers.dart';
import '../../../../core/phrases/phrase_bank_sync.dart';
import '../../../../shared/domain/entities/survey.dart';
import '../../../settings/presentation/providers/preferences_provider.dart';
import '../../domain/completeness_prompts.dart';
import 'inspection_providers.dart';

/// The level of a survey (Level 2 unless it is a Level 3 inspection).
final surveyLevelProvider = FutureProvider.autoDispose.family<SurveyLevel, String>((ref, surveyId) async {
  final survey = await ref.watch(surveysDaoProvider).getSurveyById(surveyId);
  return survey?.isLevel3 == true ? SurveyLevel.level3 : SurveyLevel.level2;
});

const String kCompletenessAssistantKey = 'completeness_assistant_enabled';

/// The ON/OFF switch of the Inspection Completeness Assistant. It is optional, so it starts OFF.
class CompletenessAssistantSetting extends StateNotifier<bool> {
  CompletenessAssistantSetting(this._prefs) : super(_prefs?.getBool(kCompletenessAssistantKey) ?? false);

  final SharedPreferences? _prefs;

  Future<void> setEnabled(bool value) async {
    state = value;
    try {
      await _prefs?.setBool(kCompletenessAssistantKey, value);
    } catch (_) {/* the switch still works for this session */}
  }
}

final completenessAssistantEnabledProvider = StateNotifierProvider<CompletenessAssistantSetting, bool>((ref) {
  SharedPreferences? prefs;
  try {
    prefs = ref.watch(sharedPreferencesProvider);
  } catch (_) {
    // no preferences (a test, or before they are ready): the assistant stays off
  }
  return CompletenessAssistantSetting(prefs);
});

/// The reminders bank: what the last publish gave this phone, else the bank bundled with the app.
final completenessPromptsProvider = FutureProvider<CompletenessPrompts>((ref) async {
  final sync = ref.watch(phraseBankSyncProvider);
  // Newer reminders are fetched in the background and picked up when they arrive.
  unawaited(sync.refresh(PhraseBank.completenessPrompts).then((changed) {
    if (changed) {
      try {
        ref.invalidateSelf();
      } catch (_) {/* provider already disposed */}
    }
  }).catchError((_) {}));

  final cached = CompletenessPrompts.parse(await sync.readCached(PhraseBank.completenessPrompts));
  if (!cached.isEmpty) return cached;
  return CompletenessPrompts.parse(await rootBundle.loadString('assets/property_inspection/completeness_prompts.json'));
});

/// Which reminder groups the surveyor hid for a survey. A choice of the surveyor on this phone, not survey data.
class CompletenessDismissed extends StateNotifier<Set<String>> {
  CompletenessDismissed(this._prefs, this._surveyId) : super(_load(_prefs, _surveyId));

  final SharedPreferences? _prefs;
  final String _surveyId;

  static String _key(String surveyId) => 'completeness_dismissed_$surveyId';

  static Set<String> _load(SharedPreferences? prefs, String surveyId) =>
      {...?prefs?.getStringList(_key(surveyId))};

  Future<void> dismiss(String reminderKey) async {
    state = {...state, reminderKey};
    try {
      await _prefs?.setStringList(_key(_surveyId), state.toList());
    } catch (_) {/* hidden for this session */}
  }

  Future<void> showAgain() async {
    state = {};
    try {
      await _prefs?.remove(_key(_surveyId));
    } catch (_) {}
  }
}

final completenessDismissedProvider =
    StateNotifierProvider.family<CompletenessDismissed, Set<String>, String>((ref, surveyId) {
  SharedPreferences? prefs;
  try {
    prefs = ref.watch(sharedPreferencesProvider);
  } catch (_) {}
  return CompletenessDismissed(prefs, surveyId);
});

/// The reminders to show on a screen now, or null: the assistant is off, there are none for this screen and level, or the
/// surveyor hid them for this survey.
final completenessRemindersProvider = Provider.autoDispose
    .family<CompletenessReminders?, ({String surveyId, String screenId})>((ref, key) {
  if (!ref.watch(completenessAssistantEnabledProvider)) return null;
  final prompts = ref.watch(completenessPromptsProvider).valueOrNull;
  final nodes = ref.watch(inspectionNodeMapProvider).valueOrNull;
  if (prompts == null || nodes == null) return null;
  final level = ref.watch(surveyLevelProvider(key.surveyId)).valueOrNull ?? SurveyLevel.level2;

  final lineage = <String>[];
  String? id = key.screenId;
  for (var i = 0; i < 12 && id != null && !lineage.contains(id); i++) {
    lineage.add(id);
    id = nodes[id]?.parentId;
  }
  final reminders = prompts.remindersFor(lineage: lineage, level: level);
  if (reminders == null) return null;
  if (ref.watch(completenessDismissedProvider(key.surveyId)).contains(reminders.key)) return null;
  return reminders;
});
