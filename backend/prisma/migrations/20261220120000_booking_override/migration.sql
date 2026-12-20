-- Client 15 Dec 2026: a booking can be made over a double booking or outside working hours when the user confirms it.
-- The booking is marked, and a marked booking does not take part in the one-slot-per-start-time rule of the database.
ALTER TABLE "bookings" ADD COLUMN "overridden" BOOLEAN NOT NULL DEFAULT false;

DROP INDEX IF EXISTS "bookings_surveyor_id_date_start_time_key";

CREATE UNIQUE INDEX "bookings_surveyor_id_date_start_time_key"
  ON "bookings" ("surveyor_id", "date", "start_time")
  WHERE "status" <> 'CANCELLED' AND NOT "overridden";
