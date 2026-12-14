// Run: node --test supabase/functions/carcare-files/tests/
import { describe, it } from "node:test";
import assert from "node:assert/strict";

import {
  FirebaseTokenVerifier,
  InvalidTokenError,
} from "../firebase_token.ts";
import type { JwksResponse } from "../firebase_token.ts";
import {
  createTestKey,
  jwksOf,
  NOW_MS,
  NOW_S,
  PROJECT_ID,
  signToken,
  unsignedToken,
  validClaims,
} from "./test_keys.ts";

const keyA = await createTestKey("key-a");
const otherKey = await createTestKey("key-a"); // same kid, different key

function verifier(
  jwks: () => Promise<JwksResponse> = async () => jwksOf(keyA),
  now: () => number = () => NOW_MS,
) {
  return new FirebaseTokenVerifier({ projectId: PROJECT_ID, fetchJwks: jwks, now });
}

async function rejects(token: string, reason: string, v = verifier()) {
  await assert.rejects(v.verify(token), (e: unknown) => {
    assert.ok(e instanceof InvalidTokenError, `expected InvalidTokenError, got ${e}`);
    assert.equal((e as Error).message, reason);
    return true;
  });
}

describe("FirebaseTokenVerifier", () => {
  it("accepts a valid token and returns its uid", async () => {
    const token = await signToken(keyA, validClaims("userA123"));
    assert.equal(await verifier().verify(token), "userA123");
  });

  it("rejects an expired token", async () => {
    const claims = { ...validClaims("userA123"), exp: NOW_S - 1 };
    await rejects(await signToken(keyA, claims), "expired");
  });

  it("rejects a token that expires exactly now", async () => {
    const claims = { ...validClaims("userA123"), exp: NOW_S };
    await rejects(await signToken(keyA, claims), "expired");
  });

  it("rejects a token issued in the future", async () => {
    const claims = { ...validClaims("userA123"), iat: NOW_S + 120 };
    await rejects(await signToken(keyA, claims), "iat");
  });

  it("rejects a future auth_time", async () => {
    const claims = { ...validClaims("userA123"), auth_time: NOW_S + 120 };
    await rejects(await signToken(keyA, claims), "auth_time");
  });

  it("rejects a missing exp claim", async () => {
    const { exp: _, ...claims } = validClaims("userA123");
    await rejects(await signToken(keyA, claims), "exp");
  });

  it("rejects a token of another Firebase project (aud)", async () => {
    const claims = { ...validClaims("userA123"), aud: "another-project" };
    await rejects(await signToken(keyA, claims), "audience");
  });

  it("rejects a wrong issuer", async () => {
    const claims = {
      ...validClaims("userA123"),
      iss: "https://securetoken.google.com/another-project",
    };
    await rejects(await signToken(keyA, claims), "issuer");
  });

  it("rejects an empty or too long subject", async () => {
    await rejects(
      await signToken(keyA, { ...validClaims("userA123"), sub: "" }),
      "subject",
    );
    await rejects(
      await signToken(keyA, { ...validClaims("userA123"), sub: "a".repeat(129) }),
      "subject",
    );
  });

  it("rejects a token signed with another key", async () => {
    await rejects(await signToken(otherKey, validClaims("userA123")), "signature");
  });

  it("rejects a token whose claims were changed after signing", async () => {
    const token = await signToken(keyA, validClaims("userA123"));
    const [header, , signature] = token.split(".");
    const forged = Buffer.from(JSON.stringify(validClaims("userB456")))
      .toString("base64url");
    await rejects(`${header}.${forged}.${signature}`, "signature");
  });

  it("rejects unsigned tokens such as the Auth Emulator issues", async () => {
    await rejects(unsignedToken(validClaims("userA123")), "malformed");
    const withSig = unsignedToken(validClaims("userA123")) + "abc";
    await rejects(withSig, "algorithm");
  });

  it("rejects HS256 and other algorithms", async () => {
    const token = await signToken(keyA, validClaims("userA123"), {
      alg: "HS256",
      kid: "key-a",
    });
    await rejects(token, "algorithm");
  });

  it("rejects a token without kid or with an unknown kid", async () => {
    await rejects(
      await signToken(keyA, validClaims("userA123"), { alg: "RS256" }),
      "kid",
    );
    const unknown = await createTestKey("key-unknown");
    await rejects(await signToken(unknown, validClaims("userA123")), "kid");
  });

  it("rejects malformed tokens", async () => {
    for (const token of ["", "abc", "a.b", "a.b.c.d", "!!.@@.##", "e30.e30."]) {
      await rejects(token, "malformed");
    }
  });

  it("rejects malformed base64 signatures as invalid tokens", async () => {
    const token = await signToken(keyA, validClaims("userA123"));
    const [header, payload, signature] = token.split(".");
    const cases = {
      "length 4n+1": "abcde",
      "single character": "A",
      "invalid characters": "ab+/cd",
      "padding": `${signature}==`,
      "spaces": "ab cd",
      "truncated": signature.slice(0, 10),
      "too long": signature + signature,
      "wrong length decoded": "AAAA",
    };
    for (const [name, sig] of Object.entries(cases)) {
      await assert.rejects(
        verifier().verify(`${header}.${payload}.${sig}`),
        (e: unknown) => e instanceof InvalidTokenError,
        name,
      );
    }
  });

  it("rejects malformed headers and payloads as invalid tokens", async () => {
    const token = await signToken(keyA, validClaims("userA123"));
    const [header, payload, signature] = token.split(".");
    const b64 = (v: string) => Buffer.from(v).toString("base64url");
    const cases = [
      `abcde.${payload}.${signature}`,
      `${b64("null")}.${payload}.${signature}`,
      `${b64("[1]")}.${payload}.${signature}`,
      `${b64("{not json")}.${payload}.${signature}`,
      `${b64('{"alg":"RS256","kid":5}')}.${payload}.${signature}`,
      `${header}.abcde.${signature}`,
      `${header}.${payload}`,
      `${header}..${signature}`,
      "x".repeat(9000),
      `${header}.${payload}.${signature}.`,
    ];
    for (const t of cases) {
      await assert.rejects(
        verifier().verify(t),
        (e: unknown) => e instanceof InvalidTokenError,
        t.slice(0, 40),
      );
    }
  });

  it("does not contact the key service for a malformed signature", async () => {
    let fetches = 0;
    const v = verifier(async () => {
      fetches++;
      return jwksOf(keyA);
    });
    const [header, payload] = (await signToken(keyA, validClaims("u"))).split(".");
    await rejects(`${header}.${payload}.abcde`, "malformed", v);
    assert.equal(fetches, 0);
  });

  it("caches keys and refetches after max-age", async () => {
    let fetches = 0;
    let now = NOW_MS;
    const v = verifier(async () => {
      fetches++;
      return { ...jwksOf(keyA), maxAgeSeconds: 600 };
    }, () => now);
    const token = await signToken(keyA, validClaims("userA123"));
    await v.verify(token);
    await v.verify(token);
    assert.equal(fetches, 1);
    now += 601_000;
    assert.equal(await v.verify(token), "userA123");
    assert.equal(fetches, 2);
  });

  it("picks up a rotated key, but refetches at most once a minute", async () => {
    const keyB = await createTestKey("key-b");
    let current = jwksOf(keyA);
    let fetches = 0;
    let now = NOW_MS;
    const v = verifier(async () => {
      fetches++;
      return current;
    }, () => now);
    await v.verify(await signToken(keyA, validClaims("userA123")));
    current = jwksOf(keyA, keyB);
    now += 61_000;
    assert.equal(
      await v.verify(await signToken(keyB, validClaims("userA123"))),
      "userA123",
    );
    assert.equal(fetches, 2);

    const keyC = await createTestKey("key-c");
    await rejects(await signToken(keyC, validClaims("userA123")), "kid", v);
    await rejects(await signToken(keyC, validClaims("userA123")), "kid", v);
    assert.equal(fetches, 2, "unknown kids within a minute do not refetch");
  });

  it("reports a key-set outage as a non-token error", async () => {
    const v = verifier(async () => {
      throw new Error("network down");
    });
    const token = await signToken(keyA, validClaims("userA123"));
    await assert.rejects(v.verify(token), (e: unknown) => {
      assert.ok(!(e instanceof InvalidTokenError));
      return true;
    });
  });

  it("requires a project id", () => {
    assert.throws(() => new FirebaseTokenVerifier({ projectId: "" }));
  });
});
