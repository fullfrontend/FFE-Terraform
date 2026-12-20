resource "helm_release" "cert_manager" {
  count     = var.enable_cert_manager ? 1 : 0
  name      = "cert-manager"
  namespace = kubernetes_namespace.infra.metadata[0].name

  repository      = "https://charts.jetstack.io"
  chart           = "cert-manager"
  version         = "v1.22.0"
  cleanup_on_fail = true
  atomic          = true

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
