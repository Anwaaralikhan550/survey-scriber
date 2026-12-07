// Client 7 Dec 2026: "The inspection could not be downloaded" when a valuation booking was opened. The booking page now waits
// for the download (a pull that is already running is waited for, not skipped), says so, and asks for everything once more
// before it gives up.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:survey_scriber/app/router/routes.dart';
import 'package:survey_scriber/core/sync/sync_manager.dart';
import 'package:survey_scriber/core/sync/sync_state.dart';
import 'package:survey_scriber/features/scheduling/domain/entities/booking.dart';
import 'package:survey_scriber/features/scheduling/domain/entities/booking_status.dart';
import 'package:survey_scriber/features/scheduling/presentation/pages/booking_detail_page.dart';
import 'package:survey_scriber/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:survey_scriber/features/surveys/domain/repositories/survey_repository.dart';
import 'package:survey_scriber/features/surveys/presentation/providers/survey_providers.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

class _Phone implements SurveyRepository {
  Survey? survey;
  @override
  Future<Survey?> getSurveyById(String id) async => survey;
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

/// The pulls of the phone: [onPull] runs for pullNow, [onEverything] for pullEverything.
class _Sync extends StateNotifier<SyncState> with Mock implements SyncStateNotifier {
  _Sync(this.onPull, this.onEverything) : super(const SyncState());
  final Future<void> Function() onPull;
  final Future<void> Function() onEverything;
  final calls = <String>[];

  @override
  Future<void> pullNow() async {
    calls.add('pull');
    await onPull();
  }

  @override
  Future<void> pullEverything() async {
    calls.add('everything');
    await onEverything();
  }
}

Survey _survey() => Survey(
      id: 's1',
      title: 'Valuation - V1',
      type: SurveyType.valuation,
      status: SurveyStatus.draft,
      createdAt: DateTime(2026, 12, 1),
    );

Booking _booking({BookingSurveyType type = BookingSurveyType.valuation}) => Booking(
      id: 'b1',
      surveyorId: 'u1',
      date: DateTime(2026, 12, 10),
      startTime: '09:00',
      endTime: '10:00',
      status: BookingStatus.confirmed,
      surveyType: type,
      surveyId: 's1',
      jobRef: 'V1',
      createdById: 'u1',
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );

void main() {
  late _Phone phone;

  Widget host(_Sync sync, {Booking? booking}) {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const BookingDetailPage(bookingId: 'b1')),
      GoRoute(path: Routes.surveyDetail, builder: (_, __) => const Scaffold(body: Text('SURVEY PAGE'))),
    ]);
    return ProviderScope(
      overrides: [
        bookingDetailProvider.overrideWith((ref, id) async => booking ?? _booking()),
        localSurveyRepositoryProvider.overrideWithValue(phone),
        syncStateProvider.overrideWith((ref) => sync),
      ],
      child: MaterialApp.router(routerConfig: router),
    );
  }

  Future<void> tapOpen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Inspection'));
    await tester.pump();
  }

  setUp(() => phone = _Phone());

  testWidgets('already on the phone: opens at once, nothing downloaded', (tester) async {
    phone.survey = _survey();
    final sync = _Sync(() async {}, () async {});
    await tester.pumpWidget(host(sync));
    await tapOpen(tester);
    await tester.pumpAndSettle();

    expect(find.text('SURVEY PAGE'), findsOneWidget);
    expect(sync.calls, isEmpty);
  });

  testWidgets('a slow download is waited for, with a message, then the inspection opens', (tester) async {
    final arrives = Completer<void>();
    final sync = _Sync(() async {
      await arrives.future; // the pull that is running when the surveyor taps
      phone.survey = _survey();
    }, () async {});
    await tester.pumpWidget(host(sync));
    await tapOpen(tester);
    await tester.pump(const Duration(seconds: 30)); // longer than the old 10 seconds

    expect(find.text('Downloading the inspection…'), findsOneWidget);
    expect(find.text('SURVEY PAGE'), findsNothing);

    arrives.complete();
    await tester.pumpAndSettle();

    expect(find.text('SURVEY PAGE'), findsOneWidget);
    expect(find.text('Downloading the inspection…'), findsNothing);
    expect(sync.calls, ['pull']);
  });

  testWidgets('the phone thinks it has everything: one full download finds it', (tester) async {
    final sync = _Sync(() async {}, () async => phone.survey = _survey());
    await tester.pumpWidget(host(sync));
    await tapOpen(tester);
    await tester.pumpAndSettle();

    expect(find.text('SURVEY PAGE'), findsOneWidget);
    expect(sync.calls, ['pull', 'everything']);
  });

  testWidgets('really not there: the message stays, no stuck dialog', (tester) async {
    final sync = _Sync(() async {}, () async {});
    await tester.pumpWidget(host(sync));
    await tapOpen(tester);
    await tester.pumpAndSettle();

    expect(find.text('SURVEY PAGE'), findsNothing);
    expect(find.text('Downloading the inspection…'), findsNothing);
    expect(find.text('The inspection could not be downloaded. Please check your connection.'), findsOneWidget);
    expect(sync.calls, ['pull', 'everything']);
  });

  testWidgets('it gives up after the limit instead of waiting for ever', (tester) async {
    final never = Completer<void>();
    final sync = _Sync(() => never.future, () async {});
    await tester.pumpWidget(host(sync));
    await tapOpen(tester);
    await tester.pump(const Duration(seconds: 151));
    await tester.pumpAndSettle();

    expect(find.text('Downloading the inspection…'), findsNothing);
    expect(find.text('The inspection could not be downloaded. Please check your connection.'), findsOneWidget);
  });

  testWidgets('valuation and home survey bookings take the same way', (tester) async {
    for (final type in BookingSurveyType.values) {
      phone.survey = null;
      final sync = _Sync(() async => phone.survey = _survey(), () async {});
      await tester.pumpWidget(host(sync, booking: _booking(type: type)));
      await tapOpen(tester);
      await tester.pumpAndSettle();
      expect(find.text('SURVEY PAGE'), findsOneWidget, reason: type.name);
    }
  });
}
