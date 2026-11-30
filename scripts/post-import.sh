#!/usr/bin/env bash
# Run right after Import from Git in the Sandbox; it can start while the
# first pipeline run is still building.
# - Health checks on /health, two replicas, and a graceful stop (see
#   tune_deployment in env.sh), so releases don't drop requests.
# - A 60-second rollout deadline instead of 10 minutes, so a broken release
#   fails the pipeline quickly instead of hanging in the deploy step. It's set
#   after the first rollout, which has to wait for the first build.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
use_sandbox

tune_deployment "$APP"
echo "Deployment tuned. Waiting for the first rollout..."
until [[ "$(oc get deployment "$APP" -n "$NS" -o jsonpath='{.status.availableReplicas}')" -ge 1 ]] 2>/dev/null; do sleep 5; done
oc rollout status deployment "$APP" -n "$NS" --timeout=10m
oc patch deployment "$APP" -n "$NS" -p '{"spec":{"progressDeadlineSeconds":60}}'
echo "Done: $APP in $NS is tuned, with progressDeadlineSeconds=60"
