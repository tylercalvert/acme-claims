#!/usr/bin/env bash
# Run once right after Import from Git in the Sandbox, while the first build runs.
# - Health checks on /health, so traffic only goes to pods that are ready.
# - A 60-second rollout deadline instead of 10 minutes, so a broken release
#   fails the pipeline quickly instead of hanging in the deploy step.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
use_sandbox

oc set probe deployment "$APP" -n "$NS" --readiness --liveness \
  --get-url=http://:8080/health --initial-delay-seconds=3
oc patch deployment "$APP" -n "$NS" -p '{"spec":{"progressDeadlineSeconds":60}}'
echo "Done: probes on /health, progressDeadlineSeconds=60 for $APP in $NS"
