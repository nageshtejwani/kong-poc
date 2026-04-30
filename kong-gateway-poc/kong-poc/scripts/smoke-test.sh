#!/usr/bin/env bash
# ---------------------------------------------------------------
#  smoke-test.sh
#  Exercises the Kong POC end-to-end:
#    1. unauthenticated public call            -> 200
#    2. authenticated private call without key -> 401
#    3. authenticated private call with key    -> 200
#    4. burst the public endpoint              -> eventually 429
#    5. confirm Prometheus metrics endpoint    -> 200
# ---------------------------------------------------------------
set -e
KONG=${KONG:-http://localhost:8000}
ADMIN=${ADMIN:-http://localhost:8001}
KEY=${KEY:-demo-key-please-rotate-me}

ok()   { printf "\033[32m✔\033[0m %s\n" "$*"; }
fail() { printf "\033[31m✘\033[0m %s\n" "$*"; exit 1; }

echo "── 1. public products"
curl -fsS "$KONG/v1/products" >/dev/null && ok "GET /v1/products = 200"

echo "── 2. private orders without key (expect 401)"
code=$(curl -s -o /dev/null -w '%{http_code}' "$KONG/v1/orders")
[[ "$code" == "401" ]] && ok "no-key = 401" || fail "expected 401, got $code"

echo "── 3. private orders with key"
curl -fsS -H "apikey: $KEY" "$KONG/v1/orders" >/dev/null && ok "key = 200"

echo "── 4. trigger rate-limit on public route"
hit429=0
for i in $(seq 1 60); do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$KONG/v1/products")
  if [[ "$code" == "429" ]]; then hit429=1; break; fi
done
[[ $hit429 -eq 1 ]] && ok "rate-limit fired (429)" || fail "no 429 within 60 calls"

echo "── 5. prometheus metrics"
curl -fsS "$ADMIN/metrics" | head -n 5
ok "metrics reachable on $ADMIN/metrics"

echo
echo "All checks passed."
