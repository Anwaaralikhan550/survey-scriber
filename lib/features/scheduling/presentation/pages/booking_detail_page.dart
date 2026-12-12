import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/routes.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../shared/domain/entities/survey.dart';
import '../../../surveys/presentation/providers/survey_providers.dart';
import '../../domain/entities/booking.dart';
import '../../domain/entities/booking_status.dart';
import '../providers/scheduling_providers.dart';
import 'create_booking_page.dart';
import '../widgets/open_in_maps.dart';
import '../widgets/remove_booking.dart';
import '../widgets/status_chip.dart';
import '../../../../shared/presentation/widgets/safe_page_padding.dart';

class BookingDetailPage extends ConsumerWidget {
  const BookingDetailPage({
    super.key,
    required this.bookingId,
  });

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncBooking = ref.watch(bookingDetailProvider(bookingId));
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        title: Text(
          'Booking Details',
          style: theme.textTheme.titleLarge?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          if (asyncBooking.valueOrNull != null)
            IconButton(
              tooltip: 'Edit booking',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(Routes.bookingEditPath(bookingId)),
            ),
        ],
      ),
      body: asyncBooking.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Something went wrong',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Unable to load booking details. Please check your connection and try again.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(bookingDetailProvider(bookingId)),
                  child: const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
        data: (booking) {
          // Handle null booking (404 - not found)
          if (booking == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.event_busy_rounded,
                      size: 64,
                      color: colorScheme.onSurfaceVariant.withOpacity(0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Booking Not Found',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This booking may have been cancelled or removed.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Go Back'),
                    ),
                  ],
                ),
              ),
            );
          }
          return _BookingDetailContent(booking: booking);
        },
      ),
    );
  }
}

class _BookingDetailContent extends ConsumerWidget {
  const _BookingDetailContent({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('EEEE, MMMM d, yyyy');

    return ListView(
      padding: safePagePadding(context),
      children: [
        // Status card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Status',
                  style: theme.textTheme.titleMedium,
                ),
                StatusChip(status: booking.status),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Date and time card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Appointment',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                _DetailRow(
                  icon: booking.surveyType == BookingSurveyType.valuation
                      ? Icons.request_quote_outlined
                      : Icons.home_work_outlined,
                  label: 'Survey Type',
                  value: booking.surveyType.label,
                ),
                if (booking.jobRef != null) ...[
                  const SizedBox(height: 12),
                  _DetailRow(
                    icon: Icons.tag,
                    label: 'Job Ref',
                    value: booking.jobRef!,
                  ),
                ],
                const SizedBox(height: 12),
                _DetailRow(
                  icon: Icons.calendar_month,
                  label: 'Date',
                  value: dateFormat.format(booking.date),
                ),
                const SizedBox(height: 12),
                _DetailRow(
                  icon: Icons.access_time,
                  label: 'Time',
                  value: booking.timeRange,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Client info card
        if (booking.clientName != null ||
            booking.clientPhone != null ||
            booking.clientEmail != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Client Information',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (booking.clientName != null)
                    _DetailRow(
                      icon: Icons.person,
                      label: 'Name',
                      value: booking.clientName!,
                    ),
                  if (booking.clientPhone != null) ...[
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.phone,
                      label: 'Phone',
                      value: booking.clientPhone!,
                    ),
                  ],
                  if (booking.clientEmail != null) ...[
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.email,
                      label: 'Email',
                      value: booking.clientEmail!,
                    ),
                  ],
                ],
              ),
            ),
          ),

        if (booking.propertyType != null ||
            booking.yearBuilt != null ||
            booking.propertyAddress != null ||
            booking.addressLine != null) ...[
          const SizedBox(height: 16),
          Builder(
            builder: (context) {
              // Display order follows the App-Edit PDF: Address Line, City,
              // Town, County, Postcode.
              final structured = [
                booking.addressLine,
                booking.city,
                booking.town,
                booking.county,
                booking.postcode,
              ]
                  .whereType<String>()
                  .where((s) => s.trim().isNotEmpty)
                  .join('\n'); // one part per line, as in the PDF
              final address =
                  structured.isNotEmpty ? structured : booking.propertyAddress;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Property',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (booking.propertyType != null)
                        _DetailRow(
                          icon: Icons.house_outlined,
                          label: 'Type',
                          value: booking.propertyType!,
                        ),
                      if (booking.yearBuilt != null) ...[
                        const SizedBox(height: 12),
                        _DetailRow(
                          icon: Icons.event,
                          label: 'Year Built',
                          value: booking.yearBuilt!,
                        ),
                      ],
                      if (address != null && address.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _DetailRow(
                          icon: Icons.location_on,
                          label: 'Address',
                          value: address,
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            key: const Key('open_in_google_maps'),
                            onPressed: () => openInGoogleMaps(context, address),
                            icon: const Icon(Icons.map_outlined),
                            label: const Text('Open in Google Maps'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],

        if (booking.accessType != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Access',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _DetailRow(
                    icon: booking.accessType == BookingAccessType.collectKeys
                        ? Icons.vpn_key_outlined
                        : Icons.meeting_room_outlined,
                    label: 'Access',
                    value: booking.accessType!.label,
                  ),
                  if (booking.accessType == BookingAccessType.collectKeys) ...[
                    if (booking.estateAgentName != null) ...[
                      const SizedBox(height: 12),
                      _DetailRow(
                        icon: Icons.business,
                        label: 'Estate Agent',
                        value: booking.estateAgentName!,
                      ),
                    ],
                    if (booking.estateAgentPhone != null) ...[
                      const SizedBox(height: 12),
                      _DetailRow(
                        icon: Icons.phone,
                        label: 'Agent Phone',
                        value: booking.estateAgentPhone!,
                      ),
                    ],
                    if (booking.estateAgentAddress != null) ...[
                      const SizedBox(height: 12),
                      _DetailRow(
                        icon: Icons.location_on,
                        label: 'Agent Address',
                        // stored one part per line; older bookings used commas
                        value: _addressLines(booking.estateAgentAddress!),
                      ),
                    ],
                    if (booking.estateAgentNotes != null) ...[
                      const SizedBox(height: 12),
                      _DetailRow(
                        icon: Icons.notes,
                        label: "Agent's Notes",
                        value: booking.estateAgentNotes!,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],

        if (booking.notes != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Client's Notes",
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(booking.notes!),
                ],
              ),
            ),
          ),
        ],

        const SizedBox(height: 24),

        if (booking.status != BookingStatus.cancelled) ...[
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: () => _openInspection(context, ref),
              icon: const Icon(Icons.assignment_outlined),
              label: const Text('Open Inspection'),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Actions
        if (booking.status == BookingStatus.pending) ...[
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => _cancelBooking(context, ref),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.close_rounded, size: 18),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Cancel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => _confirmBooking(context, ref),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Confirm',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ] else if (booking.status == BookingStatus.confirmed) ...[
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => _cancelBooking(context, ref),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.close_rounded, size: 18),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Cancel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => _completeBooking(context, ref),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Mark Complete',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ] else ...[
          // Completed or cancelled: the booking cannot change any more, it can only leave the Live Bookings list.
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => _removeFromList(context, ref),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Remove from list'),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _removeFromList(BuildContext context, WidgetRef ref) async {
    final removed = await confirmAndRemoveBooking(context, ref, booking);
    if (removed && context.mounted) context.pop();
  }

  /// The inspection is on the phone once it has synced. If it was deleted, the
  /// booking starts a new one.
  Future<void> _openInspection(BuildContext context, WidgetRef ref) async {
    final surveys = ref.read(localSurveyRepositoryProvider);
    final sync = ref.read(syncStateProvider.notifier);

    Future<Survey?> onThisPhone(String id) async {
      final survey = await surveys.getSurveyById(id);
      return survey == null || survey.isDeleted ? null : survey;
    }

    void say(String message) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    }

    try {
      var surveyId = booking.surveyId;
      if (surveyId == null) {
        final updated = await ref
            .read(schedulingRepositoryProvider)
            .ensureBookingSurvey(booking.id);
        surveyId = updated.surveyId;
        ref.invalidate(bookingDetailProvider(booking.id));
      }
      if (surveyId == null) return;

      var survey = await onThisPhone(surveyId);
      if (survey == null) {
        // The booking made the inspection on the server and this phone downloads it. That can take a while (the newest
        // surveys come last), so wait for the download, with a message, instead of giving up after a few seconds.
        final id = surveyId;
        survey = await _whileDownloading(context, () async {
          await sync.pullNow();
          var found = await onThisPhone(id);
          if (found == null) {
            // The phone may think it already has everything: ask for everything once more.
            await sync.pullEverything();
            found = await onThisPhone(id);
          }
          return found;
        });
      }
      if (survey == null) {
        say('The inspection could not be downloaded. Please check your connection.');
        return;
      }
      if (context.mounted) context.push(Routes.surveyDetailPath(surveyId));
    } catch (e) {
      say(serverMessageOf(e) ??
          'The inspection could not be opened. Please check your connection.');
    }
  }

  /// Runs [download] behind a "Downloading" message. Null when it takes longer than [limit] or fails.
  Future<Survey?> _whileDownloading(
    BuildContext context,
    Future<Survey?> Function() download, {
    Duration limit = const Duration(seconds: 150),
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
              SizedBox(width: 20),
              Expanded(child: Text('Downloading the inspection…')),
            ],
          ),
        ),
      ),
    ));
    try {
      return await download().timeout(limit);
    } catch (_) {
      return null;
    } finally {
      if (navigator.mounted) navigator.pop();
    }
  }

  Future<void> _confirmBooking(BuildContext context, WidgetRef ref) async {
    await ref
        .read(bookingsNotifierProvider.notifier)
        .updateBookingStatus(booking.id, BookingStatus.confirmed);
    ref.invalidate(bookingDetailProvider(booking.id));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Booking confirmed')),
      );
    }
  }

  Future<void> _cancelBooking(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Booking?'),
        content: const Text('Are you sure you want to cancel this booking?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(bookingsNotifierProvider.notifier)
          .updateBookingStatus(booking.id, BookingStatus.cancelled);
      ref.invalidate(bookingDetailProvider(booking.id));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking cancelled')),
        );
      }
    }
  }

  Future<void> _completeBooking(BuildContext context, WidgetRef ref) async {
    await ref
        .read(bookingsNotifierProvider.notifier)
        .updateBookingStatus(booking.id, BookingStatus.completed);
    ref.invalidate(bookingDetailProvider(booking.id));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Booking marked as completed')),
      );
    }
  }
}

/// Loads the booking, then shows the form with its details filled in.
class EditBookingPage extends ConsumerWidget {
  const EditBookingPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncBooking = ref.watch(bookingDetailProvider(bookingId));
    return asyncBooking.maybeWhen(
      // Loaded once: a refresh must not empty a form being filled in.
      skipLoadingOnRefresh: true,
      data: (booking) => booking == null
          ? Scaffold(
              appBar: AppBar(title: const Text('Edit Booking')),
              body: const Center(child: Text('Booking not found')),
            )
          : CreateBookingPage(key: ValueKey(booking.id), booking: booking),
      error: (_, __) => Scaffold(
        appBar: AppBar(title: const Text('Edit Booking')),
        body: const Center(
          child: Text('Unable to load the booking. Please check your connection.'),
        ),
      ),
      orElse: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

/// Address on separate lines: keeps stored line breaks, otherwise splits the comma-joined legacy form.
String _addressLines(String raw) {
  final v = raw.trim();
  if (v.contains('\n')) return v;
  return v.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).join('\n');
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
