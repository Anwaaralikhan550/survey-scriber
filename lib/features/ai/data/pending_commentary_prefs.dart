import '../../../core/storage/storage_service.dart';
import '../domain/pending_commentary_queue.dart';

/// The commentary queue kept in the phone's preferences, so it survives the app being closed.
class PrefsPendingCommentaryStorage implements PendingCommentaryStorage {
  const PrefsPendingCommentaryStorage();

  static const key = 'ai_pending_commentary_v1';

  @override
  String? read() => StorageService.prefs.getString(key);

  @override
  Future<void> write(String value) => StorageService.prefs.setString(key, value);
}
