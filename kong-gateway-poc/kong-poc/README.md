# Kong Gateway POC — deep summary

A self-contained, fully open-source Kong Gateway proof-of-concept that
demonstrates the core gateway features **and** ships with a working
developer portal — without paying Kong a cent.

This README is the canonical reference. It is deliberately long: read it
end-to-end before running the stack so you know **what** runs, **why**
each piece is there, and **what would change** in a production deployment
or on Konnect.

---

## 0 · TL;DR

```bash
docker compose up -d --build
./scripts/smoke-test.sh
```

| Endpoint                              | What it is                              |
|---------------------------------------|-----------------------------------------|
| http://localhost:8000/v1/products     | Public route — rate-limited (30/min)    |
| http://localhost:8000/v1/orders       | Protected — needs `apikey` header       |
| http://localhost:8001                 | Kong Admin API (read-only in prod!)     |
| http://localhost:8001/metrics         | Prometheus metrics                      |
| http://localhost:8080                 | Developer portal landing page           |
| http://localhost:8080/reference.html  | Full OpenAPI reference (Redoc)          |
| http://localhost:3000                 | Sample upstream (debug only)            |

Demo API key: `demo-key-please-rotate-me`

---

## 1 · What this POC proves

| Capability                    | How it's demonstrated                                         |
|-------------------------------|---------------------------------------------------------------|
| Routing                       | One upstream service → two routes with different policies     |
| Authentication                | `key-auth` plugin on `/v1/orders`, real consumer + credential |
| Rate limiting                 | `rate-limiting` plugin (per-minute + per-hour buckets)        |
| CORS                          | `cors` plugin on the public route                             |
| Request transformation        | `request-transformer` adds upstream-side headers              |
| Observability                 | Prometheus metrics + correlation IDs + structured access logs |
| Declarative config (GitOps)   | 100 % file-driven — no DB, no Admin API writes                |
| Developer self-service        | Branded portal + Redoc reference, all OSS                     |

You exercise every one of those by running `./scripts/smoke-test.sh`.

---

## 2 · Stack architecture

```
                         ┌──────────────────────────────┐
                         │  Kong Gateway 3.7  (OSS)     │
                         │  DB-less / declarative mode  │
                         │   :8000 proxy   :8001 admin  │
       ┌── curl ────────►│  ┌──────────── routes ────┐  │
       │                 │  │ /v1/products → public  │  │
       └── browser ─────►│  │   rate-limit · cors    │  │      ┌─────────────┐
                         │  │ /v1/orders   → private │──┼─────►│ sample-api  │
                         │  │   key-auth · rate-limit│  │      │ Express:3000│
                         │  └────────────────────────┘  │      └─────────────┘
                         │  plugins: prometheus,        │
                         │           correlation-id,    │      ┌─────────────┐
                         │           file-log           │─────►│ Dev Portal  │
                         │  consumers: demo-developer   │      │ Redoc:8080  │
                         └──────────────────────────────┘      └─────────────┘
                                                                ▲
                                                                │
                                                  reads same OpenAPI spec
                                                  Kong is configured from
```

Three Docker services, no external dependencies:

* **`kong`** — `kong:3.7` (Apache 2.0). DB-less mode reads
  `config/kong.yml` on boot. No Postgres, no Cassandra.
* **`sample-api`** — minimal Node 20 / Express upstream so we have a real
  service to proxy. Two endpoints (`products`, `orders`).
* **`dev-portal`** — `nginx:alpine` serving a Redoc-rendered API
  reference plus a hand-built landing page. This is the OSS replacement
  for Konnect's hosted dev portal.

---

## 3 · Why DB-less / declarative

`config/kong.yml` is the single source of truth. Benefits:

1. **GitOps-friendly.** The repo contains the entire gateway state — diff
   it in PRs, roll back via `git revert`.
2. **No database.** Eliminates Postgres / Cassandra ops, the most common
   Kong outage cause.
3. **Reproducible environments.** Same config boots dev, staging, prod.
4. **Compatible with `decK`.** When you outgrow this POC, decK can sync
   the same YAML into a Konnect control plane in one command.

Trade-offs:

* **No Admin API writes** at runtime. To change config you redeploy with a
  new YAML.
* **Per-node rate-limit state.** With multiple Kong replicas, switch the
  `rate-limiting` plugin's `policy` from `local` to `redis` or to a
  cluster-aware backend.

---

## 4 · The plugins, one by one

### `rate-limiting`
* `/v1/products`: 30 req/min — shape public traffic, deter scrapers.
* `/v1/orders`: 60 req/min + 1 000 req/hour — bursts allowed but daily
  ceiling. Per-consumer once `key-auth` resolves the consumer.

### `key-auth`
* Header: `apikey`. `hide_credentials: true` strips the header before it
  hits the upstream — your service never sees raw keys.
* The `consumers` block creates `demo-developer` with one credential.
  Rotation = update YAML and redeploy.

### `cors`
* Public route only. Wide-open `*` for the demo; lock to your portal /
  SPA origin in production.

### `request-transformer`
* Adds `X-Forwarded-By: Kong-POC` so the upstream knows the request came
  through Kong, not via direct call.

### `correlation-id`
* Generates a `Kong-Request-ID` UUID per request. Echoed downstream so
  the upstream can log it; surfaces in client responses for support
  tickets.

### `prometheus`
* Exposes `/metrics` on the admin port (`:8001/metrics`). Status codes,
  latency histograms, bandwidth, upstream health — all scrape-ready.

### `file-log`
* Structured JSON log line per request to stdout. Pipe to whatever log
  shipper you use (Vector, Filebeat, Datadog Agent).

---

## 5 · Request lifecycle (what happens to one call)

A `GET /v1/orders` with a valid key:

1. **Listener** — Kong's NGINX accepts the TCP connection on `:8000`.
2. **Route match** — paths match `/v1/orders`; route `private-orders` selected.
3. **`rewrite` phase** — Kong-level URL/method rewrites (none here).
4. **`access` phase** — plugins run in priority order:
   * `correlation-id` — generates `Kong-Request-ID`.
   * `key-auth` — validates `apikey`; resolves consumer; strips header.
   * `rate-limiting` — checks consumer's quota; increments counter; sets
     `RateLimit-*` response headers.
   * `request-transformer` — adds `X-Forwarded-By`.
5. **Upstream call** — Kong opens / re-uses a keep-alive connection to
   `sample-api:3000`.
6. **`header_filter` / `body_filter`** — response plugins (none here).
7. **`log` phase** — `prometheus` updates counters; `file-log` writes
   the JSON line. This is async w.r.t. the client response.
8. **Client receives** the upstream JSON + Kong-added headers.

---

## 6 · Observability story

Even on OSS, you can get a real observability stack:

* **Metrics** — `prometheus` plugin → Prometheus → Grafana (point at
  `kong:8001/metrics`). The official Kong Grafana dashboard ID is `7424`.
* **Traces** — add the `opentelemetry` plugin (bundled in 3.x) and ship to
  Jaeger / Tempo / Honeycomb.
* **Logs** — `file-log` writes JSON to stdout; Docker / k8s log driver
  picks it up. `correlation-id` ties every line to a request UUID.
* **Health** — `kong health` runs in the container's healthcheck loop;
  Compose marks it (un)healthy automatically.

---

## 7 · Security posture (POC vs. production)

| Concern               | POC stance                               | Production change                       |
|-----------------------|------------------------------------------|------------------------------------------|
| TLS                   | Plain HTTP on `:8000`                    | Terminate TLS — use cert-manager or Konnect DP edge |
| Admin API exposure    | `:8001` open on the host                 | Bind to localhost only or block at firewall |
| Secret in repo        | Demo API key in `kong.yml`               | Rotate via decK + Vault / K8s secrets    |
| AuthN scheme          | `key-auth`                               | OIDC / OAuth2 / mTLS depending on caller |
| AuthZ                 | None beyond consumer existence           | Add `acl` plugin; group consumers by role|
| Rate-limit policy     | `local` (per-node)                       | `redis` or cluster-wide bucket            |
| WAF                   | None                                     | Add `coraza-waf` or `modsecurity` plugin |
| Bot detection         | None                                     | Add `bot-detection` plugin               |
| Logging PII           | Raw bodies could be logged               | Mask via `request-transformer` filters   |

---

## 8 · How to extend the POC

* **Add a route.** Append to `config/kong.yml`, redeploy.
* **Add a plugin.** Stick it under the route, redeploy. Kong has 70+ plugins
  in the OSS bundle.
* **Add a consumer.** Append under `consumers:`; for OAuth2 / JWT use the
  appropriate `*_credentials:` key.
* **Switch to OAuth2.** Replace `key-auth` with `oidc` (bundled in 3.x) or
  `oauth2`; configure your IdP; remove the consumer credential block.
* **Multi-instance.** Add a second Kong replica to `docker-compose.yml`,
  put nginx or HAProxy in front, switch rate-limit policy to redis.
* **GitOps.** Replace the volume mount with `decK sync --state kong.yml`
  in CI; on every commit the gateway reconfigures itself.

---

## 9 · Production readiness gaps (intentional, for a POC)

1. No TLS certificates wired in.
2. Admin API exposed on `:8001`.
3. `local` rate-limit policy — fine for one node, wrong for many.
4. Single Kong replica — no HA.
5. No SSO on the dev portal.
6. Demo API key is checked in.
7. No backup / DR runbook for `kong.yml` (other than git history).
8. No log shipping configured beyond stdout.

Each of these is a deliberate simplification so the POC stays one
`docker compose up` away from working.

---

## 10 · Migration path: this POC → Konnect

The same `kong.yml` and `openapi.yaml` work in Konnect — that's the whole
point. To migrate:

1. Sign up for Konnect Free at <https://konghq.com/products/kong-konnect>.
2. Create a hybrid Control Plane; download the mTLS cert + key.
3. Re-launch Kong in DP-only mode pointed at Konnect (env vars in
   `docs/konnect-walkthrough.md` step 3).
4. Push the same `kong.yml` via `decK sync` or upload through the UI.
5. Upload `openapi.yaml` to the Konnect Dev Portal — replaces our Redoc.

After step 5 you're using a **paid** product. Read
`docs/cost-comparison.md` first so you understand exactly what each line
on the bill will be.

---

## 11 · Files

```
kong-poc/
├── README.md                 ← this file
├── docker-compose.yml        ← Kong + sample-api + dev-portal
├── config/
│   ├── kong.yml              ← declarative gateway state
│   └── openapi.yaml          ← OpenAPI 3 spec (drives portal)
├── sample-api/
│   ├── Dockerfile
│   ├── package.json
│   └── server.js             ← Express app, 2 endpoints
├── dev-portal/
│   ├── index.html            ← branded landing page
│   ├── reference.html        ← Redoc-rendered reference
│   └── openapi.yaml          ← copy of the spec
├── scripts/
│   └── smoke-test.sh         ← end-to-end verification
└── docs/
    ├── cost-comparison.md    ← deep cost analysis
    └── konnect-walkthrough.md ← migrate POC to Konnect
```

---

## 12 · Sources & further reading

* Kong Gateway docs — <https://developer.konghq.com/gateway/>
* Plugin hub — <https://developer.konghq.com/plugins/>
* decK — <https://docs.konghq.com/deck/>
* Konnect Dev Portal — <https://docs.konghq.com/konnect/dev-portal/>
* Kong public pricing — <https://konghq.com/pricing>
* Cost analysis — see `docs/cost-comparison.md` in this repo
