/**
 * Whether a string is an RFC 3339 full-date naming a day that exists:
 * YYYY-MM-DD in the proleptic Gregorian calendar (2024-02-29 yes, 2023-02-29
 * and 2024-02-30 no). Generated services check date request members with it
 * before sending, since a well-formed but impossible date is not one the API
 * can store.
 */
export function isCalendarDate(value: string): boolean {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  if (!match) return false;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  if (month < 1 || month > 12 || day < 1) return false;
  const leap = (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0;
  const daysInMonth = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]!;
  return day <= daysInMonth;
}
