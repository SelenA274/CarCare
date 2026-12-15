// Run: node --test "supabase/functions/carcare-files/tests/*.test.ts"
//
// Per-user storage quota (100 MB by default), enforced by the function.
import { beforeEach, describe, it } from "node:test";
import assert from "node:assert/strict";

import {
  type Bytes,
  DEFAULT_USER_QUOTA_BYTES,
  handleRequest,
  MAX_FILE_BYTES,
  STALE_RESERVATION_SECONDS,
  StorageError,
} from "../handler.ts";
import { MemoryQuota } from "./memory_quota.ts";
import { MemoryStorage } from "./memory_storage.ts";

const BASE = "http://localhost/functions/v1/carcare-files";
// Tokens are not under test here: the verifier maps "token-<uid>" to <uid>.
const UID_A = "quotaUserA";
const UID_B = "quotaUserB";

let storage: MemoryStorage;
let quota: MemoryQuota;
let limit: number;

beforeEach(() => {
  storage = new MemoryStorage();
  quota = new MemoryQuota();
  limit = DEFAULT_USER_QUOTA_BYTES;
});

function png(size: number): Bytes {
  const bytes = new Uint8Array(size);
  bytes.set([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  return bytes;
}

const path = (uid: string, name: string, vehicle = "veh1") =>
  `users/${uid}/vehicles/${vehicle}/image/${name}.png`;

function send(uid: string, action: string, init: RequestInit = {}) {
  return handleRequest(
    new Request(`${BASE}/${action}`, {
      method: "POST",
      ...init,
      headers: { authorization: `Bearer token-${uid}` },
    }),
    {
      verifyToken: async (t) => t.replace(/^token-/, ""),
      storage,
      quota,
      quotaLimitBytes: limit,
    },
  );
}

const upload = (uid: string, p: string, size: number) =>
  send(uid, `upload?path=${encodeURIComponent(p)}`, { body: png(size) });
const remove = (uid: string, p: string) =>
  send(uid, "delete", { body: JSON.stringify({ path: p }) });
const removeFolder = (uid: string, folder: string) =>
  send(uid, "delete-folder", { body: JSON.stringify({ folder }) });

/** Bytes of [uid]'s files that really are in storage. */
function storedBytes(uid: string) {
  let total = 0;
  for (const [p, o] of storage.objects) {
    if (p.startsWith(`users/${uid}/`)) total += o.bytes.byteLength;
  }
  return total;
}

/** Fills [uid]'s quota with 10 MB files, leaving [free] bytes. */
async function fill(uid: string, free: number) {
  let remaining = limit - free;
  for (let i = 0; remaining > 0; i++) {
    const size = Math.min(MAX_FILE_BYTES, remaining);
    assert.equal((await upload(uid, path(uid, `fill${i}`), size)).status, 201);
    remaining -= size;
  }
  assert.equal(quota.usedBytes(uid), limit - free);
}

describe("quota boundaries", () => {
  it("the default quota is 100 MB", () => {
    assert.equal(DEFAULT_USER_QUOTA_BYTES, 100 * 1024 * 1024);
  });

  it("counts every stored file", async () => {
    await upload(UID_A, path(UID_A, "a"), 1000);
    await upload(UID_A, path(UID_A, "b"), 2500);
    assert.equal(quota.usedBytes(UID_A), 3500);
  });

  it("accepts an upload that fills the quota exactly", async () => {
    await fill(UID_A, 1000);
    assert.equal((await upload(UID_A, path(UID_A, "last"), 1000)).status, 201);
    assert.equal(quota.usedBytes(UID_A), limit);
  });

  it("rejects an upload one byte over the quota with a structured error", async () => {
    await fill(UID_A, 1000);
    const response = await upload(UID_A, path(UID_A, "over"), 1001);
    assert.equal(response.status, 413);
    assert.deepEqual(await response.json(), {
      error: "quota_exceeded",
      limitBytes: limit,
      usedBytes: limit - 1000,
      requestedBytes: 1001,
    });
    assert.equal(storage.objects.has(path(UID_A, "over")), false);
    assert.equal(quota.usedBytes(UID_A), limit - 1000);
  });

  it("a full quota still allows downloads and deletions", async () => {
    await fill(UID_A, 0);
    assert.equal(
      (await send(UID_A, `download?path=${path(UID_A, "fill0")}`, { method: "GET" })).status,
      200,
    );
    assert.equal((await remove(UID_A, path(UID_A, "fill0"))).status, 200);
  });

  it("a rejected file does not use quota", async () => {
    const response = await send(UID_A, `upload?path=${path(UID_A, "gif")}`, {
      body: new TextEncoder().encode("GIF89a"),
    });
    assert.equal(response.status, 415);
    assert.equal(quota.usedBytes(UID_A), 0);
  });
});

describe("concurrent uploads", () => {
  it("cannot exceed the quota together", async () => {
    limit = 10_000;
    storage.uploadDelayMs = 5;
    // 20 uploads of 1 000 bytes against a 10 000-byte quota, all at once.
    const responses = await Promise.all(
      Array.from({ length: 20 }, (_, i) => upload(UID_A, path(UID_A, `c${i}`), 1000)),
    );
    const statuses = responses.map((r) => r.status);
    assert.equal(statuses.filter((s) => s === 201).length, 10);
    assert.equal(statuses.filter((s) => s === 413).length, 10);
    assert.equal(quota.usedBytes(UID_A), 10_000);
    assert.equal(storedBytes(UID_A), 10_000);
  });

  it("the same path uploaded twice at once is stored and counted once", async () => {
    storage.uploadDelayMs = 5;
    const p = path(UID_A, "same");
    const statuses = (await Promise.all([upload(UID_A, p, 500), upload(UID_A, p, 500)]))
      .map((r) => r.status)
      .sort();
    assert.deepEqual(statuses, [201, 409]);
    assert.equal(quota.usedBytes(UID_A), 500);
  });

  it("deleting while uploading keeps the count equal to what is stored", async () => {
    limit = 5000;
    storage.uploadDelayMs = 3;
    for (let i = 0; i < 4; i++) await upload(UID_A, path(UID_A, `old${i}`), 1000);
    await Promise.all([
      ...Array.from({ length: 4 }, (_, i) => remove(UID_A, path(UID_A, `old${i}`))),
      ...Array.from({ length: 6 }, (_, i) => upload(UID_A, path(UID_A, `new${i}`), 1000)),
    ]);
    assert.equal(quota.usedBytes(UID_A), storedBytes(UID_A));
    assert.ok(quota.usedBytes(UID_A) <= limit);
  });
});

describe("deletion releases quota", () => {
  it("deleting a file releases its size", async () => {
    await upload(UID_A, path(UID_A, "a"), 4000);
    await upload(UID_A, path(UID_A, "b"), 1000);
    assert.equal((await remove(UID_A, path(UID_A, "a"))).status, 200);
    assert.equal(quota.usedBytes(UID_A), 1000);
  });

  it("deleting a file twice releases it once", async () => {
    await upload(UID_A, path(UID_A, "a"), 4000);
    await upload(UID_A, path(UID_A, "b"), 1000);
    await remove(UID_A, path(UID_A, "a"));
    await remove(UID_A, path(UID_A, "a"));
    assert.equal(quota.usedBytes(UID_A), 1000);
  });

  it("deleting a vehicle folder releases all its files, and only them", async () => {
    await upload(UID_A, path(UID_A, "a", "veh1"), 1000);
    await upload(UID_A, `users/${UID_A}/vehicles/veh1/docs/x.png`, 2000);
    await upload(UID_A, path(UID_A, "b", "veh10"), 4000);
    await removeFolder(UID_A, `users/${UID_A}/vehicles/veh1`);
    assert.equal(quota.usedBytes(UID_A), 4000);
    assert.equal(storedBytes(UID_A), 4000);
  });

  it("a full quota can be freed and reused", async () => {
    await fill(UID_A, 0);
    assert.equal((await upload(UID_A, path(UID_A, "x"), 100)).status, 413);
    await removeFolder(UID_A, `users/${UID_A}/vehicles/veh1`);
    assert.equal(quota.usedBytes(UID_A), 0);
    assert.equal((await upload(UID_A, path(UID_A, "x"), 100)).status, 201);
  });

  it("if storage removal fails, the size stays counted; a retry releases it", async () => {
    await upload(UID_A, path(UID_A, "a"), 3000);
    storage.failNext = new Error("storage down");
    assert.equal((await remove(UID_A, path(UID_A, "a"))).status, 500);
    assert.equal(quota.usedBytes(UID_A), 3000);
    assert.equal((await remove(UID_A, path(UID_A, "a"))).status, 200);
    assert.equal(quota.usedBytes(UID_A), 0);
  });

  it("if releasing fails after removal, a retry releases it", async () => {
    await upload(UID_A, path(UID_A, "a"), 3000);
    await upload(UID_A, path(UID_A, "b"), 2000);
    // remove succeeds, then the quota call fails
    const realRelease = quota.release.bind(quota);
    let failOnce = true;
    quota.release = async (uid, paths) => {
      if (failOnce) {
        failOnce = false;
        throw new Error("db down");
      }
      return realRelease(uid, paths);
    };
    assert.equal((await removeFolder(UID_A, `users/${UID_A}/vehicles/veh1`)).status, 500);
    assert.equal(storedBytes(UID_A), 0);
    assert.equal(quota.usedBytes(UID_A), 5000, "over-counted, never under-counted");
    // A retry finds no files left; the counted sizes are still released.
    assert.equal((await removeFolder(UID_A, `users/${UID_A}/vehicles/veh1`)).status, 200);
    assert.equal(quota.usedBytes(UID_A), 0);
  });
});

describe("failed uploads", () => {
  it("a failed upload releases its reservation", async () => {
    storage.failNext = new Error("storage down");
    assert.equal((await upload(UID_A, path(UID_A, "a"), 5000)).status, 500);
    assert.equal(quota.usedBytes(UID_A), 0);
    assert.equal(quota.rows.size, 0);
  });

  it("an upload stored despite an error is counted", async () => {
    const realUpload = storage.upload.bind(storage);
    storage.upload = async (p, b, t) => {
      await realUpload(p, b, t);
      throw new StorageError("other", "answer lost");
    };
    assert.equal((await upload(UID_A, path(UID_A, "a"), 5000)).status, 500);
    assert.equal(quota.usedBytes(UID_A), 5000);
    assert.equal(quota.rows.get(path(UID_A, "a"))?.state, "stored");
  });

  it("a stored file stays reserved when recording it fails; it is settled later", async () => {
    quota.failNextCommit = new Error("db down");
    assert.equal((await upload(UID_A, path(UID_A, "a"), 5000)).status, 201);
    assert.equal(quota.rows.get(path(UID_A, "a"))?.state, "pending");
    assert.equal(quota.usedBytes(UID_A), 5000);

    quota.now = () => Date.now() + (STALE_RESERVATION_SECONDS + 1) * 1000;
    await upload(UID_A, path(UID_A, "b"), 1000);
    assert.equal(quota.rows.get(path(UID_A, "a"))?.state, "stored");
    assert.equal(quota.usedBytes(UID_A), 6000);
  });

  it("a stale reservation without a file is released", async () => {
    // A request that reserved and then stopped (e.g. the function ended).
    await quota.reserve(UID_A, path(UID_A, "ghost"), 9000, limit);
    assert.equal(quota.usedBytes(UID_A), 9000);
    quota.now = () => Date.now() + (STALE_RESERVATION_SECONDS + 1) * 1000;
    await upload(UID_A, path(UID_A, "b"), 1000);
    assert.equal(quota.usedBytes(UID_A), 1000);
    assert.equal(quota.rows.has(path(UID_A, "ghost")), false);
  });

  it("a recent reservation is left alone (its upload may still run)", async () => {
    await quota.reserve(UID_A, path(UID_A, "running"), 9000, limit);
    await upload(UID_A, path(UID_A, "b"), 1000);
    assert.equal(quota.usedBytes(UID_A), 10_000);
  });

  it("when the quota database is down, nothing is stored", async () => {
    quota.failNext = new Error("db down");
    assert.equal((await upload(UID_A, path(UID_A, "a"), 1000)).status, 500);
    assert.equal(storage.objects.size, 0);
  });
});

describe("cross-user isolation", () => {
  it("each user has their own quota", async () => {
    await fill(UID_A, 0);
    assert.equal((await upload(UID_B, path(UID_B, "b"), 5000)).status, 201);
    assert.equal(quota.usedBytes(UID_B), 5000);
    assert.equal(quota.usedBytes(UID_A), limit);
  });

  it("a user cannot release another user's quota", async () => {
    await upload(UID_B, path(UID_B, "b"), 5000);
    assert.equal((await remove(UID_A, path(UID_B, "b"))).status, 403);
    assert.equal((await removeFolder(UID_A, `users/${UID_B}/vehicles/veh1`)).status, 403);
    assert.equal(quota.usedBytes(UID_B), 5000);
    // Even a direct call with the wrong uid changes nothing.
    await quota.release(UID_A, [path(UID_B, "b")]);
    await quota.settle(UID_A, path(UID_B, "b"), false);
    assert.equal(quota.usedBytes(UID_B), 5000);
  });

  it("a user cannot charge another user's quota", async () => {
    assert.equal((await upload(UID_A, path(UID_B, "x"), 5000)).status, 403);
    assert.equal(quota.usedBytes(UID_B), 0);
    assert.equal(quota.usedBytes(UID_A), 0);
  });

  it("one user's concurrent uploads do not block another user's", async () => {
    limit = 3000;
    storage.uploadDelayMs = 3;
    const results = await Promise.all([
      ...Array.from({ length: 5 }, (_, i) => upload(UID_A, path(UID_A, `a${i}`), 1000)),
      ...Array.from({ length: 5 }, (_, i) => upload(UID_B, path(UID_B, `b${i}`), 1000)),
    ]);
    const ok = (uid: string) =>
      results.filter((r, i) => r.status === 201 && (i < 5) === (uid === UID_A)).length;
    assert.equal(ok(UID_A), 3);
    assert.equal(ok(UID_B), 3);
  });
});
