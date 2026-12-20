// Client 15 Dec 2026: "App should allow user to override double booking and outside working hours prompt when flagged.
// User should be allowed to proceed with the booking."
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:survey_scriber/core/error/exceptions.dart';
import 'package:survey_scriber/core/sync/sync_manager.dart';
import 'package:survey_scriber/core/sync/sync_state.dart';
import 'package:survey_scriber/features/auth/domain/entities/user.dart';
import 'package:survey_scriber/features/auth/presentation/providers/auth_notifier.dart';
import 'package:survey_scriber/features/auth/presentation/providers/auth_state.dart';
import 'package:survey_scriber/features/scheduling/domain/entities/booking.dart';
import 'package:survey_scriber/features/scheduling/domain/entities/booking_status.dart';
import 'package:survey_scriber/features/scheduling/domain/repositories/scheduling_repository.dart';
import 'package:survey_scriber/features/scheduling/presentation/pages/create_booking_page.dart';
import 'package:survey_scriber/features/scheduling/presentation/providers/scheduling_providers.dart';

const _reason = 'Booking must be within working hours (09:00 - 17:00). Time slot overlaps with existing booking (09:30 - 10:30)';

class _Repo extends Fake implements SchedulingRepository {
  _Repo({this.refuseWith});

  /// What the server answers to a booking sent without allowOverride; null = it accepts.
  final Object? refuseWith;
  final sent = <bool>[];

  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #createBooking) {
      final override = i.namedArguments[#allowOverride] == true;
      sent.add(override);
      if (!override && refuseWith != null) return Future<Booking>.error(refuseWith!);
      final now = DateTime(2026, 12, 21);
      return Future.value(Booking(
        id: 'b1',
        surveyorId: 'u1',
        date: now,
        startTime: '09:00',
        endTime: '10:00',
        status: BookingStatus.pending,
        surveyType: BookingSurveyType.homeSurvey,
        createdById: 'u1',
        createdAt: now,
        updatedAt: now,
      ));
    }
    return super.noSuchMethod(i);
  }
}

class _Auth extends StateNotifier<AuthState> with Mock implements AuthNotifier {
  _Auth() : super(const AuthState(status: AuthStatus.authenticated, user: User(id: 'u1', email: 'a@b.co', firstName: 'A', lastName: 'B')));
}

class _Sync extends StateNotifier<SyncState> with Mock implements SyncStateNotifier {
  _Sync() : super(const SyncState());

  @override
  Future<void> pullNow() async {}
}

Future<void> _open(WidgetTester t, _Repo repo) async {
  await t.pumpWidget(ProviderScope(
    overrides: [
      schedulingRepositoryProvider.overrideWithValue(repo),
      authNotifierProvider.overrideWith((ref) => _Auth()),
      syncStateProvider.overrideWith((ref) => _Sync()),
    ],
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CreateBookingPage())),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

// FilledButton.icon is a subclass of FilledButton, so it is found by a predicate, not by type.
final _createButton = find.ancestor(of: find.text('Create Booking'), matching: find.byWidgetPredicate((w) => w is FilledButton));

// The button shows a spinner while the booking is sent (it never settles), so time is moved on by hand.
Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _create(WidgetTester t) async {
  final button = _createButton;
  // the form is a lazy list: the button exists once it is scrolled to
  await t.scrollUntilVisible(button, 300, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
  await t.tap(button);
  await _wait(t);
}

void main() {
  test('the server code is the one the page asks about', () => expect(bookingOverridableCode, 'BOOKING_OVERRIDABLE'));

  testWidgets('a refusal the user may confirm asks "Book anyway?"; yes sends the booking again with allowOverride', (t) async {
    final repo = _Repo(refuseWith: const ValidationException(message: _reason, code: bookingOverridableCode));
    await _open(t, repo);
    await _create(t);

    expect(find.text('Book anyway?'), findsOneWidget);
    expect(find.textContaining('Booking must be within working hours (09:00 - 17:00)'), findsOneWidget);
    expect(find.textContaining('Time slot overlaps with existing booking (09:30 - 10:30)'), findsOneWidget);
    expect(repo.sent, [false]);

    await t.tap(find.text('Book anyway'));
    await _wait(t);
    expect(repo.sent, [false, true]);
    expect(find.text('Book anyway?'), findsNothing);
    expect(find.textContaining('Booking created'), findsOneWidget, reason: 'the booking was made');
  });

  testWidgets('"Change the time" sends nothing more and keeps the form', (t) async {
    final repo = _Repo(refuseWith: const ValidationException(message: _reason, code: bookingOverridableCode));
    await _open(t, repo);
    await _create(t);
    await t.tap(find.text('Change the time'));
    await _wait(t);
    expect(repo.sent, [false]);
    expect(find.text('Book anyway?'), findsNothing);
    expect(_createButton, findsOneWidget);
  });

  testWidgets('any other refusal is shown as before, without the question', (t) async {
    final repo = _Repo(refuseWith: const ValidationException(message: 'Surveyor is not available on this date', code: 'BadRequestException'));
    await _open(t, repo);
    await _create(t);
    expect(find.text('Book anyway?'), findsNothing);
    expect(find.text('Surveyor is not available on this date'), findsOneWidget);
    expect(repo.sent, [false]);
  });

  testWidgets('a booking the server accepts is sent once, without allowOverride', (t) async {
    final repo = _Repo();
    await _open(t, repo);
    await _create(t);
    expect(repo.sent, [false]);
    expect(find.text('Book anyway?'), findsNothing);
  });
}
