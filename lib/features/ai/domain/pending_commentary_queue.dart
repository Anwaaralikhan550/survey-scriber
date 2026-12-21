import 'dart:convert';

import '../../../core/utils/logger.dart';

/// A Level 3 commentary the surveyor asked for while the phone had no connection.
///
/// Only the screen is kept, not what was recorded on it: when the request is sent the commentary is written from what is
/// recorded then, so it can never be built from an old copy of the observation.
class PendingCommentary {
  const PendingCommentary({required this.surveyId, required this.screenId, required this.queuedAt, this.attempts = 0});

  final String surveyId;
  final String screenId;
  final DateTime queuedAt;

  /// Times the request reached the server (or tried to) and failed for a reason other than having no connection.
  final int attempts;

  bool matches(String surveyId, String screenId) => this.surveyId == surveyId && this.screenId == screenId;

  PendingCommentary withAttempt() => PendingCommentary(surveyId: surveyId, screenId: screenId, queuedAt: queuedAt, attempts: attempts + 1);

  Map<String, dynamic> toJson() => {
        'surveyId': surveyId,
        'screenId': screenId,
        'queuedAt': queuedAt.toIso8601String(),
        'attempts': attempts,
      };

  static PendingCommentary? tryParse(Object? json) {
    if (json is! Map) return null;
    final surveyId = json['surveyId'];
    final screenId = json['screenId'];
    final queuedAt = DateTime.tryParse('${json['queuedAt']}');
    if (surveyId is! String || screenId is! String || surveyId.isEmpty || screenId.isEmpty || queuedAt == null) return null;
    final attempts = json['attempts'];
    return PendingCommentary(surveyId: surveyId, screenId: screenId, queuedAt: queuedAt, attempts: attempts is int ? attempts : 0);
  }
}

/// Where the queue is kept between runs of the app (a string on the phone).
abstract class PendingCommentaryStorage {
  String? read();
  Future<void> write(String value);
}

/// The commentary requests waiting for a connection. Kept on the phone and survives the app being closed.
class PendingCommentaryQueue {
  PendingCommentaryQueue(this._storage);

  final PendingCommentaryStorage _storage;

  static const _tag = 'PendingCommentary';

  /// A request that reached the server and failed this many times is dropped; the surveyor can ask again by hand.
  static const maxAttempts = 3;

  List<PendingCommentary>? _items;

  List<PendingCommentary> get items => List.unmodifiable(_load());

  bool contains(String surveyId, String screenId) => _load().any((p) => p.matches(surveyId, screenId));

  /// Queues the screen once: asking again for a screen already waiting changes nothing.
  Future<void> add(String surveyId, String screenId, {DateTime? now}) async {
    if (contains(surveyId, screenId)) return;
    _items = [..._load(), PendingCommentary(surveyId: surveyId, screenId: screenId, queuedAt: now ?? DateTime.now())];
    await _save();
  }

  Future<void> remove(String surveyId, String screenId) async {
    final before = _load();
    final after = before.where((p) => !p.matches(surveyId, screenId)).toList();
    if (after.length == before.length) return;
    _items = after;
    await _save();
  }

  /// Counts one failed try; the request is dropped when it has failed [maxAttempts] times. Returns true if it is still queued.
  Future<bool> recordFailure(String surveyId, String screenId) async {
    var stillQueued = false;
    _items = [
      for (final p in _load())
        if (!p.matches(surveyId, screenId))
          p
        else if (p.attempts + 1 < maxAttempts)
          () {
            stillQueued = true;
            return p.withAttempt();
          }(),
    ];
    await _save();
    return stillQueued;
  }

  List<PendingCommentary> _load() {
    final cached = _items;
    if (cached != null) return cached;
    var items = <PendingCommentary>[];
    try {
      final raw = _storage.read();
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          items = [
            for (final e in decoded)
              if (PendingCommentary.tryParse(e) case final p?) p,
          ];
        }
      }
    } catch (e) {
      // An unreadable queue is an empty queue: the surveyor can ask again by hand.
      AppLogger.w(_tag, 'Queue could not be read, starting empty: $e');
    }
    return _items = items;
  }

  Future<void> _save() => _storage.write(jsonEncode([for (final p in _items ?? const <PendingCommentary>[]) p.toJson()]));
}
