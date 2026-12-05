import { describe, it, expect } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { isCalendarDate } from "../src/calendar-date.js";
import { createBasecampClient } from "../src/client.js";
import { BasecampError } from "../src/errors.js";

describe("isCalendarDate", () => {
  it("accepts days that exist", () => {
    for (const d of ["2024-02-29", "2000-02-29", "0000-01-01", "9999-12-31", "2023-04-30"]) {
      expect(isCalendarDate(d), d).toBe(true);
    }
  });

  it("refuses impossible days and other spellings", () => {
    for (const d of ["2023-02-29", "1900-02-29", "2024-02-30", "2024-04-31", "2024-13-01", "2024-00-10", "2024-01-00", "", "2024-1-01", "2024-01-01T00:00:00Z", " 2024-01-01"]) {
      expect(isCalendarDate(d), d).toBe(false);
    }
  });
});

describe("generated date checks", () => {
  it("rejects an impossible date before sending", async () => {
    let requests = 0;
    server.use(
      http.post("https://3.basecampapi.com/12345/lineup/markers.json", () => {
        requests++;
        return HttpResponse.json({}, { status: 201 });
      }),
      http.put("https://3.basecampapi.com/12345/lineup/markers/1.json", () => {
        requests++;
        return new HttpResponse(null, { status: 204 });
      })
    );
    const client = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
    await expect(client.lineup.create({ name: "Launch", date: "2024-02-30" })).rejects.toThrow(BasecampError);
    await expect(client.lineup.update(1, { date: "2023-02-29" })).rejects.toThrow(BasecampError);
    expect(requests).toBe(0);
  });
});
