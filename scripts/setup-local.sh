#!/usr/bin/env bash
# One-time setup of OpenShift Local for the platform-team view.
# Safe to re-run. Run as kubeadmin.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
use_local

REPO="${REPO:-https://github.com/tylercalvert/acme-claims.git}"

if [[ "$(oc whoami)" != "kubeadmin" ]]; then
  echo "Run as kubeadmin: oc login -u kubeadmin $LOCAL_SERVER" >&2
  exit 1
fi

echo "==> Project template: every new project gets quota and default limits"
oc apply -f k8s/project-template.yaml
if [[ "$(oc get project.config.openshift.io cluster -o jsonpath='{.spec.projectRequestTemplate.name}')" != "project-request" ]]; then
  oc patch project.config.openshift.io cluster --type=merge \
    -p '{"spec":{"projectRequestTemplate":{"name":"project-request"}}}'
  echo "    waiting for the API server to pick it up (a minute or two)..."
  sleep 20
  oc wait clusteroperator/openshift-apiserver --for=condition=Progressing=False --timeout=10m
fi

echo "==> Project $NS, requested by the developer user"
if ! oc get project "$NS" >/dev/null 2>&1; then
  oc new-project "$NS" --display-name="Acme Claims" --skip-config-write \
    --as=developer --as-group=system:authenticated --as-group=system:authenticated:oauth
fi
oc get resourcequota,limitrange -n "$NS"

echo "==> $APP: source build with the Red Hat Python builder"
if ! oc get deployment "$APP" -n "$NS" >/dev/null 2>&1; then
  oc new-app -n "$NS" "python:3.12-ubi9~$REPO" --name="$APP"
  oc expose service "$APP" -n "$NS"
fi
oc set probe deployment "$APP" -n "$NS" --readiness --liveness \
  --get-url=http://:8080/health --initial-delay-seconds=3
oc patch deployment "$APP" -n "$NS" -p '{"spec":{"progressDeadlineSeconds":60}}'

echo "==> Waiting for the first build and rollout"
until oc get build -n "$NS" -l buildconfig="$APP" -o name 2>/dev/null | grep -q .; do sleep 2; done
oc logs -f "bc/$APP" -n "$NS" || true
oc rollout status deployment "$APP" -n "$NS" --timeout=5m

echo
echo "App: http://$(oc get route "$APP" -n "$NS" -o jsonpath='{.spec.host}')"
