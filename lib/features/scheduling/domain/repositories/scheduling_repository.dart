import '../entities/availability.dart';
import '../entities/availability_exception.dart';
import '../entities/booking.dart';
import '../entities/booking_status.dart';
import '../entities/time_slot.dart';

/// Repository interface for scheduling operations
abstract class SchedulingRepository {
  // Availability
  Future<List<Availability>> getMyAvailability();
  Future<List<Availability>> getAvailability(String userId);
  Future<List<Availability>> setAvailability(List<DayAvailabilityInput> availability);

  // Exceptions
  Future<List<AvailabilityException>> getMyExceptions({
    DateTime? startDate,
    DateTime? endDate,
  });
  Future<List<AvailabilityException>> getExceptions(
    String userId, {
    DateTime? startDate,
    DateTime? endDate,
  });
  Future<AvailabilityException> createException({
    required DateTime date,
    required bool isAvailable,
    String? startTime,
    String? endTime,
    String? reason,
  });
  Future<AvailabilityException> updateException(
    String id, {
    bool? isAvailable,
    String? startTime,
    String? endTime,
    String? reason,
  });
  Future<void> deleteException(String id);

  // Slots
  Future<SlotsResponse> getSlots({
    required String surveyorId,
    required DateTime startDate,
    required DateTime endDate,
    int slotDuration = 60,
  });

  // Bookings
  Future<List<Booking>> listBookings({
    String? surveyorId,
    BookingStatus? status,
    DateTime? startDate,
    DateTime? endDate,
    int page = 1,
    int limit = 20,
  });
  Future<List<Booking>> getMyBookings({
    BookingStatus? status,
    DateTime? startDate,
    DateTime? endDate,
    int page = 1,
    int limit = 20,
    // The Live Bookings list leaves out the bookings that were removed from it; counts still see them.
    bool excludeArchived = false,
  });
  Future<Booking> getBooking(String id);
  Future<Booking> createBooking({
    required String surveyorId,
    required DateTime date,
    required String startTime,
    required String endTime,
    BookingSurveyType surveyType = BookingSurveyType.homeSurvey,
    String? jobRef,
    String? clientName,
    String? clientPhone,
    String? clientEmail,
    String? propertyType,
    String? yearBuilt,
    String? propertyAddress,
    String? addressLine,
    String? city,
    String? town,
    String? postcode,
    String? county,
    String? notes,
    BookingAccessType? accessType,
    String? estateAgentName,
    String? estateAgentPhone,
    String? estateAgentAddress,
    String? estateAgentNotes,
    bool allowOverride = false,
  });
  Future<Booking> updateBooking(
    String id, {
    required DateTime date,
    required String startTime,
    required String endTime,
    required BookingSurveyType surveyType,
    String? jobRef,
    String? clientName,
    String? clientPhone,
    String? clientEmail,
    String? propertyType,
    String? yearBuilt,
    String? propertyAddress,
    String? addressLine,
    String? city,
    String? town,
    String? postcode,
    String? county,
    String? notes,
    BookingAccessType? accessType,
    String? estateAgentName,
    String? estateAgentPhone,
    String? estateAgentAddress,
    String? estateAgentNotes,
    bool allowOverride = false,
  });
  /// The booking's inspection, created now if it has none.
  Future<Booking> ensureBookingSurvey(String id);

  Future<Booking> updateBookingStatus(String id, BookingStatus status);
  Future<Booking> cancelBooking(String id);

  /// Takes a completed or cancelled booking off the Live Bookings list; the booking itself stays.
  Future<Booking> archiveBooking(String id);
}
