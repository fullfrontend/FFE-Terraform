#!/usr/bin/env bash
set -euo pipefail
umask 077
export TF_VAR_app_env="${APP_ENV:?Set APP_ENV to prod or dev}"
case "$APP_ENV" in prod|dev) ;; *) echo "Invalid APP_ENV" >&2; exit 1 ;; esac
metadata="${TF_DATA_DIR:-.terraform}/terraform.tfstate"
if [[ -f "$metadata" ]]; then
  key=$(jq -er '.backend.config.key' "$metadata")
  if [[ "$key" != "$APP_ENV/terraform.tfstate" ]]; then
    echo "Backend mismatch. Use a separate checkout per environment." >&2
    exit 1
  fi
fi
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
backend=$(sops decrypt backend.enc.json)
AWS_ACCESS_KEY_ID=$(jq -er .access_key <<<"$backend")
AWS_SECRET_ACCESS_KEY=$(jq -er .secret_key <<<"$backend")
TF_VAR_state_passphrase=$(jq -er .passphrase <<<"$backend")
unset backend AWS_SESSION_TOKEN AWS_PROFILE
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY TF_VAR_state_passphrase
exec tofu "$@"
