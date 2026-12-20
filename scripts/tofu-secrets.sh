#!/usr/bin/env bash
# Usage: APP_ENV=prod ./scripts/tofu-secrets.sh init|plan|apply [options]
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
: "${APP_ENV:?Set APP_ENV to prod or dev}"
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
secrets="${SECRETS_FILE:-secrets.tfvars.enc}"
for file in terraform.tfstate terraform.tfstate.*backup .env.local secrets.tfvars; do
  if [[ -f "$file" && ! -L "$file" ]]; then chmod 600 "$file"; fi
done
if [[ -e .secrets.auto.tfvars || -L .secrets.auto.tfvars ]]; then
  echo 'Unexpected .secrets.auto.tfvars would be loaded automatically. Inspect and move it first.' >&2
  exit 1
fi

case "${1:-}" in
  plan|apply|destroy|refresh|import|console) command_name=$1; shift ;;
  *) exec scripts/tofu-backend.sh "$@" ;;
esac
# A saved plan already contains its inputs. Never supply -var-file to it.
if [[ "$command_name" == apply && $# -gt 0 && -f "${!#}" && "${!#}" != -* ]]; then
  case "${*}" in
    *"-var-file "*|*"-state "*|*"-backup "*) ;;
    *) exec scripts/tofu-backend.sh apply "$@" ;;
  esac
fi
[[ -r "$secrets" ]] || { echo "Missing secrets file: $secrets" >&2; exit 1; }
work=$(mktemp -d "${TMPDIR:-/tmp}/ffe-tofu.XXXXXXXX")
trap 'rm -f "$work/vars.tfvars"; rmdir "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
sops -d "$secrets" > "$work/vars.tfvars"
scripts/tofu-backend.sh "$command_name" -var-file="$work/vars.tfvars" "$@"
