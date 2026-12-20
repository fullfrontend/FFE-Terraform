#!/usr/bin/env bash
set -euo pipefail

# Usage: bin/refresh-kubeconfig.sh [cluster-id-or-name] [kubeconfig-path]
# Set DOCTL_CONTEXT to select a saved doctl authentication context.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
KUBECONFIG_PATH="${2:-${KUBECONFIG:-$REPO_ROOT/.kube/config}}"
CLUSTER="${1:-}"

for command_name in doctl kubectl; do
  if ! command -v "$command_name" >/dev/null 2>&1; then
    echo "Missing required command: $command_name" >&2
    exit 1
  fi
done

if [[ "$KUBECONFIG_PATH" == *:* ]]; then
  echo "Pass a single kubeconfig path as the second argument." >&2
  exit 1
fi

run_doctl() {
  if [[ -n "${DOCTL_CONTEXT:-}" ]]; then
    doctl --context "$DOCTL_CONTEXT" "$@"
  else
    doctl "$@"
  fi
}

if ! run_doctl account get >/dev/null; then
  echo "DigitalOcean authentication or network access failed. Check doctl auth list and doctl account get; reconnect with doctl auth login if needed." >&2
  exit 1
fi

if [[ -z "$CLUSTER" && -f "$KUBECONFIG_PATH" ]]; then
  # DOKS endpoints contain the stable cluster UUID even when the name has a suffix.
  endpoint="$(kubectl --kubeconfig "$KUBECONFIG_PATH" config view --minify -o 'jsonpath={.clusters[0].cluster.server}' 2>/dev/null || true)"
  endpoint_pattern='^https://([[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12})\.k8s\.ondigitalocean\.com(:[0-9]+)?/?$'
  if [[ "$endpoint" =~ $endpoint_pattern ]]; then
    CLUSTER="${BASH_REMATCH[1]}"
  fi
fi

if [[ -z "$CLUSTER" ]]; then
  cluster_ids="$(run_doctl kubernetes cluster list --format ID --no-header)"
  if [[ -z "$cluster_ids" || "$cluster_ids" == *$'\n'* ]]; then
    echo "Cannot select a unique cluster. Pass its exact ID or name as the first argument." >&2
    run_doctl kubernetes cluster list --format ID,Name >&2
    exit 1
  fi
  CLUSTER="$cluster_ids"
fi

mkdir -p "$(dirname "$KUBECONFIG_PATH")"
umask 077
temporary_config="$(mktemp "$(dirname "$KUBECONFIG_PATH")/.kubeconfig.XXXXXX")"
trap 'rm -f "$temporary_config"' EXIT
if [[ -f "$KUBECONFIG_PATH" ]]; then
  cp "$KUBECONFIG_PATH" "$temporary_config"
fi

echo "Refreshing kubeconfig for $CLUSTER"
KUBECONFIG="$temporary_config" run_doctl kubernetes cluster kubeconfig save "$CLUSTER" --set-current-context
kubectl --kubeconfig "$temporary_config" config current-context >/dev/null
chmod 600 "$temporary_config"
mv -f "$temporary_config" "$KUBECONFIG_PATH"
echo "Saved $KUBECONFIG_PATH"
