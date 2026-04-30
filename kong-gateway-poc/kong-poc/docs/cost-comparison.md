# Kong / Konnect cost analysis (deep version, April 2026)

> Konnect **is paid software** the moment you exceed the Free tier or need a
> dedicated cloud data plane. The "$0 forever" story only holds if you stay
> on Kong Gateway OSS or stay strictly inside the Konnect Free limits.
>
> All numbers below are list prices from public sources; volume discounts of
> 15–25 % on annual prepay are common via Vendr-style negotiations. Always
> confirm with Kong sales before signing anything.

---

## 1. How Kong charges money — the four levers

Kong's commercial pricing is **not** a flat per-seat or per-user model. It
has four independent levers, and your bill is the sum of all four:

| Lever                      | What it is                                      | Typical unit price (2026)        |
|----------------------------|-------------------------------------------------|----------------------------------|
| **Service Fee**            | Each "Gateway Service" (one upstream you proxy) | **~$105 / service / month**      |
| **Request Fee**            | API calls flowing through Kong                  | **~$34.25 / 1 M requests**       |
| **Dedicated Cloud DP Fee** | Each Kong-hosted data plane instance you use    | **~$720 / month / instance** (~$1.00/hr) |
| **Add-ons**                | Mesh zones, extra portals, advanced analytics   | Variable, contracted             |

Self-hosted data planes (you run Kong DP in your cluster) avoid lever #3
entirely. Levers #1 and #2 still apply on Konnect Plus.

---

## 2. The four plans

### A · Kong Gateway OSS — $0 forever

Apache 2.0 licensed binary you self-host. **Zero license cost. No request
fees. No service fees.** Your only spend is the infrastructure you run it
on (VMs / Kubernetes nodes / DB if you're not in DB-less mode).

What you give up vs. paid plans:

* No Konnect SaaS control plane, no centralized config UI.
* **No built-in developer portal** (the OSS Dev Portal was removed; bring
  your own — Redoc, Backstage, Apiable Community, etc.).
* No analytics dashboards (use Prometheus + Grafana yourself).
* No SSO / audit log / RBAC.
* No app-registration self-service (script it via Admin API).
* No support — community Discourse only.

This is the path the POC in this repo demonstrates.

### B · Konnect Free — $0/month, hard limits

| Resource             | Free tier ceiling                            |
|----------------------|----------------------------------------------|
| API requests / month | **1 million included**                       |
| Gateway services     | Limited (1 service connection in practice)   |
| Dev portal           | Hosted, basic branding only                  |
| SSO / audit log      | not included                                 |
| Multi-region DP mesh | not included                                 |
| Support              | Community                                    |

Once you exceed the request or service limits, the platform either rate-limits
or pushes you onto the paid Plus tier — overage on Free is **not** silently
billed; you have to opt in to Plus first.

Use case: POC, internal tool, tiny side-project. **Not production-safe**
for any meaningful API traffic.

### C · Konnect Plus — pay-as-you-go (this is where money starts)

No fixed monthly minimum, but you pay per the four levers above:

| Component           | Rate                                          |
|---------------------|-----------------------------------------------|
| Service fee         | **~$105 / Gateway Service / month**           |
| Request fee         | **~$34.25 / 1 M requests** (after free 1 M)   |
| Dedicated Cloud DP  | **~$720 / month / instance** (only if you pick it) |
| Self-hosted DP      | $0 (you provide the infra)                    |
| AI Gateway plugins  | included                                      |
| Dev Portal (full)   | included                                      |
| 30-day free trial   | yes, end-to-end                               |

Costbench reports Plus tops out at ~$500/month for typical small SaaS
deployments, but that's a marketing band — at scale the per-request
component dominates. See worked examples below.

### D · Konnect Enterprise — custom contracts

* **Mid-size deployments: $50,000 – $120,000 / year.**
* **Large enterprise deployments: $200,000 – $500,000+ / year.**
* Self-hosted Kong Gateway Enterprise (no Konnect SaaS): typically
  **$30 k–$50 k / yr small**, scaling to **mid-six figures** at very large
  scale. Pricing tied to instances / cores / support tier.
* Adds: SSO, audit log, RBAC, multi-region, dedicated CSM, 24×7 SLA,
  air-gap option, priority bug-fix track.
* Typically annual, paid via PO or AWS / Azure marketplace.

---

## 3. Worked examples

All numbers are list price; round to nearest dollar. Self-hosted DP unless
noted (saves ~$720/mo per dedicated instance).

### Example 1 — POC / very small team
*1 service, 500 k requests/month, self-hosted DP*

| Plan          | Monthly cost                       | Annual    |
|---------------|------------------------------------|-----------|
| Kong OSS      | $0 (license) + your infra          | $0 + infra|
| Konnect Free  | **$0** (under both limits)         | **$0**    |
| Konnect Plus  | 1 svc × $105 + 0.5 M × $34.25/M    | **$1,464**|

**Verdict:** Free is the right pick. No reason to start paying yet.

### Example 2 — Small production
*3 services, 5 M requests/month, self-hosted DP*

| Plan         | Math                                                      | Monthly | Annual |
|--------------|-----------------------------------------------------------|---------|--------|
| Kong OSS     | $0 + 2 DP nodes (~$80/mo cloud)                           | $80     | $960   |
| Konnect Free | Exceeds 1 M req limit — not viable                        | n/a     | n/a    |
| Konnect Plus | 3 × $105 + (5 − 1) × $34.25                              | $452    | **$5,425** |
| Plus + Dedicated Cloud (1 inst) | $452 + $720                            | $1,172  | $14,067 |

**Verdict:** OSS still cheapest if you can self-host. Plus self-hosted DP
adds ~$5 k/yr for the managed control plane and dev portal. Dedicated cloud
roughly triples that.

### Example 3 — Mid-size production
*10 services, 25 M requests/month, self-hosted DP, 1 portal, basic SSO*

| Plan         | Math                                                      | Monthly | Annual    |
|--------------|-----------------------------------------------------------|---------|-----------|
| Kong OSS     | DIY portal + SSO + audit (build cost) + 4 DP nodes (~$160)| $160    | ~$1,920 + ~$60 k engineering build |
| Konnect Plus | 10 × $105 + 24 × $34.25                                   | $1,872  | **$22,464**|
| Konnect Plus + 2 dedicated cloud GW | + $1,440                            | $3,312  | $39,744   |
| Konnect Enterprise (mid)            | custom                              | varies  | **$50 k – $120 k** |

**Verdict:** Plus self-hosted DP is the sweet spot. Enterprise pulls you in
when you need SSO + audit + RBAC.

### Example 4 — Large enterprise
*40 services, 200 M requests/month, multi-region, SSO, audit, 24×7 support*

| Plan                   | Annual                                  |
|------------------------|-----------------------------------------|
| Kong OSS               | $0 license + ~$300–500 k engineering build/run + portal/SSO/audit work — likely impractical |
| Konnect Plus alone     | 40 × $105 × 12 + 199 × $34.25 × 12 = **~$132 k** (no SSO/audit) |
| Konnect Enterprise     | **$200 k – $500 k+** (everything bundled, contractual support) |
| Self-hosted Enterprise | ~$150 k – $400 k (license + ops staff + your infra) |

**Verdict:** At this scale Enterprise is usually cheaper than building
SSO/audit/portal yourself. Negotiate hard — Vendr data shows 15–25 %
discounts on annual prepay are normal.

---

## 4. Hidden cost levers — what makes the bill grow

1. **Service inflation.** Each new upstream you front with Kong is another
   $105/mo on Plus. Group related routes under one service to keep the
   service count low.
2. **Chatty endpoints.** Every health-check, polling call, and analytics
   beacon is a billable request. Sample at the data plane or terminate them
   at a CDN.
3. **Multi-region.** Each region needs its own data planes; on Dedicated
   Cloud each one is ~$720/mo. Decide if multi-region active-active is
   really necessary.
4. **Dev-portal sprawl.** Extra portals beyond the first are add-on
   line-items.
5. **Mesh zones.** Konnect Mesh Manager (Kuma) zones bill separately.
6. **Logs & analytics retention.** Long retention windows are extra on
   Plus / Enterprise.
7. **Vendor lock-in.** Konnect-only features (advanced analytics, hosted
   portal CMS, AI Gateway analytics) are hard to migrate off later.

---

## 5. Three-year TCO sketch — illustrative, grounded numbers

Assumptions: 5 production services · 10 M req/mo · 2 self-hosted DP nodes ·
1 staging environment · 5 portal admins.

Yr-1 includes one-time engineering build; Yr-2/3 are steady-state.

| Line                        | OSS path (DIY portal + SSO) | Konnect Plus self-hosted DP | Konnect Enterprise |
|-----------------------------|-----------------------------|------------------------------|---------------------|
| License / SaaS — Yr 1       | $0                          | ~$11,000                     | ~$80,000            |
| License / SaaS — Yr 2       | $0                          | ~$11,000                     | ~$80,000            |
| License / SaaS — Yr 3       | $0                          | ~$11,000                     | ~$80,000            |
| Infra (DP nodes + tooling)  | $3,000/yr                   | $3,000/yr                    | $8,000/yr (CP+DP+DB)|
| Engineering — build (Yr 1)  | **~$60,000** (portal, SSO, audit) | ~$10,000 (config + branding) | ~$15,000 (cluster + integration) |
| Engineering — run (annual)  | ~$25,000                    | ~$8,000                      | ~$15,000            |
| Support cost (incidents)    | best-effort                 | included                     | included            |
| **3-yr total (rough)**      | **~$175,000**               | **~$67,000**                 | **~$321,000**       |

The OSS path is "free" in license but expensive in engineering once you
need SSO, audit, dev portal, multi-region, and on-call.
**Konnect Plus is usually the cheapest end-to-end path under ~50 services.**
Enterprise self-hosted becomes cheaper only at very large scale or when
air-gap / data-residency is mandatory.

---

## 6. Cost-control playbook

1. **Stay on OSS for non-prod.** Run dev/QA on Kong OSS; only put prod on
   Konnect.
2. **Consolidate "services."** Group related routes under one service to
   cut the service-fee line.
3. **Sample logs / metrics.** Analytics ingestion is part of the request
   fee.
4. **Use the 30-day Plus trial** for the dev-portal POC — start the trial
   only after the OSS gateway is solid.
5. **Negotiate annual prepay.** Vendr data shows 15–25 % discounts.
6. **Cap with rate-limit + auth.** Use the rate-limiting plugin to cap
   any external-facing endpoint that is billable upstream of Kong.
7. **Avoid Dedicated Cloud Gateway** unless you genuinely need it — that
   $720/mo/instance line is the most controllable big-ticket item.

---

## 7. Sources

* Kong public pricing — <https://konghq.com/pricing>
* Konnect docs · pricing & plans — <https://docs.konghq.com/konnect/account-management/>
* TrueFoundry — Kong Gateway 2026 pricing analysis — <https://www.truefoundry.com/blog/kong-gateway-pricing-architecture-an-analysis-for-ai-teams-2026-edition>
* Costbench — 3 plans Free–$500/mo — <https://costbench.com/software/api-management/kong/>
* API7 — 2025/2026 Kong pricing breakdown — <https://api7.ai/blog/kong-konnect-pricing>
* Kong Konnect Plus pay-as-you-go announcement — <https://konghq.com/blog/product-releases/kong-konnect-plus>
* Konnect Metering & Billing docs — <https://developer.konghq.com/metering-and-billing/>
* Kong Nation forum — Dedicated Cloud Gateway price detail — <https://discuss.konghq.com/t/kong-connect-dedicated-cloud-pricing-details/13199>
* Vendr / Capterra / G2 marketplace data
