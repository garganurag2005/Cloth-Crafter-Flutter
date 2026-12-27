# Cloth Crafter 1.3.0 verification guide

The Android release connects directly to Firebase. The Node process serves the local demo only. Its metrics cannot measure Android or Firebase latency.

## Instrumented local preview

Start the demo emulators as described in README.md. Run these PowerShell commands in the Flutter project with Node 22.

```powershell
npm ci --prefix tool/preview --ignore-scripts
flutter build web --no-web-resources-cdn --pwa-strategy=none --dart-define=HOST=127.0.0.1
$env:CC_PORT='5123'
$env:CC_WORKERS='2'
$env:CC_BACKUPS="$env:LOCALAPPDATA/ClothCrafterWebSnapshots"
node tool/preview/server.mjs
```

Open http://127.0.0.1:5123/ and /_metrics. To update, rebuild and then run New-Item build/web/.ready -ItemType File -Force. Use a separate terminal for node tool/preview/test.mjs. For an existing local Redis instance on 127.0.0.1 port 6379, set CC_REDIS=1 before launch. No external collectors or paid services are required.

## Checklist

| Item | Scope and limitations |
|---|---|
| Redis | Optional shared Brotli cache for static files, one-day expiry. Local instance unavailable. RAM fallback tested. |
| Search | 320 ms debounce on loaded results. |
| Lazy images | Horizontal catalog and portfolio pages build on demand. Provider batches still load visible and offscreen covers together. |
| WebP | Android background conversion keeps smaller uploads. Bundled samples remain PNG. |
| Pagination | Firestore windows grow by 16, latest first for chat retrieval. Not cursor pagination. Some dashboard counts and application identifiers still read full filtered lists. |
| N+1 | Shared job application listener and grouped profile queries of up to 16 application rows. |
| Brotli | Local static web preview only. |
| Skeletons | Shared loading placeholder. |
| Optimistic UI | Chat shows pending writes until acknowledged. Failed writes retain the draft. |
| Layout stability | Reserved image areas. No guarantee for every dynamic text change. |
| Responsive layout | Constrained page widths and scrollable small-screen forms. |
| Empty states | Lists, filters and empty chat. |
| Transitions | Detail views fade and respect reduced motion. |
| Argon2id | Firebase Auth handles passwords. No custom hash database. |
| API keys | Firebase client identifiers remain in the app. No signing passwords or server credentials in the source archive. |
| RBAC | Firestore and Storage rules check roles and membership. |
| SQL injection | Firestore SDK typed queries. No SQL interface. |
| Rate limits | Chat UI cooldown. Server cooldown in emulator rules only. No global abuse protection. |
| Secure cookies | No custom session cookies. Firebase SDK manages sessions. |
| Horizontal scale | Local cluster supports up to four processes on one host. No multi-host deployment. |
| Job queue | Android serial photo executor. No durable server queue. |
| Stateless servers | Local static workers hold disposable caches and measurements only. |
| Load balancing | Node round-robin connections on loopback. |
| Circuit breaker | Three transient photo read failures pause reads for 20 seconds. |
| Idempotency | Stable job and order document IDs per form, deterministic application IDs, retry ID for the latest unchanged chat draft. No general cross-device deduplication. |
| Backups | Optional daily local static build snapshot while preview runs. No production records, auth or database backups. No automatic pruning. |
| Structured logs | Local JSON events omit query strings and user data. |
| OpenTelemetry | Local Node HTTP spans with a JSON exporter. |
| Timeouts | Auth, photo reads, message acknowledgements and preview HTTP. A timeout cannot cancel an already submitted Firebase write. |
| Integration tests | Demo SDK flows, Flutter widget tests and isolated Node preview checks. No live-account automation. |
| Automatic rollback | Invalid entry scripts and missing files retain the prior in-memory deployment. No runtime crash detection or Android rollback. |
| p95 | Rolling last 500 static request durations per process. No public endpoint or alerts. |
