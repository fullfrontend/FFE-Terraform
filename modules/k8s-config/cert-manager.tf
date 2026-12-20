resource "helm_release" "cert_manager" {
  count     = var.enable_cert_manager ? 1 : 0
  name      = "cert-manager"
  namespace = kubernetes_namespace.infra.metadata[0].name

  repository      = "https://charts.jetstack.io"
  chart           = "cert-manager"
  version         = "v1.22.0"
  cleanup_on_fail = true
  atomic          = true

  values = [yamlencode({
    resources = {
      requests = { cpu = "15m", memory = "48Mi" }
      limits   = { cpu = "300m", memory = "192Mi" }
    }
    cainjector = {
      resources = {
        requests = { cpu = "10m", memory = "40Mi" }
        limits   = { cpu = "300m", memory = "192Mi" }
      }
    }
    webhook = {
      resources = {
        requests = { cpu = "10m", memory = "24Mi" }
        limits   = { cpu = "300m", memory = "128Mi" }
      }
    }
  })]

  set = [
    {
      name  = "installCRDs"
      value = true
    },
    {
      # DigitalOcean blocks cluster upgrades when admission timeouts exceed 29 seconds.
      name  = "webhook.timeoutSeconds"
      value = 29
    }
  ]
}
