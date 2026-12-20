#!/usr/bin/env bash
# Chart 1.24.43 always generates node-modules-n8n-0 for a StatefulSet.
# Keep the existing standalone PVC and reject unexpected chart changes.
set -euo pipefail
umask 077
work=$(mktemp -d)
trap 'rm -f "$work/release.yaml" "$work/kustomization.yaml" "$work/result.yaml"; rmdir "$work"' EXIT
cat > "$work/release.yaml"
cat > "$work/kustomization.yaml" <<'YAML'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - release.yaml
patches:
  - target:
      group: apps
      version: v1
      kind: StatefulSet
      name: ^n8n$
    patch: |-
      - op: test
        path: /spec/replicas
        value: 1
      - op: test
        path: /spec/volumeClaimTemplates/0/metadata/name
        value: node-modules
      - op: remove
        path: /spec/volumeClaimTemplates/0
      - op: add
        path: /spec/template/spec/volumes/-
        value:
          name: node-modules
          persistentVolumeClaim:
            claimName: n8n-main-persistence
YAML
kubectl kustomize "$work" > "$work/result.yaml"
if ! grep -Eq '^ +claimName: n8n-main-persistence$' "$work/result.yaml" ||
   ! grep -q '^kind: StatefulSet$' "$work/result.yaml"; then
  echo 'Missing n8n StatefulSet or existing claim. Check the chart before upgrading.' >&2
  exit 1
fi
cat "$work/result.yaml"
