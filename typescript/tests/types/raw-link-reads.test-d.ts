/**
 * The raw openapi-fetch client reads a link member as a string (SPEC section
 * 24 "Link Values" keeps the string member). openapi-fetch maps every
 * response through its Readable type, which turns a branded string into an
 * object of its methods, so the raw client is typed over the schema with its
 * link members unbranded; the service methods keep the branded models.
 * Compile-only, checked by `npm run typecheck` (tsconfig.test.json).
 */
import type { BasecampClient } from "../../src/client.js";

declare const client: BasecampClient;

export async function rawReads(): Promise<void> {
  const viaRaw = await client.raw.GET("/todos/{todoId}.json", { params: { path: { todoId: 1 } } });
  const bookmark: string | undefined = viaRaw.data?.bookmark_url;

  const viaClient = await client.GET("/todos/{todoId}.json", { params: { path: { todoId: 1 } } });
  const completion: string | undefined = viaClient.data?.completion_url;

  // Still the schema's type, not `any`: a link member is not a number.
  // @ts-expect-error -- string | undefined is not number | undefined
  const notANumber: number | undefined = viaRaw.data?.bookmark_url;

  void bookmark;
  void completion;
  void notANumber;
}
