import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A lightweight survey duration timer that tracks time-on-site.
///
/// Counts the seconds the survey is open with the app in front of the surveyor. A short `inactive` (camera, permission
/// dialog, notification shade) keeps counting; `paused` (screen locked, another app in front) stops it. The seconds are
/// saved to SharedPreferences every [saveEverySeconds], so an export reads a value at most that old while the page is
/// still open, and the count survives a restart. Auto-starts on first mount.
class SurveyDurationTimer extends StatefulWidget {
  const SurveyDurationTimer({
    required this.surveyId,
    super.key,
  });

  final String surveyId;

  /// How often the running count is written to SharedPreferences.
  static const saveEverySeconds = 30;

  /// SharedPreferences key for accumulated timer seconds.
  ///
  /// Shared between this widget and [ExportService] to read duration
  /// at export time.  Always use this helper to avoid key drift.
  static String accumulatedSecondsKey(String surveyId) =>
      'survey_timer_acc_$surveyId';

  @override
  State<SurveyDurationTimer> createState() => _SurveyDurationTimerState();
}

class _SurveyDurationTimerState extends State<SurveyDurationTimer>
    with WidgetsBindingObserver {
  Timer? _ticker;
  Duration _elapsed = Duration.zero;
  bool _loaded = false;

  String get _accKey => SurveyDurationTimer.accumulatedSecondsKey(widget.surveyId);

  /// Older versions kept a start stamp to add the time up to a killed app's next start; that added days when the app was
  /// reopened later, so it is no longer used and is removed.
  String get _oldStartKey => 'survey_timer_start_${widget.surveyId}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _elapsed = Duration(seconds: prefs.getInt(_accKey) ?? 0);
    await prefs.remove(_oldStartKey);
    if (!mounted) return;
    _start();
    setState(() => _loaded = true);
  }

  void _start() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed += const Duration(seconds: 1));
      if (_elapsed.inSeconds % SurveyDurationTimer.saveEverySeconds == 0) _save();
    });
  }

  void _stop() {
    _ticker?.cancel();
    _ticker = null;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_accKey, _elapsed.inSeconds);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_loaded) return;
    switch (state) {
      case AppLifecycleState.paused:
        _stop();
        _save();
      case AppLifecycleState.resumed:
        _start();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _save();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    if (_loaded) _save();
    super.dispose();
  }

  String _format(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withOpacity(0.3),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_outlined,
            size: 14,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 4),
          Text(
            _format(_elapsed),
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
              fontFeatures: [const FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
