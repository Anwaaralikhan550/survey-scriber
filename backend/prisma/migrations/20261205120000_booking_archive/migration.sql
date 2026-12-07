-- A finished (completed or cancelled) booking can be removed from the Live Bookings list. The row stays.
ALTER TABLE "bookings" ADD COLUMN "archived_at" TIMESTAMP(3);
