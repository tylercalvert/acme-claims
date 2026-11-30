#!/usr/bin/env bash
# Put OpenShift Local back to its pre-demo state: remove the nginx test
# deployments and the extra project, and make sure the app is healthy.
# Pass --rebuild to rebuild the app from main (v1).
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
use_local

oc delete -n "$NS" -f k8s/nginx-root.yaml -f k8s/nginx-unprivileged.yaml --ignore-not-found
oc delete projects.project.openshift.io claims-feature-x --ignore-not-found

if [[ "${1:-}" == "--rebuild" ]]; then
  oc start-build "$APP" -n "$NS" --commit=main --follow
  sleep 2
fi
oc rollout status deployment "$APP" -n "$NS" --timeout=3m
curl -s "http://$(oc get route "$APP" -n "$NS" -o jsonpath='{.spec.host}')/health"; echo
