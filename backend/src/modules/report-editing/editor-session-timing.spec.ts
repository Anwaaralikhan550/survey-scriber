import { pastHardLimit, slidEnd, startTimes } from './editor-session-timing';

const t = (iso: string) => new Date(iso);

describe('editor session timing (client 11 Dec 2026: the editor asked for a new link after two hours)', () => {
  const created = t('2026-12-12T08:00:00Z');
  const linkEnd = t('2026-12-15T08:00:00Z');

  it('a new session ends after the idle time, the cookie lives for the whole day, neither past the link', () => {
    const s = startTimes(created, linkEnd, 120, 720);
    expect(s.expiresAt).toEqual(t('2026-12-12T10:00:00Z'));
    expect(s.cookieExpiresAt).toEqual(t('2026-12-12T20:00:00Z'));
    const nearEnd = startTimes(t('2026-12-15T07:00:00Z'), linkEnd, 120, 720);
    expect(nearEnd.expiresAt).toEqual(linkEnd);
    expect(nearEnd.cookieExpiresAt).toEqual(linkEnd);
  });

  it('a reviewer who keeps working is carried past the first two hours', () => {
    let end = startTimes(created, linkEnd, 120, 720).expiresAt;
    // a request every 30 minutes for six hours: the session never ends
    for (let step = 1; step <= 12; step++) {
      const now = new Date(created.getTime() + step * 30 * 60_000);
      expect(end.getTime()).toBeGreaterThan(now.getTime());
      const next = slidEnd(now, created, end, 120, 720);
      if (next) end = next;
    }
    expect(end).toEqual(t('2026-12-12T16:00:00Z'));
  });

  it('a session nobody uses still ends after the idle time', () => {
    const end = startTimes(created, linkEnd, 120, 720).expiresAt;
    expect(end.getTime()).toBeLessThanOrEqual(t('2026-12-12T10:00:00Z').getTime());
  });

  it('the end is not moved for a few seconds of activity', () => {
    const end = startTimes(created, linkEnd, 120, 720).expiresAt;
    expect(slidEnd(new Date(created.getTime() + 20_000), created, end, 120, 720)).toBeNull();
  });

  it('the end never goes beyond the longest a session may last', () => {
    const now = t('2026-12-12T19:30:00Z');
    const next = slidEnd(now, created, t('2026-12-12T19:00:00Z'), 120, 720);
    expect(next).toEqual(t('2026-12-12T20:00:00Z'));
    expect(pastHardLimit(t('2026-12-12T19:59:59Z'), created, 720)).toBe(false);
    expect(pastHardLimit(t('2026-12-12T20:00:00Z'), created, 720)).toBe(true);
  });
});
