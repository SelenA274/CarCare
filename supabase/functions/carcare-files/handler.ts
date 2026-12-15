// CarCare file service: the only way the app reaches Supabase Storage.
//
// Every request carries the user's Firebase ID token. The function verifies
// it, then allows access only below `users/{uid}/` of that user. Files are
// streamed through the function, so the app never receives a storage URL
// and never holds a privileged key. Runtime-neutral (Web standard APIs);
// the Deno entry point is index.ts.
//
// API (all requests: `Authorization: Bearer <Firebase ID token>`):
//   POST /upload?path=<path>         body: file bytes        -> 201
//   GET  /download?path=<path>                               -> 200 bytes
//   POST /delete         {"path": "<path>"}                  -> 200
//   POST /delete-folder  {"folder": "users/{uid}/vehicles/{vehicleId}"} -> 200
// Errors: {"error": "<code>"} with 400, 401, 403, 404, 405, 409, 413, 415,
// 503 or 500. A full storage quota is 413 with
//   {"error": "quota_exceeded", "limitBytes", "usedBytes", "requestedBytes"}.
//
// Storage quota: every stored file is recorded with its size (QuotaStore,
// Postgres in index.ts). An upload first reserves its size atomically per
// user, so concurrent uploads cannot exceed the limit together; a failed
// upload releases the reservation, a deletion releases the file's size
// after the file is gone.

import { InvalidTokenError } from "./firebase_token.ts";

/** PRD NFR-16: at most 10 MB per file. */
export const MAX_FILE_BYTES = 10 * 1024 * 1024;

/** Default total storage per Firebase user: 100 MB. */
export const DEFAULT_USER_QUOTA_BYTES = 100 * 1024 * 1024;

/**
 * A reservation older than this belongs to a request that can no longer be
 * running (Supabase ends a function after at most 400 s), so it is settled
 * by checking whether its file exists.
 */
export const STALE_RESERVATION_SECONDS = 15 * 60;

export type FileType = "jpg" | "png" | "pdf";

/**
 * File bytes backed by a plain ArrayBuffer (never a SharedArrayBuffer), as
 * Response and Request bodies require. `Uint8Array<ArrayBuffer>` in
 * TypeScript >= 5.7 (Deno 2.2+); plain `Uint8Array` before (the Deno 2.1
 * line of Supabase Edge Runtime). Written this way so both type-check.
 */
export type Bytes = ReturnType<Uint8Array["slice"]>;

export const CONTENT_TYPES: Record<FileType, string> = {
  jpg: "image/jpeg",
  png: "image/png",
  pdf: "application/pdf",
};

/** Storage operations used by the function (Supabase Storage in index.ts). */
export interface FileStorage {
  /** Fails with StorageError("conflict") if the object exists. */
  upload(path: string, bytes: Bytes, contentType: string): Promise<void>;
  /** Fails with StorageError("notFound") if the object does not exist. */
  download(path: string): Promise<Bytes>;
  /** Removes the objects; missing objects are ignored. */
  remove(paths: string[]): Promise<void>;
  /** Whether the object exists. */
  exists(path: string): Promise<boolean>;
  /** Direct children of [prefix]; folders have `isFolder: true`. */
  list(
    prefix: string,
    limit: number,
    offset: number,
  ): Promise<{ name: string; isFolder: boolean }[]>;
}

export type StorageErrorKind = "notFound" | "conflict" | "other";

export class StorageError extends Error {
  readonly kind: StorageErrorKind;

  constructor(kind: StorageErrorKind, message: string = kind) {
    super(message);
    this.name = "StorageError";
    this.kind = kind;
  }
}

export type ReserveResult =
  | { ok: true }
  | { ok: false; reason: "exists" }
  | {
    ok: false;
    reason: "quota_exceeded";
    usedBytes: number;
    limitBytes: number;
  };

/**
 * Per-user storage accounting. Every method is atomic for one user: the
 * Postgres implementation locks the user's usage row first (see
 * supabase/file_quota.sql). Methods only ever touch rows of [uid].
 */
export interface QuotaStore {
  /**
   * Reserves [sizeBytes] for [path] if the user's used plus reserved bytes
   * stay within [limitBytes]; `exists` if [path] is already recorded.
   */
  reserve(
    uid: string,
    path: string,
    sizeBytes: number,
    limitBytes: number,
  ): Promise<ReserveResult>;
  /** Ends a reservation: kept as a stored file, or released. Idempotent. */
  settle(uid: string, path: string, stored: boolean): Promise<void>;
  /** Releases the sizes of stored files that were deleted. Idempotent. */
  release(uid: string, paths: string[]): Promise<void>;
  /** Paths of stored files below [prefix]. */
  storedUnder(uid: string, prefix: string): Promise<string[]>;
  /** Paths of reservations older than [olderThanSeconds]. */
  stalePending(uid: string, olderThanSeconds: number): Promise<string[]>;
}

export interface HandlerDependencies {
  /** Returns the Firebase uid of a valid token; throws InvalidTokenError. */
  verifyToken(token: string): Promise<string>;
  storage: FileStorage;
  quota: QuotaStore;
  /** Total bytes per user; defaults to [DEFAULT_USER_QUOTA_BYTES]. */
  quotaLimitBytes?: number;
  /** Records failures without file paths or tokens. */
  log?: (message: string) => void;
}

const SEGMENT = "[A-Za-z0-9_-]{1,128}";
const UID = /^[A-Za-z0-9]{1,128}$/;

/** Detects JPG, PNG or PDF from the content, not from a name or header. */
export function detectFileType(bytes: Uint8Array): FileType | null {
  const startsWith = (signature: number[]) =>
    bytes.length >= signature.length &&
    signature.every((b, i) => bytes[i] === b);
  if (startsWith([0xff, 0xd8, 0xff])) return "jpg";
  if (startsWith([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) return "png";
  if (startsWith([0x25, 0x50, 0x44, 0x46, 0x2d])) return "pdf";
  return null;
}

/**
 * Whether [path] is a file path the user [uid] may use:
 * `users/{uid}/<1–6 folders>/<name>.(jpg|png|pdf)`, only safe characters,
 * no empty, relative or hidden segments.
 */
export function isOwnFilePath(uid: string, path: string): boolean {
  if (!UID.test(uid) || path.length > 512) return false;
  const pattern = new RegExp(
    `^users/${uid}/(?:${SEGMENT}/){1,6}${SEGMENT}\\.(?:jpg|png|pdf)$`,
  );
  return pattern.test(path);
}

/** Only a whole vehicle folder may be deleted at once. */
export function isOwnVehicleFolder(uid: string, folder: string): boolean {
  if (!UID.test(uid)) return false;
  return new RegExp(`^users/${uid}/vehicles/${SEGMENT}$`).test(folder);
}

function json(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });
}

const error = (status: number, code: string) => json(status, { error: code });

/** Reads at most [limit] + 1 bytes, so an oversized body is never buffered. */
async function readLimited(
  request: Request,
  limit: number,
): Promise<Bytes | null> {
  const declared = request.headers.get("content-length");
  if (declared !== null && Number(declared) > limit) return null;
  if (!request.body) return new Uint8Array(0);
  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > limit) {
      await reader.cancel();
      return null;
    }
    chunks.push(value);
  }
  const result = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    result.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return result;
}

async function readJsonField(
  request: Request,
  field: string,
): Promise<string | null> {
  const body = await readLimited(request, 4096);
  if (body === null) return null;
  try {
    const parsed = JSON.parse(new TextDecoder().decode(body));
    const value = parsed?.[field];
    return typeof value === "string" ? value : null;
  } catch {
    return null;
  }
}

/** Every file below [prefix], recursively. */
async function listFiles(storage: FileStorage, prefix: string): Promise<string[]> {
  const pageSize = 100;
  const files: string[] = [];
  for (let offset = 0;; offset += pageSize) {
    const page = await storage.list(prefix, pageSize, offset);
    for (const entry of page) {
      const path = `${prefix}/${entry.name}`;
      if (entry.isFolder) files.push(...await listFiles(storage, path));
      else files.push(path);
    }
    if (page.length < pageSize) return files;
  }
}

const errorName = (e: unknown) => (e instanceof Error ? e.name : typeof e);

/**
 * Settles reservations left by requests that ended before settling them
 * (for example a function stopped by the platform). A file that exists is
 * counted; a missing one is released.
 */
async function settleStaleReservations(deps: HandlerDependencies, uid: string) {
  const stale = await deps.quota.stalePending(uid, STALE_RESERVATION_SECONDS);
  for (const path of stale) {
    await deps.quota.settle(uid, path, await deps.storage.exists(path));
  }
}

/**
 * After a failed upload, the file may still have been stored (for example
 * when only the answer was lost). Counted if it exists, released if not;
 * left for [settleStaleReservations] when even that cannot be checked.
 */
async function settleFailedUpload(
  deps: HandlerDependencies,
  uid: string,
  path: string,
  log: (message: string) => void,
) {
  try {
    await deps.quota.settle(uid, path, await deps.storage.exists(path));
  } catch (e) {
    log(`settling a failed upload failed: ${errorName(e)}`);
  }
}

/** Handles one request. Never exposes storage details to the caller. */
export async function handleRequest(
  request: Request,
  deps: HandlerDependencies,
): Promise<Response> {
  const log = deps.log ?? (() => {});
  const url = new URL(request.url);
  // The last path segment is the action, so the function works both at
  // /functions/v1/carcare-files/<action> and behind a local test server.
  const action = url.pathname.split("/").filter(Boolean).pop() ?? "";

  const authorization = request.headers.get("authorization") ?? "";
  const match = /^Bearer (\S+)$/.exec(authorization);
  if (!match) return error(401, "missing_token");

  let uid: string;
  try {
    uid = await deps.verifyToken(match[1]);
  } catch (e) {
    if (e instanceof InvalidTokenError) return error(401, "invalid_token");
    log(`token verification unavailable: ${(e as Error).message}`);
    return error(503, "auth_unavailable");
  }
  if (!UID.test(uid)) return error(403, "forbidden");

  try {
    switch (action) {
      case "upload": {
        if (request.method !== "POST") return error(405, "method_not_allowed");
        const path = url.searchParams.get("path") ?? "";
        if (!isOwnFilePath(uid, path)) return error(403, "forbidden");
        const bytes = await readLimited(request, MAX_FILE_BYTES);
        if (bytes === null) return error(413, "file_too_large");
        const type = detectFileType(bytes);
        // The extension must match the real content.
        if (type === null || !path.endsWith(`.${type}`)) {
          return error(415, "unsupported_file_type");
        }
        const limitBytes = deps.quotaLimitBytes ?? DEFAULT_USER_QUOTA_BYTES;
        await settleStaleReservations(deps, uid);
        const reservation = await deps.quota.reserve(
          uid,
          path,
          bytes.byteLength,
          limitBytes,
        );
        if (!reservation.ok) {
          if (reservation.reason === "exists") {
            return error(409, "already_exists");
          }
          return json(413, {
            error: "quota_exceeded",
            limitBytes: reservation.limitBytes,
            usedBytes: reservation.usedBytes,
            requestedBytes: bytes.byteLength,
          });
        }
        try {
          await deps.storage.upload(path, bytes, CONTENT_TYPES[type]);
        } catch (e) {
          await settleFailedUpload(deps, uid, path, log);
          throw e;
        }
        try {
          await deps.quota.settle(uid, path, true);
        } catch (e) {
          // The file is stored and its size stays reserved; the next
          // upload of this user settles the reservation as stored.
          log(`settling an upload failed: ${errorName(e)}`);
        }
        return json(201, { ok: true });
      }
      case "download": {
        if (request.method !== "GET") return error(405, "method_not_allowed");
        const path = url.searchParams.get("path") ?? "";
        if (!isOwnFilePath(uid, path)) return error(403, "forbidden");
        const bytes = await deps.storage.download(path);
        const type = detectFileType(bytes);
        return new Response(bytes, {
          status: 200,
          headers: {
            "content-type": type ? CONTENT_TYPES[type] : "application/octet-stream",
            "cache-control": "no-store",
          },
        });
      }
      case "delete": {
        if (request.method !== "POST") return error(405, "method_not_allowed");
        const path = await readJsonField(request, "path");
        if (path === null) return error(400, "bad_request");
        if (!isOwnFilePath(uid, path)) return error(403, "forbidden");
        // File first, then its size: a failure in between leaves the size
        // counted (never the reverse), and a retry completes both steps.
        await deps.storage.remove([path]);
        await deps.quota.release(uid, [path]);
        return json(200, { ok: true });
      }
      case "delete-folder": {
        if (request.method !== "POST") return error(405, "method_not_allowed");
        const folder = await readJsonField(request, "folder");
        if (folder === null) return error(400, "bad_request");
        if (!isOwnVehicleFolder(uid, folder)) return error(403, "forbidden");
        // Recorded before listing: each of these files was stored before
        // the listing, so it is listed and removed below and its size can
        // be released afterwards. Files stored meanwhile stay counted.
        const counted = await deps.quota.storedUnder(uid, `${folder}/`);
        const files = await listFiles(deps.storage, folder);
        for (let i = 0; i < files.length; i += 100) {
          await deps.storage.remove(files.slice(i, i + 100));
        }
        await deps.quota.release(uid, counted);
        return json(200, { ok: true, removed: files.length });
      }
      default:
        return error(404, "unknown_action");
    }
  } catch (e) {
    if (e instanceof StorageError && e.kind === "notFound") {
      return error(404, "not_found");
    }
    if (e instanceof StorageError && e.kind === "conflict") {
      return error(409, "already_exists");
    }
    log(`${action} failed: ${errorName(e)}`);
    return error(500, "storage_error");
  }
}
