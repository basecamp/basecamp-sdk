/**
 * Schedule entry bounds (`starts_at`, `ends_at`): a calendar date for an
 * all-day entry, an instant otherwise (SPEC.md §10, Date/Time Fields; the
 * OpenAPI's `x-basecamp-date-or-date-time`).
 *
 * The generated reads return the JSON as Basecamp sent it, so a bound is a
 * string. Send it back as that string: a date must stay a date (BC3 reads an
 * instant in the account's time zone, so an all-day bound sent as a timestamp
 * lands on another day west of UTC). To read which form it is, parse it here.
 */

/** A bound read as one form or the other, with the string it was read from. */
export type FlexibleTime =
  | {
      kind: "date";
      /** The calendar day, `YYYY-MM-DD`: a whole day on the account's calendar. */
      date: string;
      wireValue: string;
    }
  | {
      kind: "dateTime";
      /** The instant. */
      instant: Date;
      wireValue: string;
    };

const FULL_DATE = /^(\d{4})-(\d{2})-(\d{2})$/;
const DATE_TIME = /^(\d{4}-\d{2}-\d{2})[Tt](\d{2}):(\d{2}):(\d{2})(\.\d+)?([Zz]|[+-](\d{2}):(\d{2}))$/;

function isCalendarDay(text: string): boolean {
  const match = FULL_DATE.exec(text);
  if (!match) return false;
  const [year, month, day] = [Number(match[1]), Number(match[2]), Number(match[3])];
  if (month < 1 || month > 12 || day < 1) return false;
  const leap = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
  const days = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]!;
  return day <= days;
}

/**
 * Reads a schedule entry bound: an RFC 3339 full-date (`2026-06-01`) or an
 * RFC 3339 date-time (`2026-06-01T09:00:00.000Z`). An all-day entry runs from
 * the start of its `starts_at` day to the end of its `ends_at` day, inclusive.
 *
 * @throws TypeError when the value is neither.
 */
export function parseFlexibleTime(value: string): FlexibleTime {
  if (isCalendarDay(value)) return { kind: "date", date: value, wireValue: value };
  const match = DATE_TIME.exec(value);
  if (match && isCalendarDay(match[1]!) && Number(match[2]) <= 23 && Number(match[3]) <= 59 && Number(match[4]) <= 60 &&
    (match[7] === undefined || (Number(match[7]) <= 23 && Number(match[8]) <= 59))) {
    const instant = new Date(value.toUpperCase());
    if (!Number.isNaN(instant.getTime())) return { kind: "dateTime", instant, wireValue: value };
  }
  throw new TypeError(`Expected an RFC 3339 full-date (YYYY-MM-DD) or date-time, got ${JSON.stringify(value)}`);
}
