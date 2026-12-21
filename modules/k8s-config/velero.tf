/*
    Velero backups:
    - Spaces in prod
    - Silo (MinIO-compatible) in dev
    Credentials injected via secret
*/
resource "helm_release" "velero" {
  count = var.enable_velero ? 1 : 0

  name      = "velero"
  namespace = kubernetes_namespace.infra.metadata[0].name

  repository      = "https://velero-io.github.io/helm-chart/"
  chart           = "velero"
  version         = "12.2.6"
  cleanup_on_fail = true
  atomic          = true

  values = [yamlencode({
    schedules = {
      db = {
        schedule = "0 3 * * *"
        template = {
          ttl                      = "720h"
          includedNamespaces       = ["data"]
          defaultVolumesToFsBackup = true
          hooks = {
            resources = [for db in ["postgres", "mariadb"] : {
              name               = "${db}-logical-backup"
              includedNamespaces = ["data"]
              includedResources  = ["pods"]
              labelSelector = {
                # Init jobs share the app label but have no database container.
                matchLabels      = { app = db }
                matchExpressions = [{ key = "statefulset.kubernetes.io/pod-name", operator = "Exists" }]
              }
              pre = [{
                exec = {
                  container = db
                  command   = ["/bin/bash", "-c", file("${path.module}/velero-dump.sh"), "velero-dump", db]
                  onError   = "Fail"
                  timeout   = "10m"
                }
              }]
            }]
          }
        }
      }
    }
    resources = {
      requests = { cpu = "50m", memory = "128Mi" }
      limits   = { cpu = "1000m", memory = "1024Mi" }
    }
    nodeAgent = {
      resources = {
        requests = { cpu = "10m", memory = "40Mi" }
        limits   = { cpu = "1000m", memory = "512Mi" }
      }
    }
    initContainers = [{
      name         = "velero-plugin-for-aws"
      image        = "velero/velero-plugin-for-aws:v1.15.0"
      volumeMounts = [{ name = "plugins", mountPath = "/target" }]
      resources = {
        requests = { cpu = "10m", memory = "16Mi" }
        limits   = { cpu = "250m", memory = "128Mi" }
      }
    }]
    configuration = {
      repositoryMaintenanceJob = {
        repositoryConfigData = {
          global = {
            podResources = {
              cpuRequest    = "10m"
              memoryRequest = "32Mi"
              cpuLimit      = "1000m"
              memoryLimit   = "1024Mi"
            }
          }
        }
      }
    }
  })]

  set = [
    {
      # Chart 12.2.6 defaults to 1.18.2. Pin the server, node agent and CRD job together.
      name  = "image.tag"
      value = "v1.19.0"
    },
    {
      name  = "configuration.backupStorageLocation[0].name"
      value = "default"
    },
    {
      name  = "configuration.backupStorageLocation[0].provider"
      value = "aws"
    },
    {
      name  = "configuration.backupStorageLocation[0].bucket"
      value = var.is_prod ? var.velero_bucket : var.cluster_name
    },
    {
      name  = "configuration.backupStorageLocation[0].config.region"
      value = var.is_prod ? var.region : "dev-local"
    },
    {
      name  = "configuration.backupStorageLocation[0].config.s3ForcePathStyle"
      value = true
    },
    {
      name  = "configuration.backupStorageLocation[0].config.s3Url"
      value = var.is_prod ? var.velero_s3_url : local.minio_s3_url
    },
    {
      name  = "configuration.volumeSnapshotLocation[0].name"
      value = "default"
    },
    {
      name  = "configuration.volumeSnapshotLocation[0].provider"
      value = "aws"
    },
    {
      name  = "configuration.volumeSnapshotLocation[0].config.region"
      value = var.is_prod ? var.region : "dev-local"
    },
    {
      name  = "deployNodeAgent"
      value = true
    },
    {
      name  = "configuration.defaultVolumesToFsBackup"
      value = true
    },
    {
      name  = "credentials.existingSecret"
      value = kubernetes_secret.velero[0].metadata[0].name
    },
    {
      # Keep the backup status schema in sync with the controller (Queued since 1.18).
      name  = "upgradeCRDs"
      value = true
    },
    {
      name  = "kubectl.image.repository"
      value = "registry.k8s.io/kubectl"
    },
    {
      name  = "kubectl.image.tag"
      value = "latest" # 1.34 inexistant; pin to a stable kubectl tag
    }
  ]
}
