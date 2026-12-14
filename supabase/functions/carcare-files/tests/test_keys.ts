// Test-only signing keys: generated in memory for each test run. They are
// never written to disk and never trusted by the deployed function, which
// loads Google's public keys.

import type { JwksResponse } from "../firebase_token.ts";

export const PROJECT_ID = "carcare-test-project";
export const NOW_MS = Date.UTC(2026, 0, 15, 12, 0, 0);
export const NOW_S = Math.floor(NOW_MS / 1000);

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

const jsonPart = (value: unknown) =>
  base64Url(new TextEncoder().encode(JSON.stringify(value)));

export interface TestKey {
  kid: string;
  privateKey: CryptoKey;
  publicJwk: JsonWebKey & { kid: string };
}

export async function createTestKey(kid: string): Promise<TestKey> {
  const pair = await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"],
  );
  const jwk = await crypto.subtle.exportKey("jwk", pair.publicKey);
  return { kid, privateKey: pair.privateKey, publicJwk: { ...jwk, kid } };
}

export function jwksOf(...keys: TestKey[]): JwksResponse {
  return { keys: keys.map((k) => k.publicJwk), maxAgeSeconds: 3600 };
}

/** Claims of a valid ID token for [uid], issued one minute before NOW. */
export function validClaims(uid: string): Record<string, unknown> {
  return {
    iss: `https://securetoken.google.com/${PROJECT_ID}`,
    aud: PROJECT_ID,
    auth_time: NOW_S - 120,
    user_id: uid,
    sub: uid,
    iat: NOW_S - 60,
    exp: NOW_S + 3540,
    firebase: { sign_in_provider: "password" },
  };
}

export async function signToken(
  key: TestKey,
  claims: Record<string, unknown>,
  header: Record<string, unknown> = { alg: "RS256", kid: key.kid, typ: "JWT" },
): Promise<string> {
  const signingInput = `${jsonPart(header)}.${jsonPart(claims)}`;
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key.privateKey,
    new TextEncoder().encode(signingInput),
  );
  return `${signingInput}.${base64Url(new Uint8Array(signature))}`;
}

/** An unsigned token in the shape the Firebase Auth Emulator issues. */
export function unsignedToken(claims: Record<string, unknown>): string {
  return `${jsonPart({ alg: "none", typ: "JWT" })}.${jsonPart(claims)}.`;
}
