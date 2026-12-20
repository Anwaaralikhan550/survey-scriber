import {
  Injectable,
  NotFoundException,
  BadRequestException,
  ForbiddenException,
  ConflictException,
} from '@nestjs/common';
import { EventEmitter2 } from '@nestjs/event-emitter';
import { UserRole, BookingStatus, Prisma, SurveyStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import {
  createSurveyForBooking,
  retireUnstartedSurvey,
  surveyFieldsFromBooking,
} from './booking-survey';
import {
  BookingCreatedEvent,
  BookingStatusChangedEvent,
} from '../notifications/events/booking.events';
import {
  SetAvailabilityDto,
  AvailabilityResponseDto,
  CreateExceptionDto,
  UpdateExceptionDto,
  ExceptionResponseDto,
  CreateBookingDto,
  UpdateBookingDto,
  UpdateBookingStatusDto,
  ListBookingsDto,
  BookingResponseDto,
  BookingListResponseDto,
  GetSlotsDto,
  SlotsResponseDto,
  DaySlotsDto,
  TimeSlotDto,
} from './dto';

interface AuthenticatedUser {
  id: string;
  email: string;
  role: UserRole;
}

@Injectable()
export class SchedulingService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly eventEmitter: EventEmitter2,
  ) {}

  // ===========================
  // AVAILABILITY
  // ===========================

  /**
   * Get weekly availability for a user
   */
  async getAvailability(userId: string): Promise<AvailabilityResponseDto[]> {
    const availability = await this.prisma.surveyorAvailability.findMany({
      where: { userId },
      orderBy: { dayOfWeek: 'asc' },
    });

    return availability.map((a) => ({
      id: a.id,
      userId: a.userId,
      dayOfWeek: a.dayOfWeek,
      startTime: a.startTime,
      endTime: a.endTime,
      isActive: a.isActive,
      createdAt: a.createdAt,
      updatedAt: a.updatedAt,
    }));
  }

  /**
   * Set weekly availability (bulk upsert)
   */
  async setAvailability(
    userId: string,
    dto: SetAvailabilityDto,
    currentUser: AuthenticatedUser,
  ): Promise<AvailabilityResponseDto[]> {
    // RBAC: Surveyors can only update their own availability
    if (currentUser.role === UserRole.SURVEYOR && currentUser.id !== userId) {
      throw new ForbiddenException('You can only update your own availability');
    }

    // Validate time order
    for (const day of dto.availability) {
      if (!this.isTimeOrderValid(day.startTime, day.endTime)) {
        throw new BadRequestException(
          `End time must be after start time for day ${day.dayOfWeek}`,
        );
      }
    }

    // Use transaction for atomic update
    await this.prisma.$transaction(async (tx) => {
      // Delete existing availability for this user
      await tx.surveyorAvailability.deleteMany({ where: { userId } });

      // Create new entries
      for (const day of dto.availability) {
        await tx.surveyorAvailability.create({
          data: {
            userId,
            dayOfWeek: day.dayOfWeek,
            startTime: day.startTime,
            endTime: day.endTime,
            isActive: day.isActive ?? true,
          },
        });
      }
    });

    return this.getAvailability(userId);
  }

  // ===========================
  // EXCEPTIONS
  // ===========================

  /**
   * Get availability exceptions for a user
   */
  async getExceptions(
    userId: string,
    startDate?: string,
    endDate?: string,
  ): Promise<ExceptionResponseDto[]> {
    const where: any = { userId };

    if (startDate || endDate) {
      where.date = {};
      if (startDate) {
        where.date.gte = new Date(startDate);
      }
      if (endDate) {
        where.date.lte = new Date(endDate);
      }
    }

    const exceptions = await this.prisma.availabilityException.findMany({
      where,
      orderBy: { date: 'asc' },
    });

    return exceptions.map((e) => ({
      id: e.id,
      userId: e.userId,
      date: e.date.toISOString().split('T')[0],
      isAvailable: e.isAvailable,
      startTime: e.startTime ?? undefined,
      endTime: e.endTime ?? undefined,
      reason: e.reason ?? undefined,
      createdAt: e.createdAt,
      updatedAt: e.updatedAt,
    }));
  }

  /**
   * Create an availability exception
   */
  async createException(
    userId: string,
    dto: CreateExceptionDto,
    currentUser: AuthenticatedUser,
  ): Promise<ExceptionResponseDto> {
    // RBAC check
    if (currentUser.role === UserRole.SURVEYOR && currentUser.id !== userId) {
      throw new ForbiddenException('You can only create your own exceptions');
    }

    // Validate date is not in the past
    const exceptionDate = new Date(dto.date);
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    if (exceptionDate < today) {
      throw new BadRequestException('Cannot create exception for past dates');
    }

    // If available, validate time order
    if (dto.isAvailable && dto.startTime && dto.endTime) {
      if (!this.isTimeOrderValid(dto.startTime, dto.endTime)) {
        throw new BadRequestException('End time must be after start time');
      }
    }

    // Check for existing exception on this date
    const existing = await this.prisma.availabilityException.findUnique({
      where: { userId_date: { userId, date: exceptionDate } },
    });

    if (existing) {
      throw new BadRequestException('Exception already exists for this date');
    }

    const exception = await this.prisma.availabilityException.create({
      data: {
        userId,
        date: exceptionDate,
        isAvailable: dto.isAvailable,
        startTime: dto.startTime,
        endTime: dto.endTime,
        reason: dto.reason,
      },
    });

    return {
      id: exception.id,
      userId: exception.userId,
      date: exception.date.toISOString().split('T')[0],
      isAvailable: exception.isAvailable,
      startTime: exception.startTime ?? undefined,
      endTime: exception.endTime ?? undefined,
      reason: exception.reason ?? undefined,
      createdAt: exception.createdAt,
      updatedAt: exception.updatedAt,
    };
  }

  /**
   * Update an availability exception
   */
  async updateException(
    id: string,
    dto: UpdateExceptionDto,
    currentUser: AuthenticatedUser,
  ): Promise<ExceptionResponseDto> {
    const exception = await this.prisma.availabilityException.findUnique({
      where: { id },
    });

    if (!exception) {
      throw new NotFoundException('Exception not found');
    }

    // RBAC check
    if (
      currentUser.role === UserRole.SURVEYOR &&
      exception.userId !== currentUser.id
    ) {
      throw new ForbiddenException('You can only update your own exceptions');
    }

    // Validate time order if both times are being updated
    const newStartTime = dto.startTime ?? exception.startTime;
    const newEndTime = dto.endTime ?? exception.endTime;
    const newIsAvailable = dto.isAvailable ?? exception.isAvailable;

    if (newIsAvailable && newStartTime && newEndTime) {
      if (!this.isTimeOrderValid(newStartTime, newEndTime)) {
        throw new BadRequestException('End time must be after start time');
      }
    }

    const updated = await this.prisma.availabilityException.update({
      where: { id },
      data: {
        isAvailable: dto.isAvailable,
        startTime: dto.startTime,
        endTime: dto.endTime,
        reason: dto.reason,
      },
    });

    return {
      id: updated.id,
      userId: updated.userId,
      date: updated.date.toISOString().split('T')[0],
      isAvailable: updated.isAvailable,
      startTime: updated.startTime ?? undefined,
      endTime: updated.endTime ?? undefined,
      reason: updated.reason ?? undefined,
      createdAt: updated.createdAt,
      updatedAt: updated.updatedAt,
    };
  }

  /**
   * Delete an availability exception
   */
  async deleteException(
    id: string,
    currentUser: AuthenticatedUser,
  ): Promise<{ success: boolean }> {
    const exception = await this.prisma.availabilityException.findUnique({
      where: { id },
    });

    if (!exception) {
      throw new NotFoundException('Exception not found');
    }

    // RBAC check
    if (
      currentUser.role === UserRole.SURVEYOR &&
      exception.userId !== currentUser.id
    ) {
      throw new ForbiddenException('You can only delete your own exceptions');
    }

    await this.prisma.availabilityException.delete({ where: { id } });

    return { success: true };
  }

  // ===========================
  // SLOTS
  // ===========================

  /**
   * Get available slots for a surveyor in a date range
   */
  async getSlots(dto: GetSlotsDto): Promise<SlotsResponseDto> {
    const slotDuration = dto.slotDuration ?? 60;
    const startDate = new Date(dto.startDate);
    const endDate = new Date(dto.endDate);

    // Validate date range
    if (endDate < startDate) {
      throw new BadRequestException('End date must be after start date');
    }

    // Limit range to 31 days
    const daysDiff = Math.ceil(
      (endDate.getTime() - startDate.getTime()) / (1000 * 60 * 60 * 24),
    );
    if (daysDiff > 31) {
      throw new BadRequestException('Date range cannot exceed 31 days');
    }

    // Verify surveyor exists
    const surveyor = await this.prisma.user.findUnique({
      where: { id: dto.surveyorId },
    });
    if (!surveyor) {
      throw new NotFoundException('Surveyor not found');
    }

    // Get availability and exceptions
    const availability = await this.prisma.surveyorAvailability.findMany({
      where: { userId: dto.surveyorId, isActive: true },
    });

    const exceptions = await this.prisma.availabilityException.findMany({
      where: {
        userId: dto.surveyorId,
        date: { gte: startDate, lte: endDate },
      },
    });

    // Get existing bookings
    const bookings = await this.prisma.booking.findMany({
      where: {
        surveyorId: dto.surveyorId,
        date: { gte: startDate, lte: endDate },
        status: { not: BookingStatus.CANCELLED },
      },
    });

    // Build exception map for quick lookup
    const exceptionMap = new Map<string, typeof exceptions[0]>();
    for (const exc of exceptions) {
      exceptionMap.set(exc.date.toISOString().split('T')[0], exc);
    }

    // Build booking map by date
    const bookingMap = new Map<string, typeof bookings>();
    for (const booking of bookings) {
      const dateKey = booking.date.toISOString().split('T')[0];
      if (!bookingMap.has(dateKey)) {
        bookingMap.set(dateKey, []);
      }
      bookingMap.get(dateKey)!.push(booking);
    }

    // Generate days
    const days: DaySlotsDto[] = [];
    const currentDate = new Date(startDate);

    while (currentDate <= endDate) {
      const dateStr = currentDate.toISOString().split('T')[0];
      const dayOfWeek = currentDate.getDay();

      // Check for exception
      const exception = exceptionMap.get(dateStr);

      // Get base availability for this day
      const dayAvailability = availability.find(
        (a) => a.dayOfWeek === dayOfWeek,
      );

      let isWorkingDay = false;
      let workStart: string | null = null;
      let workEnd: string | null = null;
      let exceptionReason: string | undefined;

      if (exception) {
        // Exception overrides base availability
        isWorkingDay = exception.isAvailable;
        workStart = exception.startTime;
        workEnd = exception.endTime;
        exceptionReason = exception.reason ?? undefined;
      } else if (dayAvailability) {
        // Use base availability
        isWorkingDay = true;
        workStart = dayAvailability.startTime;
        workEnd = dayAvailability.endTime;
      }

      // Generate slots for this day
      const slots: TimeSlotDto[] = [];

      if (isWorkingDay && workStart && workEnd) {
        const dayBookings = bookingMap.get(dateStr) ?? [];
        const generatedSlots = this.generateTimeSlots(
          workStart,
          workEnd,
          slotDuration,
        );

        for (const slot of generatedSlots) {
          // Check if slot overlaps with any booking
          const overlappingBooking = dayBookings.find((b) =>
            this.timesOverlap(slot.start, slot.end, b.startTime, b.endTime),
          );

          slots.push({
            date: dateStr,
            startTime: slot.start,
            endTime: slot.end,
            isAvailable: !overlappingBooking,
            bookingId: overlappingBooking?.id,
          });
        }
      }

      days.push({
        date: dateStr,
        dayOfWeek,
        isWorkingDay,
        exceptionReason,
        slots,
      });

      // Move to next day
      currentDate.setDate(currentDate.getDate() + 1);
    }

    return {
      surveyorId: dto.surveyorId,
      startDate: dto.startDate,
      endDate: dto.endDate,
      slotDuration,
      days,
    };
  }

  // ===========================
  // BOOKINGS
  // ===========================

  /**
   * List bookings with filters and pagination
   */
  async listBookings(
    query: ListBookingsDto,
    currentUser: AuthenticatedUser,
  ): Promise<BookingListResponseDto> {
    const page = query.page ?? 1;
    const limit = Math.min(query.limit ?? 20, 100);
    const skip = (page - 1) * limit;

    const where: any = {};

    // RBAC: Viewers and Surveyors can only see their own bookings
    if (currentUser.role === UserRole.VIEWER) {
      // Viewers can see bookings but with limited access
      // For now, they can view all bookings (read-only enforced at update/delete)
    }

    if (query.surveyorId) {
      where.surveyorId = query.surveyorId;
    }

    if (query.status) {
      where.status = query.status;
    }

    // Only the Live Bookings list asks for this; counts and every other reader still see the removed bookings.
    if (query.excludeArchived) {
      where.archivedAt = null;
    }

    if (query.startDate || query.endDate) {
      where.date = {};
      if (query.startDate) {
        where.date.gte = new Date(query.startDate);
      }
      if (query.endDate) {
        where.date.lte = new Date(query.endDate);
      }
    }

    const [bookings, total] = await Promise.all([
      this.prisma.booking.findMany({
        where,
        skip,
        take: limit,
        orderBy: [{ date: 'asc' }, { startTime: 'asc' }],
        include: {
          surveyor: {
            select: { id: true, firstName: true, lastName: true, email: true },
          },
        },
      }),
      this.prisma.booking.count({ where }),
    ]);

    return {
      data: bookings.map((b) => this.mapBookingToResponse(b)),
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
    };
  }

  /**
   * Get bookings for the current user (as surveyor)
   */
  async getMyBookings(
    currentUser: AuthenticatedUser,
    query: ListBookingsDto,
  ): Promise<BookingListResponseDto> {
    return this.listBookings(
      { ...query, surveyorId: currentUser.id },
      currentUser,
    );
  }

  /**
   * Get a single booking by ID
   */
  async getBooking(
    id: string,
    currentUser: AuthenticatedUser,
  ): Promise<BookingResponseDto> {
    const booking = await this.prisma.booking.findUnique({
      where: { id },
      include: {
        surveyor: {
          select: { id: true, firstName: true, lastName: true, email: true },
        },
      },
    });

    if (!booking) {
      throw new NotFoundException('Booking not found');
    }

    // RBAC: Surveyors can only view their own assigned bookings
    // ADMIN and MANAGER can view all bookings
    // VIEWER can view all bookings (read-only access)
    if (
      currentUser.role === UserRole.SURVEYOR &&
      booking.surveyorId !== currentUser.id
    ) {
      throw new ForbiddenException(
        'Surveyors can only view bookings assigned to them',
      );
    }

    return this.mapBookingToResponse(booking);
  }

  /**
   * Create a new booking
   */
  async createBooking(
    dto: CreateBookingDto,
    currentUser: AuthenticatedUser,
  ): Promise<BookingResponseDto> {
    // Validate surveyor exists
    const surveyor = await this.prisma.user.findUnique({
      where: { id: dto.surveyorId },
    });
    if (!surveyor) {
      throw new NotFoundException('Surveyor not found');
    }

    // Validate time order
    if (!this.isTimeOrderValid(dto.startTime, dto.endTime)) {
      throw new BadRequestException('End time must be after start time');
    }

    // Validate date is not in the past
    const bookingDate = new Date(dto.date);
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    if (bookingDate < today) {
      throw new BadRequestException('Cannot create booking for past dates');
    }

    // Check surveyor availability
    const dayOfWeek = bookingDate.getDay();
    const availability = await this.prisma.surveyorAvailability.findUnique({
      where: { userId_dayOfWeek: { userId: dto.surveyorId, dayOfWeek } },
    });

    // Check for exception on this date
    const exception = await this.prisma.availabilityException.findUnique({
      where: { userId_date: { userId: dto.surveyorId, date: bookingDate } },
    });

    let isAvailable = false;
    let workStart: string | null = null;
    let workEnd: string | null = null;

    if (exception) {
      isAvailable = exception.isAvailable;
      workStart = exception.startTime;
      workEnd = exception.endTime;
    } else if (availability && availability.isActive) {
      isAvailable = true;
      workStart = availability.startTime;
      workEnd = availability.endTime;
    }

    // No availability record at all = the surveyor has never set working hours.
    // Treat that as available (bookings are created by the surveyors themselves);
    // only an explicit "not available" exception or an inactive/closed day blocks.
    const hasSchedule = !!exception || !!availability;
    if (hasSchedule && !isAvailable) {
      throw new BadRequestException('Surveyor is not available on this date');
    }

    // Check if booking time falls within working hours
    // Uses minute-based comparison to avoid string comparison issues
    // Outside working hours and an overlapping booking are the two reasons the user may confirm (allowOverride, client
    // 15 Dec 2026); both are collected before the booking is refused so the user is told once.
    let hoursReason: string | null = null;
    if (workStart && workEnd) {
      if (!this.isWithinWorkingHours(dto.startTime, dto.endTime, workStart, workEnd)) {
        hoursReason = `Booking must be within working hours (${workStart} - ${workEnd})`;
      }
    }

    // Create booking with race-condition protection
    // Uses SERIALIZABLE transaction + unique constraint as safety net
    let booking;
    try {
      booking = await this.prisma.$transaction(
        async (tx) => {
          // Check for double-booking INSIDE transaction
          const existingBookings = await tx.booking.findMany({
            where: {
              surveyorId: dto.surveyorId,
              date: bookingDate,
              status: { not: BookingStatus.CANCELLED },
            },
          });

          let overlapReason: string | null = null;
          for (const existing of existingBookings) {
            if (
              this.timesOverlap(
                dto.startTime,
                dto.endTime,
                existing.startTime,
                existing.endTime,
              )
            ) {
              overlapReason = `Time slot overlaps with existing booking (${existing.startTime} - ${existing.endTime})`;
              break;
            }
          }
          const reasons = [
            ...(hoursReason ? [{ code: 'WORKING_HOURS', message: hoursReason }] : []),
            ...(overlapReason ? [{ code: 'OVERLAP', message: overlapReason }] : []),
          ];
          if (reasons.length > 0 && !dto.allowOverride) {
            throw this.overridableError(reasons);
          }

          // Create booking INSIDE same transaction, with its inspection
          const surveyId = await createSurveyForBooking(tx, {
            surveyorId: dto.surveyorId,
            surveyType: dto.surveyType ?? 'home_survey',
            jobRef: dto.jobRef ?? null,
            clientName: dto.clientName ?? null,
            postcode: dto.postcode ?? null,
            propertyAddress: dto.propertyAddress ?? null,
            date: bookingDate,
          });

          return tx.booking.create({
            data: {
              surveyId,
              surveyorId: dto.surveyorId,
              date: bookingDate,
              startTime: dto.startTime,
              endTime: dto.endTime,
              status: BookingStatus.PENDING,
              overridden: reasons.length > 0,
              clientName: dto.clientName,
              clientPhone: dto.clientPhone,
              clientEmail: dto.clientEmail,
              propertyAddress: dto.propertyAddress,
              notes: dto.notes,
              surveyType: dto.surveyType ?? 'home_survey',
              jobRef: dto.jobRef,
              propertyType: dto.propertyType,
              yearBuilt: dto.yearBuilt,
              addressLine: dto.addressLine,
              city: dto.city,
              town: dto.town,
              postcode: dto.postcode,
              county: dto.county,
              accessType: dto.accessType,
              estateAgentName: dto.estateAgentName,
              estateAgentPhone: dto.estateAgentPhone,
              estateAgentAddress: dto.estateAgentAddress,
              estateAgentNotes: dto.estateAgentNotes,
              createdById: currentUser.id,
            },
            include: {
              surveyor: {
                select: { id: true, firstName: true, lastName: true, email: true },
              },
              client: true,
            },
          });
        },
        {
          isolationLevel: Prisma.TransactionIsolationLevel.Serializable,
        },
      );
    } catch (error) {
      // Handle unique constraint violation (P2002) - database-level safety net
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      ) {
        throw new ConflictException(
          'This time slot has just been booked. Please select a different time.',
        );
      }
      // Re-throw other errors (including BadRequestException from overlap check)
      throw error;
    }

    // Emit booking created event for notifications
    const createdByUser = await this.prisma.user.findUnique({
      where: { id: currentUser.id },
    });
    if (createdByUser) {
      this.eventEmitter.emit(
        BookingCreatedEvent.eventName,
        new BookingCreatedEvent(booking as any, createdByUser),
      );
    }

    return this.mapBookingToResponse(booking);
  }

  /**
   * Update a booking
   */
  async updateBooking(
    id: string,
    dto: UpdateBookingDto,
    currentUser: AuthenticatedUser,
  ): Promise<BookingResponseDto> {
    const booking = await this.prisma.booking.findUnique({ where: { id } });

    if (!booking) {
      throw new NotFoundException('Booking not found');
    }

    // RBAC check - enforce consistent authorization rules
    // Surveyors can ONLY update bookings where they are the assigned surveyor
    // This prevents surveyors from modifying bookings they created for other surveyors
    if (currentUser.role === UserRole.SURVEYOR) {
      if (booking.surveyorId !== currentUser.id) {
        throw new ForbiddenException(
          'Surveyors can only update bookings assigned to them',
        );
      }
    } else if (currentUser.role === UserRole.VIEWER) {
      throw new ForbiddenException('Viewers cannot update bookings');
    }

    const linkedSurvey = booking.surveyId
      ? await this.prisma.survey.findUnique({
          where: { id: booking.surveyId },
          include: {
            sections: {
              where: { answers: { some: {} } },
              select: { id: true },
              take: 1,
            },
          },
        })
      : null;

    const surveyType = dto.surveyType ?? booking.surveyType;
    if (
      surveyType !== booking.surveyType &&
      linkedSurvey &&
      (linkedSurvey.status !== SurveyStatus.DRAFT ||
        linkedSurvey.sections.length > 0)
    ) {
      throw new BadRequestException(
        'The survey type cannot change once the inspection has started',
      );
    }

    // If date or time is being updated, validate
    const newDate = dto.date ? new Date(dto.date) : booking.date;
    const newStartTime = dto.startTime ?? booking.startTime;
    const newEndTime = dto.endTime ?? booking.endTime;

    if (dto.startTime || dto.endTime) {
      if (!this.isTimeOrderValid(newStartTime, newEndTime)) {
        throw new BadRequestException('End time must be after start time');
      }
    }

    const fields = {
      date: dto.date ? newDate : undefined,
      startTime: dto.startTime,
      endTime: dto.endTime,
      clientName: dto.clientName,
      clientPhone: dto.clientPhone,
      clientEmail: dto.clientEmail,
      propertyAddress: dto.propertyAddress,
      notes: dto.notes,
      surveyType: dto.surveyType,
      jobRef: dto.jobRef,
      propertyType: dto.propertyType,
      yearBuilt: dto.yearBuilt,
      addressLine: dto.addressLine,
      city: dto.city,
      town: dto.town,
      postcode: dto.postcode,
      county: dto.county,
      accessType: dto.accessType,
      estateAgentName: dto.estateAgentName,
      estateAgentPhone: dto.estateAgentPhone,
      estateAgentAddress: dto.estateAgentAddress,
      estateAgentNotes: dto.estateAgentNotes,
    };

    // Saving a booking with its time unchanged, or a cancelled one, books no new slot.
    const slotChanged =
      booking.status !== BookingStatus.CANCELLED &&
      (newDate.getTime() !== booking.date.getTime() ||
        newStartTime !== booking.startTime ||
        newEndTime !== booking.endTime);

    let updated;
    try {
      updated = await this.prisma.$transaction(
        async (tx) => {
          let slotOverridden = false;
          if (slotChanged) {
            const existingBookings = await tx.booking.findMany({
              where: {
                surveyorId: booking.surveyorId,
                date: newDate,
                status: { not: BookingStatus.CANCELLED },
                id: { not: id },
              },
            });

            for (const existing of existingBookings) {
              if (
                this.timesOverlap(
                  newStartTime,
                  newEndTime,
                  existing.startTime,
                  existing.endTime,
                )
              ) {
                if (!dto.allowOverride) {
                  throw this.overridableError([
                    {
                      code: 'OVERLAP',
                      message: `Time slot overlaps with existing booking (${existing.startTime} - ${existing.endTime})`,
                    },
                  ]);
                }
                slotOverridden = true;
                break;
              }
            }
          }

          const saved = await tx.booking.update({
            where: { id },
            data: slotChanged ? { ...fields, overridden: slotOverridden } : fields,
            include: {
              surveyor: {
                select: { id: true, firstName: true, lastName: true, email: true },
              },
            },
          });

          // The inspection shows what the booking says.
          if (linkedSurvey && linkedSurvey.deletedAt === null) {
            await tx.survey.update({
              where: { id: linkedSurvey.id },
              data: surveyFieldsFromBooking(saved),
            });
          }
          return saved;
        },
        // SERIALIZABLE when the slot changes (race-condition prone)
        slotChanged
          ? { isolationLevel: Prisma.TransactionIsolationLevel.Serializable }
          : undefined,
      );
    } catch (error) {
      // Handle unique constraint violation (P2002) - database-level safety net
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      ) {
        throw new ConflictException(
          'This time slot has just been booked. Please select a different time.',
        );
      }
      throw error;
    }

    return this.mapBookingToResponse(updated);
  }

  /**
   * The booking's inspection, created now if it has none (its inspection was
   * deleted, for example).
   */
  async ensureBookingSurvey(
    id: string,
    currentUser: AuthenticatedUser,
  ): Promise<BookingResponseDto> {
    const booking = await this.prisma.booking.findUnique({ where: { id } });
    if (!booking) {
      throw new NotFoundException('Booking not found');
    }
    if (currentUser.role === UserRole.VIEWER) {
      throw new ForbiddenException('Viewers cannot start an inspection');
    }
    if (
      currentUser.role === UserRole.SURVEYOR &&
      booking.surveyorId !== currentUser.id
    ) {
      throw new ForbiddenException(
        'Surveyors can only start inspections for their own bookings',
      );
    }
    if (booking.status === BookingStatus.CANCELLED) {
      throw new BadRequestException('This booking has been cancelled');
    }

    const saved = await this.prisma.$transaction(async (tx) => {
      const current = await tx.booking.findUniqueOrThrow({ where: { id } });
      if (current.surveyId) return current;
      const surveyId = await createSurveyForBooking(tx, current);
      return tx.booking.update({ where: { id }, data: { surveyId } });
    });
    return this.mapBookingToResponse(saved);
  }

  /**
   * Valid booking status transitions (state machine)
   * PENDING → CONFIRMED, CANCELLED
   * CONFIRMED → COMPLETED, CANCELLED
   * COMPLETED → (terminal state, no transitions allowed)
   * CANCELLED → (terminal state, no transitions allowed)
   */
  private readonly VALID_BOOKING_TRANSITIONS: Record<BookingStatus, BookingStatus[]> = {
    [BookingStatus.PENDING]: [BookingStatus.CONFIRMED, BookingStatus.CANCELLED],
    [BookingStatus.CONFIRMED]: [BookingStatus.COMPLETED, BookingStatus.CANCELLED],
    [BookingStatus.COMPLETED]: [], // Terminal state
    [BookingStatus.CANCELLED]: [], // Terminal state
  };

  /**
   * Validate booking status transition
   */
  private validateBookingTransition(
    currentStatus: BookingStatus,
    newStatus: BookingStatus,
  ): void {
    if (currentStatus === newStatus) {
      return; // No-op transition is allowed
    }

    const allowedTransitions = this.VALID_BOOKING_TRANSITIONS[currentStatus];
    if (!allowedTransitions.includes(newStatus)) {
      throw new BadRequestException(
        `Cannot transition booking from ${currentStatus} to ${newStatus}. ` +
        `Allowed transitions from ${currentStatus}: ${allowedTransitions.length > 0 ? allowedTransitions.join(', ') : 'none (terminal state)'}`,
      );
    }
  }

  /**
   * Update booking status
   */
  async updateBookingStatus(
    id: string,
    dto: UpdateBookingStatusDto,
    currentUser: AuthenticatedUser,
  ): Promise<BookingResponseDto> {
    const booking = await this.prisma.booking.findUnique({ where: { id } });

    if (!booking) {
      throw new NotFoundException('Booking not found');
    }

    // RBAC check: Surveyors can only update status of their own assigned bookings
    // ADMIN and MANAGER can update any booking status
    if (currentUser.role === UserRole.SURVEYOR) {
      if (booking.surveyorId !== currentUser.id) {
        throw new ForbiddenException(
          'Surveyors can only update status of bookings assigned to them',
        );
      }
    } else if (currentUser.role === UserRole.VIEWER) {
      throw new ForbiddenException('Viewers cannot update booking status');
    }

    // Validate state transition
    this.validateBookingTransition(booking.status, dto.status);

    const previousStatus = booking.status;
    if (dto.status === BookingStatus.CANCELLED) {
      await retireUnstartedSurvey(this.prisma, booking.surveyId);
    }
    const updated = await this.prisma.booking.update({
      where: { id },
      data: { status: dto.status },
      include: {
        surveyor: {
          select: { id: true, firstName: true, lastName: true, email: true },
        },
        client: true,
      },
    });

    // Emit status change event for notifications
    if (previousStatus !== dto.status) {
      const changedByUser = await this.prisma.user.findUnique({
        where: { id: currentUser.id },
      });
      if (changedByUser) {
        this.eventEmitter.emit(
          BookingStatusChangedEvent.eventName,
          new BookingStatusChangedEvent(
            updated as any,
            previousStatus,
            dto.status,
            changedByUser,
          ),
        );
      }
    }

    return this.mapBookingToResponse(updated);
  }

  /**
   * Cancel a booking (sets status to CANCELLED)
   */
  async cancelBooking(
    id: string,
    currentUser: AuthenticatedUser,
  ): Promise<BookingResponseDto> {
    const booking = await this.prisma.booking.findUnique({ where: { id } });

    if (!booking) {
      throw new NotFoundException('Booking not found');
    }

    // RBAC check
    if (
      currentUser.role !== UserRole.ADMIN &&
      currentUser.role !== UserRole.MANAGER
    ) {
      throw new ForbiddenException('Only admins and managers can cancel bookings');
    }

    // Cannot cancel an already cancelled booking
    if (booking.status === BookingStatus.CANCELLED) {
      throw new BadRequestException('Booking is already cancelled');
    }

    // Validate state transition - only PENDING and CONFIRMED bookings can be cancelled
    this.validateBookingTransition(booking.status, BookingStatus.CANCELLED);

    const previousStatus = booking.status;
    await retireUnstartedSurvey(this.prisma, booking.surveyId);
    const updated = await this.prisma.booking.update({
      where: { id },
      data: { status: BookingStatus.CANCELLED },
      include: {
        surveyor: {
          select: { id: true, firstName: true, lastName: true, email: true },
        },
        client: true,
      },
    });

    // Emit cancellation event for notifications
    const cancelledByUser = await this.prisma.user.findUnique({
      where: { id: currentUser.id },
    });
    if (cancelledByUser) {
      this.eventEmitter.emit(
        BookingStatusChangedEvent.eventName,
        new BookingStatusChangedEvent(
          updated as any,
          previousStatus,
          BookingStatus.CANCELLED,
          cancelledByUser,
        ),
      );
    }

    return this.mapBookingToResponse(updated);
  }

  /**
   * Remove a finished booking from the Live Bookings list (the row, its inspection and its reports stay).
   * Only COMPLETED and CANCELLED bookings: a live one is cancelled first, which keeps the state machine as it is.
   * Admins and managers can do it for any booking, a surveyor for their own.
   */
  async archiveBooking(
    id: string,
    currentUser: AuthenticatedUser,
  ): Promise<BookingResponseDto> {
    const booking = await this.prisma.booking.findUnique({ where: { id } });

    if (!booking) {
      throw new NotFoundException('Booking not found');
    }

    if (currentUser.role === UserRole.SURVEYOR) {
      if (booking.surveyorId !== currentUser.id) {
        throw new ForbiddenException(
          'Surveyors can only remove bookings assigned to them',
        );
      }
    } else if (currentUser.role === UserRole.VIEWER) {
      throw new ForbiddenException('Viewers cannot remove bookings');
    }

    if (
      booking.status !== BookingStatus.COMPLETED &&
      booking.status !== BookingStatus.CANCELLED
    ) {
      throw new BadRequestException(
        'Only completed or cancelled bookings can be removed from the list. Cancel the booking first.',
      );
    }

    // Asking twice keeps the first time.
    const updated = await this.prisma.booking.update({
      where: { id },
      data: { archivedAt: booking.archivedAt ?? new Date() },
      include: {
        surveyor: {
          select: { id: true, firstName: true, lastName: true, email: true },
        },
        client: true,
      },
    });

    return this.mapBookingToResponse(updated);
  }

  // ===========================
  // HELPER METHODS
  // ===========================

  /**
   * Convert HH:MM time string to minutes since midnight.
   * Normalizes time format for consistent comparisons.
   */
  private timeToMinutes(time: string): number {
    const parts = time.split(':').map(Number);
    const hours = parts[0] || 0;
    const minutes = parts[1] || 0;
    return hours * 60 + minutes;
  }

  /**
   * Check if end time is after start time
   */
  private isTimeOrderValid(startTime: string, endTime: string): boolean {
    const startMinutes = this.timeToMinutes(startTime);
    const endMinutes = this.timeToMinutes(endTime);
    return endMinutes > startMinutes;
  }

  /**
   * Check if a time range falls within working hours.
   * Uses minute-based comparison for reliability.
   */
  private isWithinWorkingHours(
    bookingStart: string,
    bookingEnd: string,
    workStart: string,
    workEnd: string,
  ): boolean {
    const bookingStartMin = this.timeToMinutes(bookingStart);
    const bookingEndMin = this.timeToMinutes(bookingEnd);
    const workStartMin = this.timeToMinutes(workStart);
    const workEndMin = this.timeToMinutes(workEnd);

    return bookingStartMin >= workStartMin && bookingEndMin <= workEndMin;
  }

  /**
   * Check if two time ranges overlap.
   * Uses minute-based comparison for reliability.
   */
  private timesOverlap(
    start1: string,
    end1: string,
    start2: string,
    end2: string,
  ): boolean {
    const start1Min = this.timeToMinutes(start1);
    const end1Min = this.timeToMinutes(end1);
    const start2Min = this.timeToMinutes(start2);
    const end2Min = this.timeToMinutes(end2);

    // Overlap: (start1 < end2) AND (end1 > start2)
    return start1Min < end2Min && end1Min > start2Min;
  }

  /**
   * Generate time slots within a time range
   */
  private generateTimeSlots(
    startTime: string,
    endTime: string,
    durationMinutes: number,
  ): { start: string; end: string }[] {
    const slots: { start: string; end: string }[] = [];

    const [startHour, startMin] = startTime.split(':').map(Number);
    const [endHour, endMin] = endTime.split(':').map(Number);

    let currentMinutes = startHour * 60 + startMin;
    const endMinutes = endHour * 60 + endMin;

    while (currentMinutes + durationMinutes <= endMinutes) {
      const slotStart = this.minutesToTime(currentMinutes);
      const slotEnd = this.minutesToTime(currentMinutes + durationMinutes);

      slots.push({ start: slotStart, end: slotEnd });

      currentMinutes += durationMinutes;
    }

    return slots;
  }

  /**
   * Convert minutes since midnight to HH:MM string
   */
  private minutesToTime(minutes: number): string {
    const hours = Math.floor(minutes / 60);
    const mins = minutes % 60;
    return `${hours.toString().padStart(2, '0')}:${mins.toString().padStart(2, '0')}`;
  }

  /**
   * Map booking entity to response DTO
   */
  /**
   * 400 the app can recognise: the booking is refused for reasons the user may confirm. The app shows them, and on a
   * yes sends the same booking again with allowOverride true.
   */
  private overridableError(reasons: { code: string; message: string }[]): BadRequestException {
    return new BadRequestException({
      message: reasons.map((r) => r.message).join('. '),
      error: 'BOOKING_OVERRIDABLE',
      details: { reasons: reasons.map((r) => r.code) },
    });
  }

  private mapBookingToResponse(booking: any): BookingResponseDto {
    return {
      id: booking.id,
      surveyId: booking.surveyId ?? undefined,
      surveyorId: booking.surveyorId,
      date: booking.date.toISOString().split('T')[0],
      startTime: booking.startTime,
      endTime: booking.endTime,
      status: booking.status,
      clientName: booking.clientName ?? undefined,
      clientPhone: booking.clientPhone ?? undefined,
      clientEmail: booking.clientEmail ?? undefined,
      propertyAddress: booking.propertyAddress ?? undefined,
      notes: booking.notes ?? undefined,
      overridden: booking.overridden ?? false,
      surveyType: booking.surveyType ?? undefined,
      jobRef: booking.jobRef ?? undefined,
      propertyType: booking.propertyType ?? undefined,
      yearBuilt: booking.yearBuilt ?? undefined,
      addressLine: booking.addressLine ?? undefined,
      city: booking.city ?? undefined,
      town: booking.town ?? undefined,
      postcode: booking.postcode ?? undefined,
      county: booking.county ?? undefined,
      accessType: booking.accessType ?? undefined,
      estateAgentName: booking.estateAgentName ?? undefined,
      estateAgentPhone: booking.estateAgentPhone ?? undefined,
      estateAgentAddress: booking.estateAgentAddress ?? undefined,
      estateAgentNotes: booking.estateAgentNotes ?? undefined,
      createdById: booking.createdById,
      createdAt: booking.createdAt,
      updatedAt: booking.updatedAt,
      surveyor: booking.surveyor
        ? {
            id: booking.surveyor.id,
            firstName: booking.surveyor.firstName ?? '',
            lastName: booking.surveyor.lastName ?? '',
            email: booking.surveyor.email,
          }
        : undefined,
    };
  }
}
