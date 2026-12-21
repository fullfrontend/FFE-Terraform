variable "alert_email" {
  type = object({
    to       = string
    from     = string
    host     = string
    port     = number
    username = string
    password = string
    starttls = bool
  })
  sensitive = true
  default   = null
}

variable "backup_schedules" {
  type    = list(string)
  default = []
}

locals {
  notify_storage = var.is_prod && var.enable_kube_prometheus_stack && nonsensitive(var.alert_email != null)
  watch_velero   = var.is_prod && length(var.backup_schedules) > 0
}

# Keep the SMTP credentials out of Helm values and release history.
resource "kubernetes_secret_v1" "alertmanager" {
  count = local.notify_storage ? 1 : 0
  metadata {
    name      = "ffe-storage-alertmanager"
    namespace = kubernetes_namespace.monitoring.metadata[0].name
  }
  lifecycle {
    precondition {
      condition     = var.alert_email.starttls && var.alert_email.to != "" && var.alert_email.password != ""
      error_message = "Storage notifications require an ACME contact and authenticated STARTTLS."
    }
  }
  data = {
    "alertmanager.yaml" = yamlencode({
      route = {
        receiver        = "discard"
        group_by        = ["alertname", "namespace", "persistentvolumeclaim", "schedule"]
        group_wait      = "30s"
        group_interval  = "5m"
        repeat_interval = "6h"
        routes = [{
          receiver = "storage"
          matchers = ["team=\"ffe-storage\""]
        }]
      }
      receivers = [
        { name = "discard" },
        {
          name = "storage"
          email_configs = [{
            to            = var.alert_email.to
            from          = var.alert_email.from
            smarthost     = "${var.alert_email.host}:${var.alert_email.port}"
            auth_username = var.alert_email.username
            auth_password = var.alert_email.password
            require_tls   = true
            send_resolved = true
          }]
        }
      ]
      inhibit_rules = [{
        source_matchers = ["alertname=\"PVCFreeSpaceCritical\""]
        target_matchers = ["alertname=\"PVCFreeSpaceLow\""]
        equal           = ["namespace", "persistentvolumeclaim"]
      }]
    })
  }
}
