/**
 * SPEC §13: an ExecutorRequest's retryPolicy is the policy the default stack
 * would run for it under this client's retry settings, so a client built with
 * `enableRetry: false` hands its executor a single-attempt policy.
 */
import { describe, it, expect } from "vitest";
import { createBasecampClient, type ExecutorRequest } from "../src/index.js";

const API = "https://3.basecampapi.com/999";

async function policyFor(enableRetry: boolean | undefined) {
  const seen: ExecutorRequest[] = [];
  const client = createBasecampClient({
    accountId: "999",
    baseUrl: API,
    ...(enableRetry === undefined ? {} : { enableRetry }),
    executor: async (request) => {
      seen.push(request);
      return new Response(JSON.stringify({ id: 9, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    },
  });
  await client.projects.get(9);
  return seen[0]!.retryPolicy;
}

describe("executor retryPolicy under the client's retry setting", () => {
  it("is the operation's own policy when retry is on", async () => {
    expect((await policyFor(undefined)).maxAttempts).toBeGreaterThan(1);
  });

  it("is a single attempt when the client disabled retry", async () => {
    const policy = await policyFor(false);
    expect(policy.maxAttempts).toBe(1);
    expect(policy.retryOn.length).toBeGreaterThan(0);
  });
});
