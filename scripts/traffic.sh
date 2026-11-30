#!/usr/bin/env bash
# Hit the app twice a second and print which version and pod answered.
# Usage: scripts/traffic.sh local|sandbox
set -uo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
use_target "${1:-}"

host=$(oc get route "$APP" -n "$NS" -o jsonpath='{.spec.host}')
scheme=http
[[ -n "$(oc get route "$APP" -n "$NS" -o jsonpath='{.spec.tls.termination}')" ]] && scheme=https
url="$scheme://$host/health"
echo "Watching $url (Ctrl-C to stop)"

while true; do
  out=$(curl -s -m 2 -w ' %{http_code}' "$url")
  code=${out##* }
  if [[ "$code" == "200" ]]; then
    printf '%s  %s  %s\n' "$(date +%T)" "$(jq -r .version <<<"${out% *}")" "$(jq -r .pod <<<"${out% *}")"
  else
    printf '%s  ERROR %s\n' "$(date +%T)" "$code"
  fi
  sleep 0.5
done
