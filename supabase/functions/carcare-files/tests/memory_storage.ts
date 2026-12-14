// In-memory FileStorage with the same contract as the Supabase adapter in
// index.ts. Test-only.

import { StorageError } from "../handler.ts";
import type { FileStorage } from "../handler.ts";

export class MemoryStorage implements FileStorage {
  readonly objects = new Map<string, { bytes: Uint8Array; contentType: string }>();
  /** When set, the next operation fails with this error. */
  failNext: Error | null = null;
  /** Milliseconds each upload waits before storing (to interleave requests). */
  uploadDelayMs = 0;

  #maybeFail() {
    const failure = this.failNext;
    this.failNext = null;
    if (failure) throw failure;
  }

  async upload(path: string, bytes: Uint8Array, contentType: string) {
    this.#maybeFail();
    if (this.uploadDelayMs > 0) {
      await new Promise((r) => setTimeout(r, this.uploadDelayMs));
    }
    if (this.objects.has(path)) throw new StorageError("conflict");
    this.objects.set(path, { bytes, contentType });
  }

  async download(path: string) {
    this.#maybeFail();
    const object = this.objects.get(path);
    if (!object) throw new StorageError("notFound");
    return object.bytes;
  }

  async remove(paths: string[]) {
    this.#maybeFail();
    for (const path of paths) this.objects.delete(path);
  }

  async exists(path: string) {
    this.#maybeFail();
    return this.objects.has(path);
  }

  async list(prefix: string, limit: number, offset: number) {
    this.#maybeFail();
    const children = new Map<string, boolean>();
    for (const path of [...this.objects.keys()].sort()) {
      if (!path.startsWith(`${prefix}/`)) continue;
      const rest = path.slice(prefix.length + 1).split("/");
      children.set(rest[0], rest.length > 1 || children.get(rest[0]) === true);
    }
    return [...children]
      .map(([name, isFolder]) => ({ name, isFolder }))
      .slice(offset, offset + limit);
  }
}
