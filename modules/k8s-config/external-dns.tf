/*
    external-dns only in prod:
    sync ingress hosts to OVH DNS
*/
locals {
  external_dns_sets = concat(
    [
      { name = "provider", value = "ovh" },
      { name = "registry", value = "txt" },
      { name = "policy", value = "sync" },
      { name = "image.tag", value = "v0.24.0" },
      { name = "interval", value = "1m" },
      { name = "sources[0]", value = "service" },
      { name = "sources[1]", value = "ingress" },
      { name = "txtOwnerId", value = var.cluster_name },
      // Apex domains with the TXT registry require a record-type-aware prefix.
      // Without %{record_type}, external-dns generates invalid names like
      // "_extdns.a-example.com" for apex A records and the OVH provider rejects them.
      { name = "txtPrefix", value = "_extdns-%%{record_type}." },
      { name = "env[0].name", value = "OVH_ENDPOINT" },
      { name = "env[0].valueFrom.secretKeyRef.name", value = kubernetes_secret.external_dns_ovh[0].metadata[0].name },
      { name = "env[0].valueFrom.secretKeyRef.key", value = "OVH_ENDPOINT" },
      { name = "env[1].name", value = "OVH_APPLICATION_KEY" },
      { name = "env[1].valueFrom.secretKeyRef.name", value = kubernetes_secret.external_dns_ovh[0].metadata[0].name },
      { name = "env[1].valueFrom.secretKeyRef.key", value = "OVH_APPLICATION_KEY" },
      { name = "env[2].name", value = "OVH_APPLICATION_SECRET" },
      { name = "env[2].valueFrom.secretKeyRef.name", value = kubernetes_secret.external_dns_ovh[0].metadata[0].name },
      { name = "env[2].valueFrom.secretKeyRef.key", value = "OVH_APPLICATION_SECRET" },
      { name = "env[3].name", value = "OVH_CONSUMER_KEY" },
      { name = "env[3].valueFrom.secretKeyRef.name", value = kubernetes_secret.external_dns_ovh[0].metadata[0].name },
      { name = "env[3].valueFrom.secretKeyRef.key", value = "OVH_CONSUMER_KEY" }
    ],
    [for idx, d in concat([var.root_domain], var.extra_domain_filters) : { name = "domainFilters[${idx}]", value = d }]
  )
}

resource "helm_release" "external_dns" {
  count     = var.is_prod ? 1 : 0
  name      = "external-dns"
  namespace = kubernetes_namespace.infra.metadata[0].name

  repository      = "https://kubernetes-sigs.github.io/external-dns/"
  chart           = "external-dns"
  version         = "1.23.0"
  cleanup_on_fail = true
  atomic          = true

  values = [yamlencode({
    resources = {
      requests = { cpu = "10m", memory = "24Mi" }
      limits   = { cpu = "200m", memory = "128Mi" }
    }
  })]

  set = local.external_dns_sets
}
