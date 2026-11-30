# Shared helpers, sourced by the other scripts. Each script pins itself to
# one cluster and refuses to run against the wrong one.

LOCAL_SERVER="https://api.crc.testing:6443"
SANDBOX_KUBECONFIG="${SANDBOX_KUBECONFIG:-$HOME/.kube/sandbox.kubeconfig}"
APP="${APP:-acme-claims}"

command -v oc >/dev/null || eval "$(crc oc-env)"

# OpenShift Local: default kubeconfig, project acme-claims.
use_local() {
  export KUBECONFIG="${LOCAL_KUBECONFIG:-$HOME/.kube/config}"
  local server
  server=$(oc whoami --show-server 2>/dev/null || true)
  if [[ "$server" != "$LOCAL_SERVER" ]] || ! oc whoami >/dev/null 2>&1; then
    echo "Not logged in to OpenShift Local (server: ${server:-none})." >&2
    echo "Run: oc login -u kubeadmin $LOCAL_SERVER" >&2
    exit 1
  fi
  NS="acme-claims"
}

# Developer Sandbox: its own kubeconfig, the user's one project.
use_sandbox() {
  export KUBECONFIG="$SANDBOX_KUBECONFIG"
  local server
  server=$(oc whoami --show-server 2>/dev/null || true)
  if [[ "$server" != *openshiftapps.com* ]] || ! oc whoami >/dev/null 2>&1; then
    echo "Not logged in to the Developer Sandbox (server: ${server:-none})." >&2
    echo "Copy the login command from the Sandbox console, then run:" >&2
    echo "  KUBECONFIG=$SANDBOX_KUBECONFIG oc login --token=... --server=..." >&2
    exit 1
  fi
  NS=$(oc project -q)
}

# Production-style settings for an app deployment: health checks on /health,
# two replicas, and a short pause before a pod stops so the router takes it
# out of rotation first (no dropped requests during a rollout).
tune_deployment() {
  local app=$1
  oc set probe deployment "$app" -n "$NS" --readiness --liveness \
    --get-url=http://:8080/health --initial-delay-seconds=3
  oc patch deployment "$app" -n "$NS" -p \
    "{\"spec\":{\"template\":{\"spec\":{\"containers\":[{\"name\":\"$app\",\"lifecycle\":{\"preStop\":{\"sleep\":{\"seconds\":5}}}}]}}}}"
  oc scale deployment "$app" -n "$NS" --replicas=2
}

# Pick the cluster from the first argument: local or sandbox.
use_target() {
  case "${1:-}" in
    local) use_local ;;
    sandbox) use_sandbox ;;
    *) echo "First argument must be 'local' or 'sandbox'." >&2; exit 1 ;;
  esac
}
