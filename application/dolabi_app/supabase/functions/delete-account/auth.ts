const recentAuthenticationSeconds = 5 * 60;

export function hasRecentAuthentication(
  token: string,
  userId: string,
  nowSeconds = Math.floor(Date.now() / 1000),
): boolean {
  try {
    const encodedPayload = token.split(".")[1];
    if (!encodedPayload) return false;
    const base64 = encodedPayload.replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64.padEnd(Math.ceil(base64.length / 4) * 4, "=");
    const payload = JSON.parse(atob(padded)) as {
      auth_time?: unknown;
      sub?: unknown;
    };
    if (
      payload.sub !== userId ||
      typeof payload.auth_time !== "number" ||
      !Number.isFinite(payload.auth_time)
    ) {
      return false;
    }
    const age = nowSeconds - payload.auth_time;
    return age >= 0 && age <= recentAuthenticationSeconds;
  } catch {
    return false;
  }
}
