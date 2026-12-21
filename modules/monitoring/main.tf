locals {
  grafana_secret_name = var.enable_kube_prometheus_stack ? kubernetes_secret.grafana_admin[0].metadata[0].name : ""
  is_traefik          = lower(var.ingress_class_name) == "traefik"
}

resource "helm_release" "kube_prometheus_stack" {
  count            = var.enable_kube_prometheus_stack ? 1 : 0
  name             = "kube-prometheus-stack"
  namespace        = kubernetes_namespace.monitoring.metadata[0].name
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "93.2.2"
  cleanup_on_fail  = true
  atomic           = true
  timeout          = 900
  create_namespace = false

  values = [yamlencode({
    additionalPrometheusRulesMap = merge({
      pvc-capacity = yamldecode(file("${path.module}/pvc-rules.yaml"))
      }, local.watch_velero ? {
      velero-health = yamldecode(file("${path.module}/velero-rules.yaml"))
      velero-schedules = {
        groups = [{
          name = "ffe.velero.schedules"
          rules = [for schedule in var.backup_schedules : {
            alert       = "VeleroScheduleMissing"
            expr        = "absent(velero_backup_last_successful_timestamp{namespace=\"infra\",schedule=\"${schedule}\"}) and on() (up{namespace=\"infra\",service=\"velero\"} == 1)"
            for         = "30m"
            labels      = { severity = "warning", team = "ffe-storage" }
            annotations = { summary = "Mesure de sauvegarde absente pour ${schedule}" }
          }]
        }]
      }
    } : {})
    alertmanager = {
      enabled = local.notify_storage
      alertmanagerSpec = {
        useExistingSecret = true
        configSecret      = local.notify_storage ? kubernetes_secret_v1.alertmanager[0].metadata[0].name : null
        resources = {
          requests = { cpu = "10m", memory = "32Mi" }
          limits   = { cpu = "150m", memory = "128Mi" }
        }
      }
    }
    prometheus = {
      additionalServiceMonitors = local.watch_velero ? [{
        name              = "ffe-velero"
        namespaceSelector = { matchNames = ["infra"] }
        selector          = { matchLabels = { "app.kubernetes.io/instance" = "velero", "app.kubernetes.io/name" = "velero" } }
        endpoints         = [{ port = "http-monitoring", interval = "1m" }]
      }] : []
      prometheusSpec = {
        resources = {
          requests = { cpu = "200m", memory = "768Mi" }
          limits   = { cpu = "400m", memory = "1Gi" }
        }
      }
    }
    grafana = {
      # Keep the Helm-managed PVC and credentials when Grafana is stopped.
      enabled        = true
      replicas       = var.enable_grafana ? 1 : 0
      service        = { enabled = var.enable_grafana }
      serviceMonitor = { enabled = var.enable_grafana }
      ingress        = { enabled = var.enable_grafana }
      resources = {
        requests = { cpu = "250m", memory = "448Mi" }
        limits   = { cpu = "500m", memory = "512Mi" }
      }
      sidecar = {
        resources = {
          requests = { cpu = "5m", memory = "64Mi" }
          limits   = { cpu = "200m", memory = "192Mi" }
        }
      }
      initChownData = {
        resources = {
          requests = { cpu = "10m", memory = "16Mi" }
          limits   = { cpu = "250m", memory = "64Mi" }
        }
      }
    }
    kube-state-metrics = {
      resources = {
        requests = { cpu = "10m", memory = "64Mi" }
        limits   = { cpu = "300m", memory = "256Mi" }
      }
    }
    prometheus-node-exporter = {
      resources = {
        requests = { cpu = "10m", memory = "24Mi" }
        limits   = { cpu = "200m", memory = "128Mi" }
      }
    }
    prometheusOperator = {
      resources = {
        requests = { cpu = "15m", memory = "40Mi" }
        limits   = { cpu = "500m", memory = "256Mi" }
      }
      # The operator applies these to both init-config-reloader and config-reloader.
      prometheusConfigReloader = {
        resources = {
          requests = { cpu = "5m", memory = "16Mi" }
          limits   = { cpu = "200m", memory = "128Mi" }
        }
      }
    }
  })]

  set = concat([
    {
      name  = "namespaceOverride"
      value = kubernetes_namespace.monitoring.metadata[0].name
    },
    {
      name  = "crds.enabled"
      value = "true"
    },
    {
      name  = "crds.upgradeJob.enabled"
      value = "true"
    },
    {
      name  = "crds.upgradeJob.image.busybox.tag"
      value = "1.38.0"
    },
    /*
        Persist Prometheus data (otherwise emptyDir is used and data is lost on restart).
        You can adjust storageClass if needed; default will use the cluster default SC.
    */
    {
      name  = "prometheus.prometheusSpec.retention"
      value = "15d"
    },
    {
      name  = "prometheus.prometheusSpec.retentionSize"
      value = "16GB"
    },
    {
      name  = "prometheus.prometheusSpec.storageSpec.volumeClaimTemplate.spec.resources.requests.storage"
      value = "20Gi"
    },
    /*
        Grafana ingress: tls + HTTP->HTTPS redirect (Traefik middleware infra-redirect-https).
        Annotations quoted as strings.
    */
    {
      name  = "grafana.ingress.ingressClassName"
      value = var.ingress_class_name
    },
    {
      name  = "grafana.ingress.hosts[0]"
      value = var.grafana_host
    },
    {
      name  = "grafana.ingress.annotations.kubernetes\\.io/ingress\\.class"
      value = var.ingress_class_name
    },
    {
      name  = "grafana.ingress.annotations.kubernetes\\.io/ingress\\.allow-http"
      value = "'true'"
    },
    /*
        Admin credentials provided via existing secret
    */
    {
      name  = "grafana.admin.existingSecret"
      value = local.grafana_secret_name
    },
    /*
        Persist Grafana data (dashboards/datasources) on a PVC.
    */
    {
      name  = "grafana.persistence.enabled"
      value = "true"
    },
    {
      name  = "grafana.persistence.size"
      value = "2Gi"
    },
    {
      name  = "grafana.persistence.accessModes[0]"
      value = "ReadWriteOnce"
    },
    {
      # The DOKS volume is ReadWriteOnce; avoid scheduling old and new Grafana pods on different nodes during upgrades.
      name  = "grafana.deploymentStrategy.type"
      value = "Recreate"
    },
    /*
        Kubelet ServiceMonitor: ensure cadvisor/resource metrics (PVC usage) are scraped over HTTPS.
    */
    {
      name  = "kubelet.serviceMonitor.https"
      value = "true"
    },
    {
      name  = "kubelet.serviceMonitor.cAdvisor"
      value = "true"
    },
    {
      name  = "kubelet.serviceMonitor.resource"
      value = "true"
    },
    {
      name  = "kubelet.serviceMonitor.resourcePath"
      value = "/metrics/resource"
    },
    {
      name  = "kubelet.serviceMonitor.insecureSkipVerify"
      value = "true"
    }
    ], var.enable_tls ? [
    {
      name  = "grafana.ingress.tls[0].hosts[0]"
      value = var.grafana_host
    },
    {
      name  = "grafana.ingress.tls[0].secretName"
      value = "grafana-tls"
    }
    ] : [], var.enable_tls && var.is_prod ? [
    {
      name  = "grafana.ingress.annotations.cert-manager\\.io/cluster-issuer"
      value = "letsencrypt-prod"
    }
    ] : [], local.is_traefik ? concat([
      {
        name  = "grafana.ingress.annotations.traefik\\.ingress\\.kubernetes\\.io/router\\.entrypoints"
        value = "web\\,websecure"
      }
      ], var.enable_tls ? [
      {
        name  = "grafana.ingress.annotations.traefik\\.ingress\\.kubernetes\\.io/router\\.middlewares"
        value = "infra-redirect-https@kubernetescrd"
      },
      {
        name  = "grafana.ingress.annotations.traefik\\.ingress\\.kubernetes\\.io/router\\.tls"
        value = "'true'"
      }
  ] : []) : [])
}
