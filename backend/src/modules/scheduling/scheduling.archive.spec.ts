import { Test, TestingModule } from '@nestjs/testing';
import { BadRequestException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { BookingStatus, UserRole } from '@prisma/client';
import { EventEmitter2 } from '@nestjs/event-emitter';
import { SchedulingService } from './scheduling.service';
import { PrismaService } from '../prisma/prisma.service';

/**
 * Removing a finished booking from the Live Bookings list (client, 5 Dec 2026: "I can't delete live bookings even
 * though showing completed"). The booking row stays; only completed and cancelled ones can be removed, and the list
 * hides them only when it asks to.
 */
describe('SchedulingService - remove a finished booking from the list', () => {
  let service: SchedulingService;
  let prisma: {
    booking: { findUnique: jest.Mock; update: jest.Mock; findMany: jest.Mock; count: jest.Mock };
  };

  const admin = { id: 'admin-1', email: 'a@example.com', role: UserRole.ADMIN };
  const manager = { id: 'manager-1', email: 'm@example.com', role: UserRole.MANAGER };
  const owner = { id: 'surveyor-1', email: 's@example.com', role: UserRole.SURVEYOR };
  const otherSurveyor = { id: 'surveyor-2', email: 's2@example.com', role: UserRole.SURVEYOR };
  const viewer = { id: 'viewer-1', email: 'v@example.com', role: UserRole.VIEWER };

  const booking = (status: BookingStatus, archivedAt: Date | null = null) => ({
    id: 'booking-1',
    surveyorId: 'surveyor-1',
    date: new Date('2026-12-01'),
    startTime: '09:00',
    endTime: '10:00',
    status,
    clientName: 'Test Client',
    clientPhone: null,
    clientEmail: null,
    propertyAddress: null,
    notes: null,
    createdById: 'admin-1',
    createdAt: new Date(),
    updatedAt: new Date(),
    archivedAt,
    surveyor: { id: 'surveyor-1', firstName: 'John', lastName: 'Doe', email: 'john@example.com' },
  });

  beforeEach(async () => {
    prisma = {
      booking: { findUnique: jest.fn(), update: jest.fn(), findMany: jest.fn(), count: jest.fn() },
    };
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        SchedulingService,
        { provide: PrismaService, useValue: prisma },
        { provide: EventEmitter2, useValue: { emit: jest.fn() } },
      ],
    }).compile();
    service = module.get(SchedulingService);
  });

  describe('archiveBooking', () => {
    it.each([BookingStatus.COMPLETED, BookingStatus.CANCELLED])('removes a %s booking, keeping the status', async (status) => {
      prisma.booking.findUnique.mockResolvedValue(booking(status));
      prisma.booking.update.mockImplementation(async ({ data }) => ({ ...booking(status), archivedAt: data.archivedAt }));

      const result = await service.archiveBooking('booking-1', admin);

      expect(result.status).toBe(status);
      const call = prisma.booking.update.mock.calls[0][0];
      expect(call.where).toEqual({ id: 'booking-1' });
      expect(Object.keys(call.data)).toEqual(['archivedAt']);
      expect(call.data.archivedAt).toBeInstanceOf(Date);
    });

    it.each([BookingStatus.PENDING, BookingStatus.CONFIRMED])('refuses a %s booking: cancel it first', async (status) => {
      prisma.booking.findUnique.mockResolvedValue(booking(status));

      await expect(service.archiveBooking('booking-1', admin)).rejects.toThrow(BadRequestException);
      expect(prisma.booking.update).not.toHaveBeenCalled();
    });

    it('keeps the first time when it is asked twice', async () => {
      const first = new Date('2026-12-02T10:00:00Z');
      prisma.booking.findUnique.mockResolvedValue(booking(BookingStatus.COMPLETED, first));
      prisma.booking.update.mockImplementation(async ({ data }) => ({ ...booking(BookingStatus.COMPLETED), archivedAt: data.archivedAt }));

      await service.archiveBooking('booking-1', manager);

      expect(prisma.booking.update.mock.calls[0][0].data.archivedAt).toBe(first);
    });

    it('lets the surveyor of the booking remove it, and nobody else of that role', async () => {
      prisma.booking.findUnique.mockResolvedValue(booking(BookingStatus.COMPLETED));
      prisma.booking.update.mockResolvedValue(booking(BookingStatus.COMPLETED, new Date()));

      await expect(service.archiveBooking('booking-1', owner)).resolves.toBeDefined();
      await expect(service.archiveBooking('booking-1', otherSurveyor)).rejects.toThrow(ForbiddenException);
      expect(prisma.booking.update).toHaveBeenCalledTimes(1);
    });

    it('does not let a viewer remove anything', async () => {
      prisma.booking.findUnique.mockResolvedValue(booking(BookingStatus.COMPLETED));

      await expect(service.archiveBooking('booking-1', viewer)).rejects.toThrow(ForbiddenException);
      expect(prisma.booking.update).not.toHaveBeenCalled();
    });

    it('says not found for an unknown booking', async () => {
      prisma.booking.findUnique.mockResolvedValue(null);

      await expect(service.archiveBooking('nope', admin)).rejects.toThrow(NotFoundException);
    });
  });

  describe('listBookings', () => {
    beforeEach(() => {
      prisma.booking.findMany.mockResolvedValue([]);
      prisma.booking.count.mockResolvedValue(0);
    });

    it('hides the removed bookings only when the list asks for it', async () => {
      await service.listBookings({ excludeArchived: true }, admin);
      expect(prisma.booking.findMany.mock.calls[0][0].where.archivedAt).toBeNull();
      expect(prisma.booking.count.mock.calls[0][0].where.archivedAt).toBeNull();
    });

    it('shows everything to the readers that do not ask (counts, web, exports)', async () => {
      await service.listBookings({}, admin);
      expect(prisma.booking.findMany.mock.calls[0][0].where).not.toHaveProperty('archivedAt');

      await service.listBookings({ excludeArchived: false }, admin);
      expect(prisma.booking.findMany.mock.calls[1][0].where).not.toHaveProperty('archivedAt');
    });

    it('the surveyor list passes the flag on', async () => {
      await service.getMyBookings(owner, { excludeArchived: true });
      const where = prisma.booking.findMany.mock.calls[0][0].where;
      expect(where.surveyorId).toBe('surveyor-1');
      expect(where.archivedAt).toBeNull();
    });
  });
});
