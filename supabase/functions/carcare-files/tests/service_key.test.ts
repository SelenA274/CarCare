// Run: node --test "supabase/functions/carcare-files/tests/*.test.ts"
//
// Choice of the server-side Supabase key (fake values only).
import { describe, it } from "node:test";
import assert from "node:assert/strict";

import { resolveServiceKey } from "../service_key.ts";

const env = (values: Record<string, string>) => (name: string) => values[name];

describe("resolveServiceKey", () => {
  it("prefers the default entry of SUPABASE_SECRET_KEYS", () => {
    const key = resolveServiceKey(env({
      SUPABASE_SECRET_KEYS: JSON.stringify({ default: "sb_secret_fake_new", other: "x" }),
      SUPABASE_SERVICE_ROLE_KEY: "fake-legacy",
    }));
    assert.equal(key, "sb_secret_fake_new");
  });

  it("falls back to the legacy key when SUPABASE_SECRET_KEYS is absent", () => {
    assert.equal(
      resolveServiceKey(env({ SUPABASE_SERVICE_ROLE_KEY: "fake-legacy" })),
      "fake-legacy",
    );
  });

  it("falls back to the legacy key when there is no usable default entry", () => {
    for (const keys of ['{"other":"sb_secret_x"}', '{"default":""}', "null", "[]"]) {
      assert.equal(
        resolveServiceKey(env({
          SUPABASE_SECRET_KEYS: keys,
          SUPABASE_SERVICE_ROLE_KEY: "fake-legacy",
        })),
        "fake-legacy",
      );
    }
  });

  it("refuses to start without any key", () => {
    assert.throws(() => resolveServiceKey(env({})), /Missing server key/);
    assert.throws(
      () => resolveServiceKey(env({ SUPABASE_SECRET_KEYS: '{"other":"x"}' })),
      /Missing server key/,
    );
  });

  it("rejects malformed JSON without revealing its content", () => {
    assert.throws(
      () => resolveServiceKey(env({ SUPABASE_SECRET_KEYS: "sb_secret_fake_leak{" })),
      (error: Error) =>
        /not valid JSON/.test(error.message) && !error.message.includes("leak"),
    );
  });
});
