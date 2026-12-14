// Chooses the server-side Supabase key of the Edge Function.
//
// Supabase provides both variables to every Edge Function; names starting
// with SUPABASE_ are reserved, so nobody sets or copies them by hand:
//   * SUPABASE_SECRET_KEYS       current: a JSON object of the project's
//                                secret keys (sb_secret_...), "default" first
//   * SUPABASE_SERVICE_ROLE_KEY  legacy JWT key, deprecated by Supabase
// Both act as the service_role, so the grants in supabase/file_quota.sql and
// the bucket set-up in supabase/storage_policies.sql apply to either.
//
// Error messages never contain a key or the variable's content.

export type EnvReader = (name: string) => string | undefined;

export function resolveServiceKey(env: EnvReader): string {
  const secretKeys = env("SUPABASE_SECRET_KEYS");
  if (secretKeys) {
    let parsed: unknown;
    try {
      parsed = JSON.parse(secretKeys);
    } catch {
      throw new Error("SUPABASE_SECRET_KEYS is not valid JSON");
    }
    const key = (parsed as Record<string, unknown> | null)?.["default"];
    if (typeof key === "string" && key.length > 0) return key;
    // Present but without a usable default key: fall through to the legacy
    // key rather than guessing another entry.
  }
  const legacy = env("SUPABASE_SERVICE_ROLE_KEY");
  if (legacy) return legacy;
  throw new Error(
    "Missing server key: neither SUPABASE_SECRET_KEYS.default nor " +
      "SUPABASE_SERVICE_ROLE_KEY is set",
  );
}
