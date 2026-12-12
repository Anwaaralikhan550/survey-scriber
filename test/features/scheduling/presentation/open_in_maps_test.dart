// Client file of 11 Dec 2026: "No Google Map link for the property being inspected in the booking."
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/scheduling/domain/entities/booking.dart';
import 'package:survey_scriber/features/scheduling/domain/entities/booking_status.dart';
import 'package:survey_scriber/features/scheduling/presentation/pages/booking_detail_page.dart';
import 'package:survey_scriber/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:survey_scriber/features/scheduling/presentation/widgets/open_in_maps.dart';

void main() {
  test('the Google Maps search is the whole address on one line', () {
    final uri = googleMapsUri('12 High Street\nLeeds\nWest Yorkshire\nLS1 4AB');
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/search/');
    expect(uri.queryParameters, {'api': '1', 'query': '12 High Street, Leeds, West Yorkshire, LS1 4AB'});
  });

  test('blank lines and spaces around the parts are dropped', () {
    expect(googleMapsUri('  1 Mill Lane \r\n\r\n  Bristol  ').queryParameters['query'], '1 Mill Lane, Bristol');
  });

  Booking booking({String? addressLine, String? postcode}) => Booking(
        id: 'b1',
        surveyorId: 's1',
        date: DateTime(2026, 3, 4),
        startTime: '09:00',
        endTime: '10:00',
        status: BookingStatus.confirmed,
        surveyType: BookingSurveyType.valuation,
        jobRef: 'JOB-42',
        clientName: 'Jane Doe',
        addressLine: addressLine,
        postcode: postcode,
        createdById: 'u1',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

  Widget host(Booking b) => ProviderScope(
        overrides: [bookingDetailProvider.overrideWith((ref, id) async => b)],
        child: const MaterialApp(home: BookingDetailPage(bookingId: 'b1')),
      );

  void bigScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('the booking with an address has the Open in Google Maps button', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(booking(addressLine: '12 High Street', postcode: 'LS1 4AB')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open_in_google_maps')), findsOneWidget);
    expect(find.text('Open in Google Maps'), findsOneWidget);
  });

  testWidgets('a booking without an address has no map button', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(booking()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open_in_google_maps')), findsNothing);
  });
}
