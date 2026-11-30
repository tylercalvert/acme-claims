#!/usr/bin/env bash
# Roll back to the previous build: point the app's :latest image tag at the
# image before it. The deployment's image trigger rolls it out in seconds.
# Usage: scripts/rollback.sh local|sandbox
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
use_target "${1:-}"

current=$(oc get imagestream "$APP" -n "$NS" -o jsonpath='{.status.tags[?(@.tag=="latest")].items[0].image}')
previous=$(oc get imagestream "$APP" -n "$NS" -o jsonpath='{.status.tags[?(@.tag=="latest")].items[1].image}')
if [[ -z "$previous" ]]; then
  echo "No previous image to roll back to." >&2
  exit 1
fi

echo "Rolling $APP back: ${current:7:12} -> ${previous:7:12}"
oc tag "$APP@$previous" "$APP:latest" -n "$NS"
sleep 2
oc rollout status deployment "$APP" -n "$NS" --timeout=2m
