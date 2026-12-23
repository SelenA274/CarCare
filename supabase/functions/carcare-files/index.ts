// Supabase Edge Function entry point (Deno). Deployed to the CarCare
// Supabase project.
//
// Required configuration (see docs/architecture/environments.md, "Supabase
// file storage setup", and docs/architecture/architecture.md §8):
//   * FIREBASE_PROJECT_ID   secret, "carcare-f449a"
//   * SUPABASE_URL and the server key, provided by Supabase to every Edge
//     Function: SUPABASE_SECRET_KEYS (current) or SUPABASE_SERVICE_ROLE_KEY
//     (legacy fallback); see service_key.ts. The key stays on the server;
//     the app never receives it.
//   * CARCARE_BUCKET        optional, default "carcare-files"
//   * CARCARE_USER_QUOTA_BYTES  optional, default 104857600 (100 MB)
//   * The SQL objects of supabase/file_quota.sql (per-user quota).
//   * supabase/config.toml sets verify_jwt = false for this function: the
//     caller sends a Firebase ID token (not a Supabase JWT), and this
//     function verifies it itself before doing anything.
import { createClient } from "npm:@supabase/supabase-js@2";

import { FirebaseTokenVerifier } from "./firebase_token.ts";
import {
  DEFAULT_USER_QUOTA_BYTES,
  type FileStorage,
  handleRequest,
  type QuotaStore,
  type ReserveResult,
  StorageError,
} from "./handler.ts";
import { resolveServiceKey } from "./service_key.ts";

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing environment variable ${name}`);
  return value;
}

const projectId = requiredEnv("FIREBASE_PROJECT_ID");
const bucketName = Deno.env.get("CARCARE_BUCKET") ?? "carcare-files";
const supabase = createClient(
  requiredEnv("SUPABASE_URL"),
  resolveServiceKey((name) => Deno.env.get(name)),
  { auth: { persistSession: false, autoRefreshToken: false } },
);
const bucket = supabase.storage.from(bucketName);
const verifier = new FirebaseTokenVerifier({ projectId });

const quotaSetting = Deno.env.get("CARCARE_USER_QUOTA_BYTES");
const quotaLimitBytes = quotaSetting ? Number(quotaSetting) : DEFAULT_USER_QUOTA_BYTES;
if (!Number.isSafeInteger(quotaLimitBytes) || quotaLimitBytes < 0) {
  throw new Error("CARCARE_USER_QUOTA_BYTES must be a non-negative integer");
}

/** HTTP status of a Supabase Storage error, as far as it reports one. */
function statusOf(error: unknown): number | undefined {
  const e = error as { status?: unknown; statusCode?: unknown };
  const value = Number(e?.statusCode ?? e?.status);
  return Number.isFinite(value) ? value : undefined;
}

const storage: FileStorage = {
  async upload(path, bytes, contentType) {
    const { error } = await bucket.upload(path, bytes, {
      contentType,
      upsert: false, // never overwrite
    });
    if (error) {
      throw new StorageError(statusOf(error) === 409 ? "conflict" : "other");
    }
  },
  async download(path) {
    const { data, error } = await bucket.download(path);
    if (error) {
      const status = statusOf(error);
      throw new StorageError(
        status === 404 || status === 400 ? "notFound" : "other",
      );
    }
    return new Uint8Array(await data.arrayBuffer());
  },
  async remove(paths) {
    const { error } = await bucket.remove(paths);
    if (error) throw new StorageError("other");
  },
  async exists(path) {
    // Lists the parent folder, filtered by the file name (a prefix search),
    // and compares names exactly.
    const slash = path.lastIndexOf("/");
    const folder = path.slice(0, slash);
    const name = path.slice(slash + 1);
    const { data, error } = await bucket.list(folder, { limit: 100, search: name });
    if (error) throw new StorageError("other");
    return (data ?? []).some((entry) => entry.name === name && entry.id !== null);
  },
  async list(prefix, limit, offset) {
    const { data, error } = await bucket.list(prefix, { limit, offset });
    if (error) throw new StorageError("other");
    // Folders are returned without an id.
    return (data ?? []).map((entry) => ({
      name: entry.name,
      isFolder: entry.id === null,
    }));
  },
};

/** Calls a function of file_quota.sql; any database error is an outage. */
async function rpc<T>(name: string, args: Record<string, unknown>): Promise<T> {
  const { data, error } = await supabase.rpc(name, args);
  if (error) throw new Error(`quota database: ${error.code ?? "error"}`);
  return data as T;
}

const quota: QuotaStore = {
  async reserve(uid, path, sizeBytes, limitBytes) {
    const result = await rpc<{
      ok: boolean;
      reason?: string;
      used_bytes?: number;
      limit_bytes?: number;
    }>("carcare_reserve_file", {
      p_user_id: uid,
      p_path: path,
      p_size: sizeBytes,
      p_limit: limitBytes,
    });
    if (result.ok) return { ok: true } satisfies ReserveResult;
    if (result.reason === "exists") return { ok: false, reason: "exists" };
    if (result.reason === "quota_exceeded") {
      return {
        ok: false,
        reason: "quota_exceeded",
        usedBytes: Number(result.used_bytes),
        limitBytes: Number(result.limit_bytes),
      };
    }
    throw new Error("quota database: unexpected answer");
  },
  async settle(uid, path, stored) {
    await rpc("carcare_settle_file", { p_user_id: uid, p_path: path, p_stored: stored });
  },
  async release(uid, paths) {
    if (paths.length === 0) return;
    await rpc("carcare_release_files", { p_user_id: uid, p_paths: paths });
  },
  async storedUnder(uid, prefix) {
    return await rpc<string[]>("carcare_stored_files", {
      p_user_id: uid,
      p_prefix: prefix,
    }) ?? [];
  },
  async stalePending(uid, olderThanSeconds) {
    return await rpc<string[]>("carcare_stale_reservations", {
      p_user_id: uid,
      p_seconds: olderThanSeconds,
    }) ?? [];
  },
};

Deno.serve((request) =>
  handleRequest(request, {
    verifyToken: (token) => verifier.verify(token),
    storage,
    quota,
    quotaLimitBytes,
    log: (message) => console.error(`[carcare-files] ${message}`),
  })
);
