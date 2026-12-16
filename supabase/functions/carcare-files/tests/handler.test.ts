// Run: node --test supabase/functions/carcare-files/tests/
//
// Exercises handleRequest with the real token verifier (test signing keys)
// and in-memory storage.
import { beforeEach, describe, it } from "node:test";
import assert from "node:assert/strict";

import { FirebaseTokenVerifier } from "../firebase_token.ts";
import {
  type Bytes,
  handleRequest,
  isOwnFilePath,
  isOwnVehicleFolder,
  MAX_FILE_BYTES,
  StorageError,
} from "../handler.ts";
import { MemoryQuota } from "./memory_quota.ts";
import { MemoryStorage } from "./memory_storage.ts";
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

const BASE = "http://localhost/functions/v1/carcare-files";
const UID_A = "userAaaaaaaaaaaaaaaaaaaaaaaa";
const UID_B = "userBbbbbbbbbbbbbbbbbbbbbbbb";

const key = await createTestKey("key-1");
const tokenA = await signToken(key, validClaims(UID_A));
const tokenB = await signToken(key, validClaims(UID_B));

const PNG = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1, 2, 3]);
const JPG = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);
const PDF = new TextEncoder().encode("%PDF-1.7 test");
const GIF = new TextEncoder().encode("GIF89a.....");

const imagePath = (uid: string, vid = "veh1", name = "abc123.png") =>
  `users/${uid}/vehicles/${vid}/image/${name}`;

let storage: MemoryStorage;
let quota: MemoryQuota;
let logs: string[];

function call(
  action: string,
  {
    token = tokenA as string | null,
    method = "POST",
    query = {} as Record<string, string>,
    body = undefined as BodyInit | undefined,
    headers = {} as Record<string, string>,
  } = {},
) {
  const url = new URL(`${BASE}/${action}`);
  for (const [k, v] of Object.entries(query)) url.searchParams.set(k, v);
  const h = new Headers(headers);
  if (token !== null) h.set("authorization", `Bearer ${token}`);
  // `duplex` is required by Node (not by Deno) for streamed bodies.
  const init = { method, headers: h, body, duplex: "half" } as RequestInit;
  const request = new Request(url, init);
  const verifier = new FirebaseTokenVerifier({
    projectId: PROJECT_ID,
    fetchJwks: async () => jwksOf(key),
    now: () => NOW_MS,
  });
  return handleRequest(request, {
    verifyToken: (t) => verifier.verify(t),
    storage,
    quota,
    log: (m) => logs.push(m),
  });
}

const upload = (path: string, bytes: Bytes, token = tokenA) =>
  call("upload", { token, query: { path }, body: bytes });
const download = (path: string, token = tokenA) =>
  call("download", { token, method: "GET", query: { path } });
const remove = (path: string, token = tokenA) =>
  call("delete", { token, body: JSON.stringify({ path }) });
const removeFolder = (folder: string, token = tokenA) =>
  call("delete-folder", { token, body: JSON.stringify({ folder }) });

async function expectError(response: Response, status: number, code: string) {
  assert.equal(response.status, status);
  assert.deepEqual(await response.json(), { error: code });
}

beforeEach(() => {
  storage = new MemoryStorage();
  quota = new MemoryQuota();
  logs = [];
});

describe("authentication", () => {
  it("rejects a request without a token", async () => {
    await expectError(await upload(imagePath(UID_A), PNG, null as never), 401, "missing_token");
    await expectError(
      await call("download", { token: null, method: "GET", headers: { authorization: "Basic abc" } }),
      401,
      "missing_token",
    );
    assert.equal(storage.objects.size, 0);
  });

  it("rejects an expired token", async () => {
    const expired = await signToken(key, { ...validClaims(UID_A), exp: NOW_S - 10 });
    await expectError(await upload(imagePath(UID_A), PNG, expired), 401, "invalid_token");
    assert.equal(storage.objects.size, 0);
  });

  it("rejects a token signed by another key", async () => {
    const other = await createTestKey("key-1");
    const forged = await signToken(other, validClaims(UID_A));
    await expectError(await download(imagePath(UID_A), forged), 401, "invalid_token");
  });

  it("rejects an unsigned Auth Emulator token", async () => {
    const emulator = unsignedToken(validClaims(UID_A));
    await expectError(await download(imagePath(UID_A), emulator), 401, "invalid_token");
  });

  it("rejects a token of another Firebase project", async () => {
    const foreign = await signToken(key, { ...validClaims(UID_A), aud: "other" });
    await expectError(await download(imagePath(UID_A), foreign), 401, "invalid_token");
  });

  it("answers 503 when the key set cannot be loaded", async () => {
    const response = await handleRequest(
      new Request(`${BASE}/download?path=${imagePath(UID_A)}`, {
        headers: { authorization: `Bearer ${tokenA}` },
      }),
      {
        verifyToken: (t) =>
          new FirebaseTokenVerifier({
            projectId: PROJECT_ID,
            fetchJwks: async () => {
              throw new Error("offline");
            },
            now: () => NOW_MS,
          }).verify(t),
        storage,
        quota,
        log: (m) => logs.push(m),
      },
    );
    await expectError(response, 503, "auth_unavailable");
  });
});

describe("invalid tokens never reach storage", () => {
  it("answers 401 for every invalid token on every action", async () => {
    const [header, payload, signature] = tokenA.split(".");
    const otherKey = await createTestKey("key-1");
    const invalid: Record<string, string> = {
      "malformed signature (4n+1)": `${header}.${payload}.abcde`,
      "one-character signature": `${header}.${payload}.A`,
      "signature with invalid characters": `${header}.${payload}.ab+/cd`,
      "truncated signature": `${header}.${payload}.${signature.slice(0, 20)}`,
      "two parts": `${header}.${payload}`,
      "four parts": `${tokenA}.x`,
      "garbage": "garbage",
      "oversized": "a".repeat(9000),
      "header not JSON": `abcde.${payload}.${signature}`,
      "unsigned (emulator)": unsignedToken(validClaims(UID_A)),
      "other key": await signToken(otherKey, validClaims(UID_A)),
      "expired": await signToken(key, { ...validClaims(UID_A), exp: NOW_S - 1 }),
      "other project": await signToken(key, { ...validClaims(UID_A), aud: "x" }),
      "other issuer": await signToken(key, { ...validClaims(UID_A), iss: "https://x" }),
      "issued in the future": await signToken(key, { ...validClaims(UID_A), iat: NOW_S + 3600 }),
      "no subject": await signToken(key, { ...validClaims(UID_A), sub: "" }),
    };
    let calls = 0;
    const spy = <T extends object>(target: T): T =>
      new Proxy(target, {
        get(t, prop, receiver) {
          const value = Reflect.get(t, prop, receiver);
          if (typeof value !== "function") return value;
          return (...args: unknown[]) => {
            calls++;
            return value.apply(t, args);
          };
        },
      });
    const verifier = new FirebaseTokenVerifier({
      projectId: PROJECT_ID,
      fetchJwks: async () => jwksOf(key),
      now: () => NOW_MS,
    });
    const requests: [string, string, BodyInit | undefined][] = [
      ["upload?path=" + imagePath(UID_A), "POST", PNG],
      ["download?path=" + imagePath(UID_A), "GET", undefined],
      ["delete", "POST", JSON.stringify({ path: imagePath(UID_A) })],
      ["delete-folder", "POST", JSON.stringify({ folder: `users/${UID_A}/vehicles/veh1` })],
      ["unknown", "POST", undefined],
    ];
    for (const [name, token] of Object.entries(invalid)) {
      for (const [action, method, body] of requests) {
        const response = await handleRequest(
          new Request(`${BASE}/${action}`, {
            method,
            body,
            headers: { authorization: `Bearer ${token}` },
          }),
          {
            verifyToken: (t) => verifier.verify(t),
            storage: spy(storage),
            quota: spy(quota),
          },
        );
        assert.equal(response.status, 401, `${name} / ${action}`);
        assert.deepEqual(await response.json(), { error: "invalid_token" });
      }
    }
    assert.equal(calls, 0, "no storage or quota call for an invalid token");
  });
});

describe("upload, download and delete", () => {
  it("uploads, downloads and deletes the user's own file", async () => {
    const path = imagePath(UID_A);
    assert.equal((await upload(path, PNG)).status, 201);
    assert.equal(storage.objects.get(path)?.contentType, "image/png");

    const response = await download(path);
    assert.equal(response.status, 200);
    assert.equal(response.headers.get("content-type"), "image/png");
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.deepEqual(new Uint8Array(await response.arrayBuffer()), PNG);

    assert.equal((await remove(path)).status, 200);
    assert.equal(storage.objects.size, 0);
    await expectError(await download(path), 404, "not_found");
  });

  it("accepts JPG and PDF content with matching extensions", async () => {
    assert.equal((await upload(imagePath(UID_A, "v", "a.jpg"), JPG)).status, 201);
    assert.equal(storage.objects.get(imagePath(UID_A, "v", "a.jpg"))?.contentType, "image/jpeg");
    const pdf = `users/${UID_A}/vehicles/v/docs/receipt.pdf`;
    assert.equal((await upload(pdf, PDF)).status, 201);
    assert.equal(storage.objects.get(pdf)?.contentType, "application/pdf");
  });

  it("never overwrites an existing file", async () => {
    const path = imagePath(UID_A);
    await upload(path, PNG);
    await expectError(await upload(path, PNG), 409, "already_exists");
  });

  it("deleting a missing file succeeds (idempotent retry)", async () => {
    assert.equal((await remove(imagePath(UID_A))).status, 200);
  });

  it("deletes a whole vehicle folder, including subfolders", async () => {
    await upload(imagePath(UID_A, "veh1", "a.png"), PNG);
    await upload(imagePath(UID_A, "veh1", "b.png"), PNG);
    await upload(`users/${UID_A}/vehicles/veh1/docs/x.pdf`, PDF);
    await upload(imagePath(UID_A, "veh2", "c.png"), PNG);
    const response = await removeFolder(`users/${UID_A}/vehicles/veh1`);
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), { ok: true, removed: 3 });
    assert.deepEqual([...storage.objects.keys()], [imagePath(UID_A, "veh2", "c.png")]);
  });

  it("deletes every file the app stores under a vehicle (photo, maintenance attachments, invoices) and releases their quota", async () => {
    // The exact layouts written by the app (VehicleStoragePaths,
    // MaintenanceStoragePaths, InvoiceStoragePaths): two folder levels
    // below the vehicle for records and invoices.
    const vehicle = `users/${UID_A}/vehicles/veh1`;
    const paths = [
      `${vehicle}/image/AbCdEfGhIjKlMnOpQrSt.jpg`,
      `${vehicle}/maintenance/rec1/AbCdEfGhIjKlMnOpQrS1.pdf`,
      `${vehicle}/maintenance/rec2/AbCdEfGhIjKlMnOpQrS2.png`,
      `${vehicle}/invoices/inv1/AbCdEfGhIjKlMnOpQrS3.pdf`,
    ];
    const other = `users/${UID_A}/vehicles/veh2/maintenance/rec1/AbCdEfGhIjKlMnOpQrS4.pdf`;
    for (const path of [...paths, other]) {
      const bytes = path.endsWith(".pdf") ? PDF : path.endsWith(".png") ? PNG : JPG;
      assert.equal((await upload(path, bytes)).status, 201, path);
    }
    const before = quota.usedBytes(UID_A);

    const response = await removeFolder(vehicle);
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), { ok: true, removed: paths.length });
    assert.deepEqual([...storage.objects.keys()], [other]);
    assert.equal(quota.usedBytes(UID_A), before - (2 * PDF.length + PNG.length + JPG.length));
    assert.equal(quota.usedBytes(UID_A), PDF.length);
  });

  it("deletes folders with more than one page of files", async () => {
    for (let i = 0; i < 230; i++) {
      storage.objects.set(imagePath(UID_A, "veh1", `f${i}.png`), {
        bytes: PNG,
        contentType: "image/png",
      });
    }
    const response = await removeFolder(`users/${UID_A}/vehicles/veh1`);
    assert.deepEqual(await response.json(), { ok: true, removed: 230 });
    assert.equal(storage.objects.size, 0);
  });

  it("deleting an empty or already deleted folder succeeds (retry)", async () => {
    const response = await removeFolder(`users/${UID_A}/vehicles/gone`);
    assert.deepEqual(await response.json(), { ok: true, removed: 0 });
  });

  it("a failed folder deletion can be retried", async () => {
    await upload(imagePath(UID_A), PNG);
    storage.failNext = new Error("storage down");
    await expectError(await removeFolder(`users/${UID_A}/vehicles/veh1`), 500, "storage_error");
    assert.equal(storage.objects.size, 1);
    assert.equal((await removeFolder(`users/${UID_A}/vehicles/veh1`)).status, 200);
    assert.equal(storage.objects.size, 0);
  });

  it("a failed upload is reported and can be retried", async () => {
    const path = imagePath(UID_A);
    storage.failNext = new Error("storage down");
    await expectError(await upload(path, PNG), 500, "storage_error");
    assert.equal(storage.objects.size, 0);
    assert.equal((await upload(path, PNG)).status, 201);
  });

  it("does not log paths, tokens or uids", async () => {
    storage.failNext = new StorageError("other", `failed ${imagePath(UID_A)}`);
    await upload(imagePath(UID_A), PNG);
    assert.equal(logs.length, 1);
    for (const line of logs) {
      assert.ok(!line.includes(UID_A));
      assert.ok(!line.includes(tokenA));
    }
  });
});

describe("user isolation", () => {
  beforeEach(async () => {
    storage.objects.set(imagePath(UID_B), { bytes: PNG, contentType: "image/png" });
  });

  it("user A cannot download user B's file", async () => {
    await expectError(await download(imagePath(UID_B)), 403, "forbidden");
  });

  it("user A cannot upload into user B's folder", async () => {
    await expectError(await upload(imagePath(UID_B, "v", "new.png"), PNG), 403, "forbidden");
    assert.equal(storage.objects.size, 1);
  });

  it("user A cannot delete user B's file or folder", async () => {
    await expectError(await remove(imagePath(UID_B)), 403, "forbidden");
    await expectError(await removeFolder(`users/${UID_B}/vehicles/veh1`), 403, "forbidden");
    assert.equal(storage.objects.size, 1);
  });

  it("user B can still read their own file", async () => {
    assert.equal((await download(imagePath(UID_B), tokenB)).status, 200);
  });

  it("rejects path tricks", async () => {
    const tricks = [
      `users/${UID_A}/../${UID_B}/vehicles/veh1/image/abc123.png`,
      `users/${UID_A}/vehicles/../../${UID_B}/vehicles/veh1/image/abc123.png`,
      `users/${UID_A}/vehicles/veh1/image/%2e%2e/abc.png`,
      `/users/${UID_A}/vehicles/veh1/image/abc.png`,
      `users/${UID_A}//image/abc.png`,
      `users/${UID_A}/abc.png`,
      `users/${UID_A}x/vehicles/veh1/image/abc.png`,
      `users/${UID_A}/vehicles/veh1/image/.png`,
      `users/${UID_A}/vehicles/veh1/image/abc.png/`,
      `users/${UID_A}/vehicles/veh1/image/abc.PNG`,
      `users/${UID_A}/vehicles/veh1/image/abc.exe`,
      `users/${UID_A}/vehicles/veh 1/image/abc.png`,
      `users/${UID_A}/vehicles/veh1/image/abc.png\n`,
      "",
    ];
    for (const path of tricks) {
      await expectError(await download(path), 403, "forbidden");
      await expectError(await upload(path, PNG), 403, "forbidden");
    }
    assert.equal(storage.objects.size, 1);
  });

  it("only whole vehicle folders of the caller can be deleted", async () => {
    for (const folder of [
      `users/${UID_A}`,
      `users/${UID_A}/vehicles`,
      `users/${UID_A}/vehicles/veh1/image`,
      `users/${UID_A}/vehicles/..`,
      "users",
      "",
    ]) {
      await expectError(await removeFolder(folder), 403, "forbidden");
    }
  });

  it("path checks", () => {
    assert.ok(isOwnFilePath(UID_A, imagePath(UID_A)));
    assert.ok(!isOwnFilePath(UID_A, imagePath(UID_B)));
    assert.ok(!isOwnFilePath("a/b", "users/a/b/x/y.png"));
    assert.ok(!isOwnFilePath(UID_A, `users/${UID_A}/v/${"a".repeat(600)}.png`));
    assert.ok(isOwnVehicleFolder(UID_A, `users/${UID_A}/vehicles/veh1`));
    assert.ok(!isOwnVehicleFolder(UID_A, `users/${UID_B}/vehicles/veh1`));
  });
});

describe("file size and type", () => {
  it("rejects files larger than 10 MB", async () => {
    const big = new Uint8Array(MAX_FILE_BYTES + 1);
    big.set(PNG);
    await expectError(await upload(imagePath(UID_A), big), 413, "file_too_large");
    assert.equal(storage.objects.size, 0);
  });

  it("rejects an oversized streamed body without a Content-Length", async () => {
    const chunk = new Uint8Array(1024 * 1024);
    chunk.set(PNG);
    let sent = 0;
    const stream = new ReadableStream<Uint8Array>({
      pull(controller) {
        if (sent >= 40) return controller.close();
        sent++;
        controller.enqueue(chunk.slice());
      },
    });
    const response = await call("upload", {
      query: { path: imagePath(UID_A) },
      body: stream,
    });
    await expectError(response, 413, "file_too_large");
    assert.ok(sent < 40, "stops reading soon after the limit");
    assert.equal(storage.objects.size, 0);
  });

  it("accepts a file of exactly 10 MB", async () => {
    const max = new Uint8Array(MAX_FILE_BYTES);
    max.set(PNG);
    assert.equal((await upload(imagePath(UID_A), max)).status, 201);
  });

  it("rejects a declared Content-Length above 10 MB", async () => {
    const response = await call("upload", {
      query: { path: imagePath(UID_A) },
      body: PNG,
      headers: { "content-length": String(MAX_FILE_BYTES + 1) },
    });
    await expectError(response, 413, "file_too_large");
  });

  it("rejects unsupported content", async () => {
    await expectError(await upload(imagePath(UID_A), GIF), 415, "unsupported_file_type");
    await expectError(await upload(imagePath(UID_A), new Uint8Array()), 415, "unsupported_file_type");
    assert.equal(storage.objects.size, 0);
  });

  it("rejects content that does not match the extension", async () => {
    await expectError(await upload(imagePath(UID_A, "v", "a.jpg"), PNG), 415, "unsupported_file_type");
    await expectError(await upload(imagePath(UID_A, "v", "a.png"), PDF), 415, "unsupported_file_type");
    assert.equal(storage.objects.size, 0);
  });
});

describe("protocol", () => {
  it("rejects wrong methods and unknown actions", async () => {
    await expectError(await call("upload", { method: "GET", query: { path: imagePath(UID_A) } }), 405, "method_not_allowed");
    await expectError(await call("download", { query: { path: imagePath(UID_A) } }), 405, "method_not_allowed");
    await expectError(await call("delete", { method: "GET" }), 405, "method_not_allowed");
    await expectError(await call("list", { method: "GET" }), 404, "unknown_action");
  });

  it("rejects malformed delete bodies", async () => {
    await expectError(await call("delete", { body: "not json" }), 400, "bad_request");
    await expectError(await call("delete", { body: JSON.stringify({ path: 5 }) }), 400, "bad_request");
    await expectError(await call("delete-folder", { body: "{}" }), 400, "bad_request");
  });
});
