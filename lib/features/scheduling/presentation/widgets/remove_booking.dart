import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/booking.dart';
import '../../domain/entities/booking_status.dart';
import '../pages/create_booking_page.dart';
import '../providers/scheduling_providers.dart';

/// A finished booking (completed or cancelled) can be taken off the Live Bookings list.
/// A live one is cancelled first; the server refuses to remove it.
bool canRemoveFromList(Booking booking) =>
    booking.status == BookingStatus.completed || booking.status == BookingStatus.cancelled;

/// Asks, then takes the booking off the Live Bookings list. The booking, its inspection and its reports stay.
/// Returns true when it was removed.
Future<bool> confirmAndRemoveBooking(BuildContext context, WidgetRef ref, Booking booking) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Remove from list?'),
      content: const Text(
        'It will no longer show in Live Bookings. The booking, its inspection and its reports are kept.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  String? failure;
  try {
    await ref.read(bookingsNotifierProvider.notifier).archiveBooking(booking.id);
  } catch (e) {
    failure = serverMessageOf(e) ?? 'The booking could not be removed. Please check your connection.';
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(failure ?? 'Removed from the list')),
    );
  }
  return failure == null;
}
