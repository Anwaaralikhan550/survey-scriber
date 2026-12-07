// Client 7 Dec 2026: pullNow() used to return at once when a pull was already running, so the booking page "waited" for
// a download that it never waited for. It now waits for the running pull (one download, not two).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:survey_scriber/core/sync/sync_manager.dart';
import 'package:survey_scriber/core/sync/sync_state.dart';
import 'package:survey_scriber/features/auth/presentation/providers/auth_notifier.dart';
import 'package:survey_scriber/features/auth/presentation/providers/auth_state.dart';

class _Manager extends Mock implements SyncManager {}

class _Auth extends StateNotifier<AuthState> with Mock implements AuthNotifier {
  _Auth() : super(const AuthState(status: AuthStatus.authenticated));
}

void main() {
  late _Manager manager;
  late ProviderContainer container;
  late Completer<SyncPullResult> running;
  var pulls = 0;

  setUp(() {
    pulls = 0;
    running = Completer<SyncPullResult>();
    manager = _Manager();
    when(() => manager.connectivityStream).thenAnswer((_) => const Stream.empty());
    when(manager.watchQueueStats).thenAnswer((_) => const Stream.empty());
    when(manager.recoverStaleProcessingItems).thenAnswer((_) async => 0);
    when(manager.resetFailedItemsOnStartup).thenAnswer((_) async {});
    when(manager.checkConnectivity).thenAnswer((_) async => true);
    when(manager.getPendingCount).thenAnswer((_) async => 0);
    when(manager.getFailedCount).thenAnswer((_) async => 0);
    when(manager.getConflictCount).thenAnswer((_) async => 0);
    when(manager.pullChanges).thenAnswer((_) {
      pulls++;
      return running.future;
    });
    container = ProviderContainer(overrides: [
      authNotifierProvider.overrideWith((ref) => _Auth()),
      syncManagerProvider.overrideWithValue(manager),
    ]);
  });

  tearDown(() => container.dispose());

  test('pullNow while a pull is running waits for it, and does not start a second one', () async {
    final sync = container.read(syncStateProvider.notifier);
    // the pull that starts with the app
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(pulls, 1);
    expect(container.read(syncStateProvider).isPulling, isTrue);

    var finished = false;
    final waited = sync.pullNow().then((_) => finished = true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(finished, isFalse, reason: 'the pull has not finished, so the caller has to wait');

    running.complete(const SyncPullResult(success: true));
    await waited;

    expect(finished, isTrue);
    expect(pulls, 1, reason: 'the running pull was waited for, no second download');
    expect(container.read(syncStateProvider).isPulling, isFalse);
  });

  test('after it finished, the next pullNow pulls again', () async {
    final sync = container.read(syncStateProvider.notifier);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    running.complete(const SyncPullResult(success: true));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(pulls, 1);

    running = Completer<SyncPullResult>()..complete(const SyncPullResult(success: true));
    await sync.pullNow();
    expect(pulls, 2);
  });
}
