// Local test server for the Dart contract test (test_contract/). TEST ONLY:
// runs handleRequest with in-memory storage and freshly generated signing
// keys that no real service trusts. Listens on 127.0.0.1 only.
//
//   node supabase/functions/carcare-files/tests/local_server.ts [port]
//
// Prints one JSON line: {"url", "tokenA", "tokenB", "tokenC", "expiredToken",
// "uidA", "uidB", "uidC", "quotaBytes"}. Uses the default 100 MB quota.
import { createServer } from "node:http";

import { FirebaseTokenVerifier } from "../firebase_token.ts";
import { DEFAULT_USER_QUOTA_BYTES, handleRequest } from "../handler.ts";
import { MemoryQuota } from "./memory_quota.ts";
import { MemoryStorage } from "./memory_storage.ts";
import { createTestKey, jwksOf, PROJECT_ID, signToken } from "./test_keys.ts";

const port = Number(process.argv[2] ?? 54329);
const key = await createTestKey("local-test-key");
const nowS = Math.floor(Date.now() / 1000);
const claims = (uid: string, exp = nowS + 3600) => ({
  iss: `https://securetoken.google.com/${PROJECT_ID}`,
  aud: PROJECT_ID,
  auth_time: nowS - 60,
  sub: uid,
  user_id: uid,
  iat: nowS - 30,
  exp,
});

const uidA = "contractUserA";
const uidB = "contractUserB";
const uidC = "contractUserC";
const verifier = new FirebaseTokenVerifier({
  projectId: PROJECT_ID,
  fetchJwks: async () => jwksOf(key),
});
const storage = new MemoryStorage();
const quota = new MemoryQuota();

const server = createServer(async (req, res) => {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(chunk as Buffer);
  const headers = new Headers();
  for (const [name, value] of Object.entries(req.headers)) {
    if (typeof value === "string") headers.set(name, value);
  }
  const hasBody = req.method !== "GET" && req.method !== "HEAD";
  const request = new Request(`http://127.0.0.1:${port}${req.url}`, {
    method: req.method,
    headers,
    body: hasBody ? Buffer.concat(chunks) : undefined,
  });
  const response = await handleRequest(request, {
    verifyToken: (t) => verifier.verify(t),
    storage,
    quota,
    log: (m) => console.error(`[server] ${m}`),
  });
  res.writeHead(response.status, Object.fromEntries(response.headers));
  res.end(Buffer.from(await response.arrayBuffer()));
});

server.listen(port, "127.0.0.1", async () => {
  console.log(JSON.stringify({
    url: `http://127.0.0.1:${port}`,
    uidA,
    uidB,
    tokenA: await signToken(key, claims(uidA)),
    uidC,
    quotaBytes: DEFAULT_USER_QUOTA_BYTES,
    tokenB: await signToken(key, claims(uidB)),
    tokenC: await signToken(key, claims(uidC)),
    expiredToken: await signToken(key, claims(uidA, nowS - 10)),
  }));
});
