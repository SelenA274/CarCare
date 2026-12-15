// Verifies Firebase Authentication ID tokens without any third-party
// library, following Firebase's documented checks:
// https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library
//
// Uses only Web standard APIs (fetch, WebCrypto), so the same code runs on
// Supabase Edge Functions (Deno) and in the local Node tests.

/** Public signing keys of Firebase Auth ID tokens, as a JWK set. */
export const FIREBASE_JWKS_URL =
  "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

export class InvalidTokenError extends Error {
  constructor(reason: string) {
    super(reason);
    this.name = "InvalidTokenError";
  }
}

interface Jwk {
  kid?: string;
  kty?: string;
  alg?: string;
  n?: string;
  e?: string;
}

export interface JwksResponse {
  keys: Jwk[];
  /** Seconds the key set may be cached (from Cache-Control max-age). */
  maxAgeSeconds: number;
}

export interface FirebaseTokenVerifierOptions {
  projectId: string;
  /** Loads the key set. Injected in tests; defaults to Google's endpoint. */
  fetchJwks?: () => Promise<JwksResponse>;
  /** Current time in milliseconds. Injected in tests. */
  now?: () => number;
}

/** Tolerated clock difference for "issued in the past" checks. */
const CLOCK_SKEW_SECONDS = 60;

/** Upper bound for the length of an ID token. */
const MAX_TOKEN_LENGTH = 8192;

/** Never refetch keys more often than this when an unknown kid appears. */
const MIN_REFETCH_INTERVAL_MS = 60_000;

const encoder = new TextEncoder();

// Return type inferred: bytes over a plain ArrayBuffer, as Web Crypto's
// verify() requires (`Uint8Array<ArrayBuffer>` in TypeScript >= 5.7).
function base64UrlDecode(value: string) {
  if (!/^[A-Za-z0-9_-]*$/.test(value)) {
    throw new InvalidTokenError("malformed");
  }
  // A length of 4n+1 is never valid base64; atob would throw a generic
  // error, which must not be mistaken for a key-service outage.
  if (value.length % 4 === 1) throw new InvalidTokenError("malformed");
  const base64 = value.replace(/-/g, "+").replace(/_/g, "/") +
    "=".repeat((4 - (value.length % 4)) % 4);
  let binary: string;
  try {
    binary = atob(base64);
  } catch {
    throw new InvalidTokenError("malformed");
  }
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function decodeJson(segment: string): Record<string, unknown> {
  try {
    const parsed = JSON.parse(new TextDecoder().decode(base64UrlDecode(segment)));
    if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
      throw new Error("not an object");
    }
    return parsed as Record<string, unknown>;
  } catch (error) {
    if (error instanceof InvalidTokenError) throw error;
    throw new InvalidTokenError("malformed");
  }
}

/** Fetches Google's key set and its cache lifetime. */
export async function fetchFirebaseJwks(): Promise<JwksResponse> {
  const response = await fetch(FIREBASE_JWKS_URL);
  if (!response.ok) throw new Error(`JWKS request failed: ${response.status}`);
  const body = await response.json() as { keys?: Jwk[] };
  const cacheControl = response.headers.get("cache-control") ?? "";
  const maxAge = /max-age=(\d+)/.exec(cacheControl);
  return {
    keys: Array.isArray(body.keys) ? body.keys : [],
    maxAgeSeconds: maxAge ? Number(maxAge[1]) : 3600,
  };
}

/**
 * Verifies a Firebase ID token and returns its user id (`sub`).
 *
 * Throws [InvalidTokenError] for any token that is not a valid, unexpired
 * ID token of the configured Firebase project. Unsigned tokens (as issued
 * by the Auth Emulator) are always rejected.
 */
export class FirebaseTokenVerifier {
  readonly #projectId: string;
  readonly #fetchJwks: () => Promise<JwksResponse>;
  readonly #now: () => number;
  #keys = new Map<string, CryptoKey>();
  #expiresAt = 0;
  #lastFetch = 0;

  constructor(options: FirebaseTokenVerifierOptions) {
    if (!options.projectId) throw new Error("projectId is required");
    this.#projectId = options.projectId;
    this.#fetchJwks = options.fetchJwks ?? fetchFirebaseJwks;
    this.#now = options.now ?? (() => Date.now());
  }

  async verify(token: string): Promise<string> {
    // Firebase ID tokens are about 1 KB (custom claims add at most 1000
    // bytes); anything far larger is rejected before decoding.
    if (token.length > MAX_TOKEN_LENGTH) throw new InvalidTokenError("malformed");
    const parts = token.split(".");
    if (parts.length !== 3 || parts.some((p) => p.length === 0)) {
      throw new InvalidTokenError("malformed");
    }
    const [headerB64, payloadB64, signatureB64] = parts;
    const header = decodeJson(headerB64);
    if (header.alg !== "RS256") throw new InvalidTokenError("algorithm");
    if (typeof header.kid !== "string" || header.kid.length === 0) {
      throw new InvalidTokenError("kid");
    }

    // Decoded before the key lookup: a malformed signature is rejected
    // without contacting the key service.
    const signature = base64UrlDecode(signatureB64);
    if (signature.length === 0) throw new InvalidTokenError("malformed");
    const key = await this.#key(header.kid);
    let signatureValid: boolean;
    try {
      signatureValid = await crypto.subtle.verify(
        "RSASSA-PKCS1-v1_5",
        key,
        signature,
        encoder.encode(`${headerB64}.${payloadB64}`),
      );
    } catch {
      // Only token-derived input reaches verify(); the key is already valid.
      throw new InvalidTokenError("signature");
    }
    if (!signatureValid) throw new InvalidTokenError("signature");

    const claims = decodeJson(payloadB64);
    const now = Math.floor(this.#now() / 1000);
    const num = (name: string) => {
      const value = claims[name];
      if (typeof value !== "number" || !Number.isFinite(value)) {
        throw new InvalidTokenError(name);
      }
      return value;
    };
    if (num("exp") <= now) throw new InvalidTokenError("expired");
    if (num("iat") > now + CLOCK_SKEW_SECONDS) throw new InvalidTokenError("iat");
    if (num("auth_time") > now + CLOCK_SKEW_SECONDS) {
      throw new InvalidTokenError("auth_time");
    }
    if (claims.aud !== this.#projectId) throw new InvalidTokenError("audience");
    if (claims.iss !== `https://securetoken.google.com/${this.#projectId}`) {
      throw new InvalidTokenError("issuer");
    }
    const sub = claims.sub;
    if (typeof sub !== "string" || sub.length === 0 || sub.length > 128) {
      throw new InvalidTokenError("subject");
    }
    return sub;
  }

  /** The public key for [kid]; refreshes the cached set when needed. */
  async #key(kid: string): Promise<CryptoKey> {
    const now = this.#now();
    const stale = now >= this.#expiresAt;
    const unknownKid = !this.#keys.has(kid);
    if (stale || (unknownKid && now - this.#lastFetch >= MIN_REFETCH_INTERVAL_MS)) {
      await this.#refresh();
    }
    const key = this.#keys.get(kid);
    if (!key) throw new InvalidTokenError("kid");
    return key;
  }

  async #refresh(): Promise<void> {
    const now = this.#now();
    this.#lastFetch = now;
    const jwks = await this.#fetchJwks();
    const keys = new Map<string, CryptoKey>();
    for (const jwk of jwks.keys) {
      if (!jwk.kid || jwk.kty !== "RSA" || !jwk.n || !jwk.e) continue;
      keys.set(
        jwk.kid,
        await crypto.subtle.importKey(
          "jwk",
          { kty: "RSA", n: jwk.n, e: jwk.e, alg: "RS256", ext: true },
          { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
          false,
          ["verify"],
        ),
      );
    }
    this.#keys = keys;
    this.#expiresAt = now + Math.max(0, jwks.maxAgeSeconds) * 1000;
  }
}
