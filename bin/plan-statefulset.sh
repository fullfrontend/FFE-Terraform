#!/usr/bin/env bash
# Produce one plan only. Never scales, deletes, applies or prints secret values.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
case "${1:-}" in
  staging) module='module.grangesdutilleul_stage[0]'; ns=grangesdutilleul-stage; app=wordpress ;;
  vince) module=module.analytics; ns=analytics; app=vince ;;
  wordpress) module=module.wordpress; ns=ffe-website; app=wordpress ;;
  twenty) module='module.twenty[0]'; ns=twenty; app=twenty ;;
  opencloud) module='module.opencloud[0]'; ns=opencloud; app=opencloud ;;
  n8n) module='module.n8n[0]'; ns=n8n; app=n8n ;;
  *) echo "Usage: $0 staging|vince|wordpress|twenty|opencloud|n8n [--save]" >&2; exit 2 ;;
esac
[[ $# == 1 || ( $# == 2 && $2 == --save ) ]] || exit 2
kube=(kubectl --kubeconfig .kube/config -n "$ns" --request-timeout=20s)
echo "Context: $("${kube[@]}" config current-context), $ns/$app"
deployment=$("${kube[@]}" get deployment "$app" -o json)
claims=$(jq -ce '[.spec.template.spec.volumes[]?.persistentVolumeClaim.claimName // empty] | select(length>0)' <<<"$deployment")
for pvc in $(jq -r '.[]' <<<"$claims"); do
  "${kube[@]}" get pvc "$pvc" -o json | jq -er 'select(.status.phase=="Bound") | [.metadata.name,.metadata.uid,.spec.volumeName] | @tsv'
done
if [[ ${2:-} == --save ]]; then
  jq -e '.spec.replicas==0 and (.status.replicas // 0)==0' <<<"$deployment" >/dev/null ||
    { echo "Scale $ns/$app to zero and wait for termination first." >&2; exit 1; }
  "${kube[@]}" get pods -o json | jq -e --argjson claims "$claims" '
    [.items[] | select(.status.phase!="Succeeded" and .status.phase!="Failed")
     | .spec.volumes[]?.persistentVolumeClaim.claimName // empty
     | select(. as $name | $claims | index($name))] | length == 0' >/dev/null ||
    { echo "An active or terminating pod still references the PVC." >&2; exit 1; }
fi
work=$(mktemp -d)
trap 'rm -f "$work/vars.tfvars" "$work/plan" "$work/plan.log"; rmdir "$work"' EXIT
sops -d secrets.tfvars.enc > "$work/vars.tfvars"
if ! APP_ENV=prod scripts/tofu-backend.sh plan -input=false -no-color -var-file="$work/vars.tfvars" \
    -target="$module" -out="$work/plan" > "$work/plan.log" 2>&1; then
  grep '^Error:' "$work/plan.log" >&2 || true
  exit 1
fi
# Fail closed on any unexpected action (including a PVC or namespace change).
APP_ENV=prod scripts/tofu-backend.sh show -json "$work/plan" | jq -e --arg m "$module" --arg app "$app" --argjson claims "$claims" '
  [.resource_changes[] | select(.mode=="managed" and .change.actions!=["no-op"])] as $c |
  ($c[] | [.address, (.change.actions|join(","))] | @tsv),
  ([$c[] | select(
     (.address=="module.cert_manager_issuer.null_resource.letsencrypt_prod[0]" and .change.actions==["delete","create"]) or
     ((.address=="module.k8s-config.kubernetes_job.mariadb_init[0]" or
       .address=="module.k8s-config.kubernetes_job.postgres_init[0]") and .change.actions==["create"])
   ) | .address] as $deps |
   [$c[] | select(.address as $a | $deps | index($a) | not)] as $apps |
   if $app=="n8n" then
     ($apps|length)==1 and $apps[0].address==($m+".helm_release.n8n") and
     $apps[0].change.actions==["update"] and $claims==["n8n-main-persistence"]
   else
     ($apps|length)==3 and
     any($apps[]; .address==($m+".kubernetes_deployment."+$app) and .change.actions==["delete"]) and
     any($apps[]; .address==($m+".kubernetes_service_v1."+$app+"_headless") and .change.actions==["create"]) and
     any($apps[]; .address==($m+".kubernetes_stateful_set_v1."+$app) and .change.actions==["create"] and
       (.change.after.spec[0] | (.replicas|tonumber)==1 and
        ([.template[0].spec[0].volume[]?.persistent_volume_claim[]?.claim_name] | sort)==($claims|sort)))
   end) | if type=="boolean" then (if . then "Plan OK" else error("Unexpected changes, review the plan") end) else . end' -r
if [[ ${2:-} == --save ]]; then
  out=$(mktemp "${TMPDIR:-/tmp}/ffe-$1.XXXXXX")
  cp "$work/plan" "$out"
  printf 'Private plan: %s\n' "$out"
fi
