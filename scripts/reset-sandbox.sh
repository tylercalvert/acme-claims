#!/usr/bin/env bash
# Delete the live-demo app from the Sandbox so Import from Git can be done
# again from scratch. Leaves the claims-backup app and its runs alone.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
use_sandbox

if [[ "$APP" == "claims-backup" ]]; then
  echo "Refusing to delete the backup app." >&2
  exit 1
fi

echo "Deleting $APP from $NS on $(oc whoami --show-server)"
oc delete pipelineruns.tekton.dev -n "$NS" -l tekton.dev/pipeline="$APP" --ignore-not-found
oc delete pipelines.tekton.dev "$APP" -n "$NS" --ignore-not-found
oc delete all -n "$NS" -l app="$APP" --ignore-not-found 2> >(grep -v deprecated >&2)
oc delete imagestream "$APP" -n "$NS" --ignore-not-found
echo "Left over (should be empty):"
oc get deployment,service,route,imagestream,pipelines.tekton.dev -n "$NS" -o name | grep "/$APP\$" || true
