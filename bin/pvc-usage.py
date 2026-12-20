#!/usr/bin/env python3
"""Read-only inventory of PVC capacity, including claims with no live measurements."""
import argparse
import json
import subprocess
import sys
from urllib.parse import quote

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--kubeconfig", default=".kube/config")
parser.add_argument("--prometheus-service", default="kube-prometheus-stack-prometheus")
args = parser.parse_args()


def get(*params):
    cmd = ["kubectl", "--kubeconfig", args.kubeconfig, "--request-timeout=20s", "get", *params]
    try:
        return json.loads(subprocess.check_output(cmd, timeout=30))
    except (subprocess.SubprocessError, ValueError, OSError) as exc:
        sys.exit(f"Cannot query Kubernetes: {exc}")


def measurements():
    query = ('{__name__=~"kubelet_volume_stats_(available|capacity)_bytes",'
             'job="kubelet",metrics_path="/metrics"}')
    url = ("/api/v1/namespaces/monitoring/services/http:"
           + args.prometheus_service + ":9090/proxy/api/v1/query?query=" + quote(query))
    result = get("--raw", url)
    if result.get("status") != "success":
        sys.exit("Prometheus query failed")
    by_node = {}
    for sample in result["data"]["result"]:
        m = sample["metric"]
        key = (m["namespace"], m["persistentvolumeclaim"], m["instance"])
        by_node.setdefault(key, {})[m["__name__"]] = float(sample["value"][1])
    usage = {}
    for (ns, pvc, _), values in by_node.items():
        free = values.get("kubelet_volume_stats_available_bytes")
        size = values.get("kubelet_volume_stats_capacity_bytes", 0)
        if free is not None and size > 0 and 0 <= free <= size:
            row = (1 - free / size, free, size)
            usage[ns, pvc] = max(row, usage.get((ns, pvc), row))
    return usage


claims = get("pvc", "-A", "-o", "json")["items"]
pods = get("pods", "-A", "--field-selector=status.phase=Running", "-o", "json")["items"]
mounted = {(p["metadata"]["namespace"], v["persistentVolumeClaim"]["claimName"])
           for p in pods for v in p["spec"].get("volumes", []) if "persistentVolumeClaim" in v}
usage = measurements()
rows = []
exit_code = 0
for claim in claims:
    key = (claim["metadata"]["namespace"], claim["metadata"]["name"])
    name = "/".join(key)
    if key not in mounted:
        state = "IDLE" if claim.get("status", {}).get("phase") == "Bound" else "UNBOUND"
        rows.append((-1, f"{state:10} {'-':>6} {'-':>10} {'-':>10}  {name}"))
        if state == "UNBOUND":
            exit_code = 2
    elif key not in usage:
        rows.append((2, f"{'NO DATA':10} {'-':>6} {'-':>10} {'-':>10}  {name}"))
        exit_code = 2
    else:
        ratio, free, size = usage[key]
        level = 2 if ratio > 0.90 else 1 if ratio > 0.80 else 0
        state = ["OK", "WARNING", "CRITICAL"][level]
        exit_code = max(exit_code, level)
        rows.append((ratio, f"{state:10} {ratio:6.1%} {free/2**30:10.2f} {size/2**30:10.2f}  {name}"))

print("STATUS       FULL   FREE GiB   SIZE GiB  NAMESPACE/PVC")
for _, line in sorted(rows, reverse=True):
    print(line)
sys.exit(exit_code)
