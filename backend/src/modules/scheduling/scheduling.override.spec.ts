import { Test, TestingModule } from '@nestjs/testing';
import { BadRequestException } from '@nestjs/common';
import { BookingStatus, UserRole } from '@prisma/client';
import { EventEmitter2 } from '@nestjs/event-emitter';
import { SchedulingService } from './scheduling.service';
import { PrismaService } from '../prisma/prisma.service';

/**
 * Client 15 Dec 2026: "App should allow user to override double booking and outside working hours prompt when flagged.
 * User should be allowed to proceed with the booking."
 * The server still refuses, with a 400 the app recognises (error BOOKING_OVERRIDABLE); the same booking sent again with
 * allowOverride is made and marked overridden.
 */
describe('SchedulingService bookings: override of working hours and double booking', () => {
  let service: SchedulingService;
  const surveyorId = '550e8400-e29b-41d4-a716-446655440000';
  const currentUser = { id: surveyorId, email: 's@x.com', role: UserRole.SURVEYOR } as any;

  const tomorrow = () => {
    const d = new Date();
    d.setDate(d.getDate() + 1);
    return d.toISOString().slice(0, 10);
  };

  const prisma = {
    user: { findUnique: jest.fn() },
    surveyorAvailability: { findUnique: jest.fn() },
    availabilityException: { findUnique: jest.fn() },
    booking: { findMany: jest.fn(), create: jest.fn(), findUnique: jest.fn(), update: jest.fn() },
    survey: { create: jest.fn(async () => ({ id: 's1' })), findUnique: jest.fn() },
    $transaction: jest.fn(),
  };

  const stored = (data: any) => ({
    id: 'b1',
    status: BookingStatus.PENDING,
    surveyor: { id: surveyorId, firstName: 'S', lastName: 'V', email: 's@x.com' },
    client: null,
    createdAt: new Date(),
    updatedAt: new Date(),
    ...data,
  });

  beforeEach(async () => {
    jest.clearAllMocks();
    prisma.user.findUnique.mockResolvedValue({ id: surveyorId });
    prisma.surveyorAvailability.findUnique.mockResolvedValue({ isActive: true, startTime: '09:00', endTime: '17:00' });
    prisma.availabilityException.findUnique.mockResolvedValue(null);
    prisma.booking.findMany.mockResolvedValue([]);
    prisma.booking.create.mockImplementation(async ({ data }: any) => stored(data));
    prisma.$transaction.mockImplementation(async (fn: any) => fn(prisma));

    const module: TestingModule = await Test.createTestingModule({
      providers: [
        SchedulingService,
        { provide: PrismaService, useValue: prisma },
        { provide: EventEmitter2, useValue: { emit: jest.fn() } },
      ],
    }).compile();
    service = module.get(SchedulingService);
  });

  const dto = (over: Record<string, unknown> = {}) => ({
    surveyorId,
    date: tomorrow(),
    startTime: '09:00',
    endTime: '10:00',
    clientName: 'George Adam',
    ...over,
  });

  const refusal = async (p: Promise<unknown>) => {
    try {
      await p;
    } catch (e) {
      expect(e).toBeInstanceOf(BadRequestException);
      return (e as BadRequestException).getResponse() as any;
    }
    throw new Error('the booking was not refused');
  };

  describe('create', () => {
    it('a booking inside working hours with no overlap is a normal booking', async () => {
      const result = await service.createBooking(dto({ allowOverride: true }) as any, currentUser);
      expect(prisma.booking.create.mock.calls[0][0].data.overridden).toBe(false);
      expect(result.overridden).toBe(false);
    });

    it('outside working hours: refused with a code the app recognises', async () => {
      const body = await refusal(service.createBooking(dto({ startTime: '18:00', endTime: '19:00' }) as any, currentUser));
      expect(body.error).toBe('BOOKING_OVERRIDABLE');
      expect(body.details).toEqual({ reasons: ['WORKING_HOURS'] });
      expect(body.message).toContain('Booking must be within working hours (09:00 - 17:00)');
      expect(prisma.booking.create).not.toHaveBeenCalled();
    });

    it('outside working hours with allowOverride: made, marked overridden', async () => {
      const result = await service.createBooking(
        dto({ startTime: '18:00', endTime: '19:00', allowOverride: true }) as any,
        currentUser,
      );
      expect(prisma.booking.create.mock.calls[0][0].data.overridden).toBe(true);
      expect(result.overridden).toBe(true);
    });

    it('double booking: refused, then made with allowOverride and marked', async () => {
      prisma.booking.findMany.mockResolvedValue([{ startTime: '09:30', endTime: '10:30' }]);
      const body = await refusal(service.createBooking(dto() as any, currentUser));
      expect(body.error).toBe('BOOKING_OVERRIDABLE');
      expect(body.details).toEqual({ reasons: ['OVERLAP'] });
      expect(body.message).toContain('Time slot overlaps with existing booking (09:30 - 10:30)');
      expect(prisma.booking.create).not.toHaveBeenCalled();

      await service.createBooking(dto({ allowOverride: true }) as any, currentUser);
      expect(prisma.booking.create.mock.calls[0][0].data.overridden).toBe(true);
    });

    it('the same start time as another booking is allowed with allowOverride (the database index leaves marked bookings out)', async () => {
      prisma.booking.findMany.mockResolvedValue([{ startTime: '09:00', endTime: '10:00' }]);
      await service.createBooking(dto({ allowOverride: true }) as any, currentUser);
      expect(prisma.booking.create).toHaveBeenCalledTimes(1);
    });

    it('both reasons are told at once', async () => {
      prisma.booking.findMany.mockResolvedValue([{ startTime: '18:30', endTime: '19:30' }]);
      const body = await refusal(service.createBooking(dto({ startTime: '18:00', endTime: '19:00' }) as any, currentUser));
      expect(body.details).toEqual({ reasons: ['WORKING_HOURS', 'OVERLAP'] });
      expect(body.message).toMatch(/working hours.*overlaps/);
    });

    it('a day the surveyor is not available, and a past date, stay refused even with allowOverride', async () => {
      prisma.availabilityException.findUnique.mockResolvedValue({ isAvailable: false, startTime: null, endTime: null });
      await expect(service.createBooking(dto({ allowOverride: true }) as any, currentUser)).rejects.toThrow(
        'Surveyor is not available on this date',
      );
      prisma.availabilityException.findUnique.mockResolvedValue(null);
      await expect(service.createBooking(dto({ date: '2020-01-01', allowOverride: true }) as any, currentUser)).rejects.toThrow(
        'past dates',
      );
      expect(prisma.booking.create).not.toHaveBeenCalled();
    });

    it('an end time before the start time stays refused', async () => {
      await expect(
        service.createBooking(dto({ startTime: '10:00', endTime: '09:00', allowOverride: true }) as any, currentUser),
      ).rejects.toThrow('End time must be after start time');
    });
  });

  describe('update (a new time that overlaps another booking)', () => {
    const existing = () => ({
      id: 'b1',
      surveyId: null,
      surveyorId,
      date: new Date(`${tomorrow()}T00:00:00.000Z`),
      startTime: '09:00',
      endTime: '10:00',
      status: BookingStatus.PENDING,
      surveyType: 'home_survey',
    });

    beforeEach(() => {
      prisma.booking.findUnique.mockResolvedValue(existing());
      prisma.survey.findUnique.mockResolvedValue(null);
      prisma.booking.findMany.mockResolvedValue([{ id: 'b2', startTime: '13:00', endTime: '14:00' }]);
      // like the database: a field sent as undefined is left as it was
      prisma.booking.update.mockImplementation(async ({ data }: any) =>
        stored({ ...existing(), ...Object.fromEntries(Object.entries(data).filter(([, v]) => v !== undefined)) }),
      );
    });

    it('refused with the same code, then saved with allowOverride and marked', async () => {
      const body = await refusal(service.updateBooking('b1', { startTime: '13:30', endTime: '14:30' } as any, currentUser));
      expect(body.error).toBe('BOOKING_OVERRIDABLE');
      expect(body.details).toEqual({ reasons: ['OVERLAP'] });
      expect(prisma.booking.update).not.toHaveBeenCalled();

      const result = await service.updateBooking(
        'b1',
        { startTime: '13:30', endTime: '14:30', allowOverride: true } as any,
        currentUser,
      );
      expect(prisma.booking.update.mock.calls[0][0].data.overridden).toBe(true);
      expect(result.overridden).toBe(true);
    });

    it('moved to a free time, a marked booking is a normal booking again', async () => {
      prisma.booking.findMany.mockResolvedValue([]);
      await service.updateBooking('b1', { startTime: '11:00', endTime: '12:00' } as any, currentUser);
      expect(prisma.booking.update.mock.calls[0][0].data.overridden).toBe(false);
    });

    it('a save that does not move the time leaves the mark as it is', async () => {
      await service.updateBooking('b1', { clientName: 'New name' } as any, currentUser);
      expect('overridden' in prisma.booking.update.mock.calls[0][0].data).toBe(false);
    });
  });
});
