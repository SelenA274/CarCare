// In-memory QuotaStore with the same semantics as the Postgres functions in
// supabase/file_quota.sql. Test-only.
//
// Like the SQL version, every method holds the user's lock for its whole
// duration. Each method yields between reading and writing, so concurrent
// requests really interleave and a missing lock would show up in tests.

import type { QuotaStore, ReserveResult } from "../handler.ts";

interface Row {
  uid: string;
  size: number;
  state: "pending" | "stored";
  createdAtMs: number;
}

const tick = () => new Promise((r) => setTimeout(r, 1));

export class MemoryQuota implements QuotaStore {
  readonly rows = new Map<string, Row>();
  readonly used = new Map<string, number>();
  #locks = new Map<string, Promise<void>>();
  now: () => number = () => Date.now();
  /** When set, the next call fails with this error. */
  failNext: Error | null = null;
  /** Fails only the next `settle(…, true)` call. */
  failNextCommit: Error | null = null;

  /** Runs [action] while holding [uid]'s lock (like SELECT … FOR UPDATE). */
  async #locked<T>(uid: string, action: () => Promise<T>): Promise<T> {
    const failure = this.failNext;
    this.failNext = null;
    if (failure) throw failure;
    const previous = this.#locks.get(uid) ?? Promise.resolve();
    let unlock!: () => void;
    const current = new Promise<void>((r) => (unlock = r));
    this.#locks.set(uid, previous.then(() => current));
    await previous;
    try {
      return await action();
    } finally {
      unlock();
    }
  }

  usedBytes(uid: string) {
    return this.used.get(uid) ?? 0;
  }

  reserve(uid: string, path: string, size: number, limit: number) {
    return this.#locked(uid, async (): Promise<ReserveResult> => {
      const used = this.usedBytes(uid);
      await tick();
      if (this.rows.has(path)) return { ok: false, reason: "exists" };
      if (used + size > limit) {
        return { ok: false, reason: "quota_exceeded", usedBytes: used, limitBytes: limit };
      }
      this.used.set(uid, used + size);
      this.rows.set(path, { uid, size, state: "pending", createdAtMs: this.now() });
      return { ok: true };
    });
  }

  settle(uid: string, path: string, stored: boolean) {
    if (stored && this.failNextCommit) {
      const failure = this.failNextCommit;
      this.failNextCommit = null;
      return Promise.reject(failure);
    }
    return this.#locked(uid, async () => {
      const row = this.rows.get(path);
      await tick();
      if (!row || row.uid !== uid || row.state !== "pending") return;
      if (stored) {
        row.state = "stored";
      } else {
        this.rows.delete(path);
        this.used.set(uid, this.usedBytes(uid) - row.size);
      }
    });
  }

  release(uid: string, paths: string[]) {
    return this.#locked(uid, async () => {
      await tick();
      for (const path of paths) {
        const row = this.rows.get(path);
        if (!row || row.uid !== uid || row.state !== "stored") continue;
        this.rows.delete(path);
        this.used.set(uid, this.usedBytes(uid) - row.size);
      }
    });
  }

  storedUnder(uid: string, prefix: string) {
    return this.#locked(uid, async () =>
      [...this.rows]
        .filter(([p, r]) => r.uid === uid && r.state === "stored" && p.startsWith(prefix))
        .map(([p]) => p)
    );
  }

  stalePending(uid: string, olderThanSeconds: number) {
    return this.#locked(uid, async () =>
      [...this.rows]
        .filter(([, r]) =>
          r.uid === uid && r.state === "pending" &&
          this.now() - r.createdAtMs > olderThanSeconds * 1000
        )
        .map(([p]) => p)
    );
  }
}
