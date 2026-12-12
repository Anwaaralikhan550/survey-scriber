/**
 * How long a browser editing session lasts (client, 11 Dec 2026: "the editor times out during editing after a couple of
 * hours and asks for another link").
 *
 * The session ends after IDLE minutes without a request (every read and every save counts), so a reviewer who keeps working is
 * never thrown out; a session never lasts longer than MAX minutes in all, and the link itself (72 hours) is checked as before.
 */
export const DEFAULT_IDLE_MINUTES = 120;
export const DEFAULT_MAX_MINUTES = 720;

/** A session end is only moved forward by at least this much, so a busy page does not write on every request. */
export const SLIDE_STEP_MS = 60_000;

const minutes = (m: number) => m * 60_000;

/** Start of a session: when it ends if nothing is done (never after the link) and when the browser may forget the cookie. */
export function startTimes(now: Date, linkExpiresAt: Date, idleMinutes: number, maxMinutes: number) {
  const link = linkExpiresAt.getTime();
  return {
    expiresAt: new Date(Math.min(now.getTime() + minutes(idleMinutes), link)),
    cookieExpiresAt: new Date(Math.min(now.getTime() + minutes(maxMinutes), link)),
  };
}

/** True when the session has been open for the most it may be, whatever it did. */
export function pastHardLimit(now: Date, createdAt: Date, maxMinutes: number): boolean {
  return now.getTime() >= createdAt.getTime() + minutes(maxMinutes);
}

/** The new end of a session that was just used, or null when it is already far enough away (or the hard limit is the end). */
export function slidEnd(now: Date, createdAt: Date, currentEnd: Date, idleMinutes: number, maxMinutes: number): Date | null {
  const hard = createdAt.getTime() + minutes(maxMinutes);
  const next = Math.min(now.getTime() + minutes(idleMinutes), hard);
  return next - currentEnd.getTime() >= SLIDE_STEP_MS ? new Date(next) : null;
}
