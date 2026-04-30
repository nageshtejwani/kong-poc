# Kong Konnect — Dev Portal walkthrough (free tier)

This walkthrough takes you from "no Konnect account" to "external developer
self-registers and calls a protected API" in roughly 30 minutes, **without
spending money**. Konnect's Free plan caps you at 1 million requests / month
and 1 service connection, which is enough for any POC.

> Konnect is Kong's hosted control plane. You still run the **data plane**
> (the actual gateway proxy) wherever you want — locally, on EKS/GKE, on a
> VM. The Free tier hosts the control plane, dev portal, analytics, and one
> data-plane connection for you.

---

## 1. Sign up (5 min)

1. Go to <https://konghq.com/products/kong-konnect> and click **Start for free**.
2. Use a work email — Konnect creates an *organization* tied to the domain.
3. Pick a region close to you (US, EU, AU). Cannot be changed later for that org.
4. After verifying email you'll land in the Konnect dashboard.

## 2. Create a control plane (3 min)

A control plane is a logical grouping of routes/services/plugins.

1. **Gateway Manager → Control Planes → New Control Plane**.
2. Name: `poc-cp`. Cluster type: **Self-Managed Hybrid** (free).
3. Konnect generates a TLS cert + key — **download both**. You'll feed them to
   your local Kong data plane in step 3.

## 3. Connect a data plane (10 min)

The data plane is just Kong Gateway running in DP-only mode, pointed at
Konnect for config.

```bash
docker run -d --name kong-dp \
  -e "KONG_ROLE=data_plane" \
  -e "KONG_DATABASE=off" \
  -e "KONG_VITALS=off" \
  -e "KONG_CLUSTER_MTLS=pki" \
  -e "KONG_CLUSTER_CONTROL_PLANE=<your-cp-endpoint>:443" \
  -e "KONG_CLUSTER_SERVER_NAME=<your-cp-server-name>" \
  -e "KONG_CLUSTER_TELEMETRY_ENDPOINT=<your-telemetry-endpoint>:443" \
  -e "KONG_CLUSTER_TELEMETRY_SERVER_NAME=<your-telemetry-server-name>" \
  -e "KONG_CLUSTER_CERT=/etc/kong/tls/tls.crt" \
  -e "KONG_CLUSTER_CERT_KEY=/etc/kong/tls/tls.key" \
  -e "KONG_LUA_SSL_TRUSTED_CERTIFICATE=system" \
  -v $PWD/konnect-tls:/etc/kong/tls:ro \
  -p 8000:8000 -p 8443:8443 \
  kong/kong-gateway:3.7
```

Within ~30 seconds the data plane shows up in **Gateway Manager → Data Planes**.

## 4. Publish your first API (5 min)

1. **Service Catalog → New Service** → name `sample-api`, link to the same
   upstream as the OSS POC (`http://host.docker.internal:3000` if running locally).
2. Add a route (`/v1/products`, GET).
3. Attach plugins — Konnect's UI is a superset of the OSS plugin list:
   * `key-auth` on `/v1/orders`
   * `rate-limiting` 60/min on both routes
4. Smoke-test through the Konnect-managed data plane: `curl http://localhost:8000/v1/products`.

## 5. Turn on the Dev Portal (5 min)

1. **Dev Portal → Enable**. Konnect provisions a hosted portal at
   `https://<org>.portal.konghq.com` instantly — no infra to deploy.
2. Upload `config/openapi.yaml` (the same spec used by the OSS POC).
3. Customize: logo, primary color, Markdown homepage. Live preview alongside.
4. Click **Publish** — the catalog is now live.

## 6. Application registration (2 min)

This is the killer feature versus the OSS Redoc portal: **developers can
register their own apps and Konnect mints credentials automatically.**

1. As an external developer, sign up at the portal URL.
2. Create an "Application" → name it, pick the API.
3. Konnect issues an `apikey` (or OAuth client_id/secret if you switched the
   auth strategy) and configures the Kong consumer + credential behind the
   scenes — no manual `kong.yml` edits.
4. Hit `/v1/orders` with the new key — it works.

## 7. What you got for $0

| Capability                                  | OSS POC      | Konnect Free |
|---------------------------------------------|--------------|--------------|
| Gateway proxying (rate-limit, auth, etc.)   | ✅           | ✅           |
| Declarative config                          | ✅ (file)    | ✅ (UI + API)|
| Hosted control plane                        | —            | ✅           |
| Hosted dev portal w/ branding               | partial (Redoc) | ✅        |
| Self-service app registration               | —            | ✅           |
| Built-in analytics dashboards               | basic Prom   | ✅           |
| AI Gateway plugins (LLM proxy, prompt guard)| —            | ✅ (limited) |
| Multi-region, SSO, Audit log                | —            | Plus tier    |

## 8. When to upgrade

Bump from Free → Plus (~$105 / service / month + ~$34 per 1M requests) when:

* You exceed 1 service connection or ~1M requests/month.
* You need SSO or RBAC for portal admins.
* You want advanced policies (mTLS between consumer apps and gateway, GraphQL
  rate-limiting, advanced canary).

> Tip: Konnect Plus has a 30-day free trial — schedule it for the week you
> demo to leadership so they see the full feature set without committing budget.
