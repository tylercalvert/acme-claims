#!/usr/bin/env bash
# Create (or re-run) the claims-backup app in the Sandbox: the same resources
# Import from Git creates (image stream, deployment with an image trigger,
# service, route and a copy of the Python pipeline template), plus one run.
# It's the "here's a run I did earlier" fallback if a live run hangs.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
use_sandbox

APP=claims-backup
REPO="${REPO:-https://github.com/tylercalvert/acme-claims.git}"
REVISION="${1:-main}"
IMAGE="image-registry.openshift-image-registry.svc:5000/$NS/$APP"
LABELS="app=$APP,app.kubernetes.io/instance=$APP,app.kubernetes.io/part-of=$APP,app.openshift.io/runtime=python"

if ! oc get deployment "$APP" -n "$NS" >/dev/null 2>&1; then
  oc create imagestream "$APP" -n "$NS"
  oc create deployment "$APP" -n "$NS" --image="$IMAGE:latest" --port=8080
  oc set triggers deployment "$APP" -n "$NS" --from-image="$APP:latest" --containers="$APP"
  oc expose deployment "$APP" -n "$NS" --port=8080
  oc expose service "$APP" -n "$NS"
  oc label deployment,service,route,imagestream "$APP" -n "$NS" $(tr , ' ' <<<"$LABELS") --overwrite
  oc set probe deployment "$APP" -n "$NS" --readiness --liveness \
    --get-url=http://:8080/health --initial-delay-seconds=3
  oc patch deployment "$APP" -n "$NS" -p '{"spec":{"progressDeadlineSeconds":60}}'

  oc get pipelines.tekton.dev s2i-python-deployment -n openshift -o json \
    | jq --arg app "$APP" --arg repo "$REPO" --arg image "$IMAGE" '{
        apiVersion, kind,
        metadata: {name: $app, labels: {"app.kubernetes.io/instance": $app, "pipeline.openshift.io/runtime": "python", "pipeline.openshift.io/type": "kubernetes"}},
        spec: (.spec | .params |= map(
          if .name == "APP_NAME" then .default = $app
          elif .name == "GIT_REPO" then .default = $repo
          elif .name == "GIT_REVISION" then .default = "main"
          elif .name == "IMAGE_NAME" then .default = $image
          elif .name == "VERSION" then .default = "3.12-ubi9"
          else . end))
      }' \
    | oc apply -n "$NS" -f -
fi

oc create -n "$NS" -f - <<YAML
apiVersion: tekton.dev/v1
kind: PipelineRun
metadata:
  generateName: $APP-
  labels:
    tekton.dev/pipeline: $APP
spec:
  pipelineRef:
    name: $APP
  params:
  - name: GIT_REVISION
    value: $REVISION
  workspaces:
  - name: workspace
    volumeClaimTemplate:
      spec:
        accessModes: [ReadWriteOnce]
        resources:
          requests:
            storage: 1Gi
YAML
echo "Started. Watch: oc get pipelineruns.tekton.dev -n $NS -l tekton.dev/pipeline=$APP -w"
