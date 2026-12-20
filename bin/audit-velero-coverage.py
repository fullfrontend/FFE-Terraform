#!/usr/bin/env python3
"""Compare current PVC mounts with completed Velero filesystem backups (read only)."""
import argparse
import json
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--kubeconfig", default=".kube/config")
parser.add_argument("--velero-namespace", default="infra")
parser.add_argument("--max-age-hours", type=float, default=48)
args = parser.parse_args()

from datetime import datetime, timezone


def fetch(resource, namespace=None):
    command = ["kubectl", "--kubeconfig", args.kubeconfig, "--request-timeout=20s",
               "get", resource, "-o", "json"]
    command += ["-n", namespace] if namespace else ["-A"]
    try:
        return json.loads(subprocess.check_output(command, text=True, timeout=30))["items"]
    except (subprocess.SubprocessError, ValueError, KeyError) as error:
        sys.exit(f"Cannot read {resource}: {error}")


claims = fetch("persistentvolumeclaims")
pods = fetch("pods")
backups = fetch("backups.velero.io", args.velero_namespace)
volume_backups = fetch("podvolumebackups.velero.io", args.velero_namespace)
locations = fetch("backupstoragelocations.velero.io", args.velero_namespace)
completed = {b["metadata"]["name"] for b in backups
             if b.get("status", {}).get("phase") == "Completed"}
now = datetime.now(timezone.utc)
mounts = {}
for pod in pods:
    meta = pod["metadata"]
    for volume in pod.get("spec", {}).get("volumes", []):
        claim = volume.get("persistentVolumeClaim", {}).get("claimName")
        if claim:
            mounts[(meta["namespace"], meta["name"], meta["uid"], volume["name"])] = (meta["namespace"], claim)

latest = {}
for backup in volume_backups:
    spec, status = backup.get("spec", {}), backup.get("status", {})
    label = backup.get("metadata", {}).get("labels", {}).get("velero.io/backup-name")
    if status.get("phase") != "Completed" or label not in completed:
        continue
    pod = spec.get("pod", {})
    claim = mounts.get((pod.get("namespace"), pod.get("name"), pod.get("uid"), spec.get("volume")))
    stamp = status.get("completionTimestamp")
    if not claim or not stamp:
        continue
    try:
        date = datetime.fromisoformat(stamp.replace("Z", "+00:00"))
    except ValueError:
        continue
    if claim not in latest or date > latest[claim][0]:
        latest[claim] = (date, label)

print("Backup storage locations:")
for location in locations:
    print(f"  {location['metadata']['name']}: {location.get('status', {}).get('phase', 'Unknown')}")
print("\nPVCs (completed filesystem backups matched to current pod UIDs):")
gaps = 0
for pvc in sorted(claims, key=lambda x: (x["metadata"]["namespace"], x["metadata"]["name"])):
    key = (pvc["metadata"]["namespace"], pvc["metadata"]["name"])
    result = latest.get(key)
    if result:
        date, name = result
        age = (now - date).total_seconds() / 3600
        state = "OK" if 0 <= age <= args.max_age_hours else "STALE"
        detail = f"{date.isoformat()} {name}"
    else:
        state, detail = "UNVERIFIED", "no matching completed filesystem backup"
    if state != "OK":
        gaps += 1
    print(f"{state:10} {key[0]}/{key[1]}  {detail}")
print(f"\n{len(claims)} PVCs, {gaps} requiring review. Snapshots and database dumps require separate verification.")
sys.exit(1 if gaps or not locations or any(
    x.get("status", {}).get("phase") != "Available" for x in locations) else 0)
