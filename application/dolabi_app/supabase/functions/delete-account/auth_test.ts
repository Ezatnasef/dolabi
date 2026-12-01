import { hasRecentAuthentication } from "./auth.ts";

const userId = "11111111-1111-4111-8111-111111111111";
const nowSeconds = 1_800_000_000;

function token(claims: Record<string, unknown>): string {
  const payload = btoa(JSON.stringify(claims))
    .replace(/=/g, "")
    .replace(/\+/g, "-")
    .replace(/\//g, "_");
  return `header.${payload}.signature`;
}

Deno.test("accepts a recently authenticated subject", () => {
  if (
    !hasRecentAuthentication(
      token({ sub: userId, auth_time: nowSeconds - 60 }),
      userId,
      nowSeconds,
    )
  ) {
    throw new Error("Recent authentication was rejected.");
  }
});

Deno.test("rejects a refreshed token with stale auth_time", () => {
  const refreshedToken = token({
    sub: userId,
    iat: nowSeconds,
    auth_time: nowSeconds - 301,
  });
  if (hasRecentAuthentication(refreshedToken, userId, nowSeconds)) {
    throw new Error("A refreshed token bypassed recent-authentication checks.");
  }
});

Deno.test("rejects malformed, future, or mismatched claims", () => {
  const invalidTokens = [
    "not-a-token",
    token({ sub: "22222222-2222-4222-8222-222222222222", auth_time: nowSeconds }),
    token({ sub: userId, auth_time: nowSeconds + 1 }),
    token({ sub: userId, iat: nowSeconds }),
  ];
  for (const invalid of invalidTokens) {
    if (hasRecentAuthentication(invalid, userId, nowSeconds)) {
      throw new Error("An invalid authentication claim was accepted.");
    }
  }
});
