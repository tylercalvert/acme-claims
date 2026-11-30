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
  # The API server restarts to pick this up, and on CRC's single node the
  # OpenShift APIs (projects, builds, routes) are down for a few minutes.
  echo "    waiting for the API server to restart with it (a few minutes on CRC)..."
  oc wait clusteroperator/openshift-apiserver --for=condition=Progressing=True --timeout=3m || true
  oc wait clusteroperator/openshift-apiserver --for=condition=Progressing=False --timeout=10m
  oc wait clusteroperator/openshift-apiserver --for=condition=Available=True --timeout=10m
  until oc api-resources --api-group=build.openshift.io 2>/dev/null | grep -q builds; do sleep 3; done
fi

echo "==> Project $NS, requested by the developer user"
if ! oc get projects.project.openshift.io "$NS" >/dev/null 2>&1; then
  oc new-project "$NS" --display-name="Acme Claims" --skip-config-write \
    --as=developer --as-group=system:authenticated --as-group=system:authenticated:oauth
fi
if ! oc get resourcequota team-quota -n "$NS" >/dev/null 2>&1; then
  echo "Project $NS has no team-quota: it was created before the template was active." >&2
  echo "Delete it (oc delete project $NS), wait for it to go away, and re-run." >&2
  exit 1
fi
oc get resourcequota,limitrange -n "$NS"

echo "==> $APP: source build with the Red Hat Python builder"
if ! oc get deployment "$APP" -n "$NS" >/dev/null 2>&1; then
  oc new-app -n "$NS" "python:3.12-ubi9~$REPO" --name="$APP"
  oc expose service "$APP" -n "$NS"
fi
oc set probe deployment "$APP" -n "$NS" --readiness --liveness \
  --get-url=http://:8080/health --initial-delay-seconds=3

echo "==> Waiting for the first build and rollout"
oc wait "builds.build.openshift.io/$APP-1" -n "$NS" --for=jsonpath='{.status.phase}'=Complete --timeout=10m
oc rollout status deployment "$APP" -n "$NS" --timeout=5m
# A short rollout deadline makes a broken release fail fast. Set it after the
# first rollout, which has to wait for the first build.
oc patch deployment "$APP" -n "$NS" -p '{"spec":{"progressDeadlineSeconds":60}}'

echo
echo "App: http://$(oc get route "$APP" -n "$NS" -o jsonpath='{.spec.host}')"
