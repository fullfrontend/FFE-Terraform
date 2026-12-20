variable "do_token" {}

variable "ovh_endpoint" {
  type        = string
  description = "Endpoint OVH (ex: ovh-eu)"
}

variable "ovh_application_key" {
  type        = string
  sensitive   = true
  description = "OVH application key (external-dns)"
}

variable "ovh_application_secret" {
  type        = string
  sensitive   = true
  description = "OVH application secret (external-dns)"
}

variable "ovh_consumer_key" {
  type        = string
  sensitive   = true
  description = "OVH consumer key (external-dns)"
}

variable "app_env" {
  type        = string
  default     = "prod"
  description = "Environnement (prod = DOKS, dev = cluster local via kubeconfig, ex: docker-desktop)"
  validation {
    condition     = contains(["prod", "dev"], var.app_env)
    error_message = "app_env doit être 'prod' ou 'dev'."
  }
}

/* Root domains per environment */
variable "root_domain_prod" {
  type        = string
  default     = "fullfrontend.be"
  description = "Root domain in prod"
}

variable "root_domain_dev" {
  type        = string
  default     = "fullfrontend.kube"
  description = "Root domain in dev"
}

variable "enable_monitoring" {
  type        = bool
  default     = true
  description = "Activer la supervision avec Prometheus"
}

variable "enable_monitoring_grafana" {
  type        = bool
  default     = true
  description = "Démarrer Grafana et publier son ingress quand le monitoring est activé"
}

variable "enable_registry" {
  type        = bool
  default     = true
  description = "Déployer le module registry (zot) si true"
}

variable "enable_twenty_worker" {
  type        = bool
  default     = false
  description = "Démarrer le conteneur worker de Twenty (yarn worker:prod) si true"
}

# N8N (base de données Postgres externe)
variable "enable_n8n" {
  type        = bool
  default     = true
  description = "Déployer n8n (Helm) si true"
}

variable "enable_twenty" {
  type        = bool
  default     = false
  description = "Déployer Twenty (server + worker) si true"
}

variable "enable_sentry" {
  type        = bool
  default     = false
  description = "Déployer Sentry (self-hosted) si true"
}

variable "enable_frp" {
  type        = bool
  default     = false
  description = "Déployer frps (Fast Reverse Proxy server) si true"
}

variable "twenty_host" {
  type        = string
  default     = ""
  description = "FQDN pour l’ingress Twenty (ex: crm.example.com). Vide = dérivé du root_domain."
}

variable "sentry_host" {
  type        = string
  default     = ""
  description = "FQDN pour l’ingress Sentry (ex: sentry.example.com). Vide = dérivé du root_domain."
}

variable "frp_host" {
  type        = string
  default     = ""
  description = "Hostname public de frps (ex: frp.example.com). Vide = dérivé du root_domain."
}

variable "frp_dashboard_host" {
  type        = string
  default     = ""
  description = "Hostname public du dashboard frps (ex: tunnels.example.com). Vide = dérivé du root_domain."
}

variable "frp_additional_http_hosts" {
  type        = list(string)
  default     = []
  description = "Hosts HTTP supplémentaires routés vers frps via Traefik, en plus de social.<root_domain>."
}

variable "twenty_tls_secret_name" {
  type        = string
  default     = "twenty-tls"
  description = "Secret TLS pour l’ingress Twenty"
}

variable "twenty_image" {
  type        = string
  default     = "twentycrm/twenty:v2.62.0"
  description = "Image Twenty"
}

variable "twenty_db_port" {
  type        = number
  default     = 5432
  description = "Port Postgres pour Twenty"
}

variable "twenty_app_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "APP_SECRET pour Twenty (string aléatoire, stable pour JWT/crypto)"
}

variable "n8n_db_port" {
  type        = number
  default     = 5432
  description = "Port Postgres partagé pour n8n"
}

variable "n8n_chart_version" {
  type        = string
  default     = "1.24.43"
  description = "Version du chart n8n (vide = dernière)"
}

variable "n8n_encryption_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Clé de chiffrement n8n (N8N_ENCRYPTION_KEY) ; si vide, le module doit en recevoir une via tfvars"
}

variable "enable_n8n_redis" {
  type        = bool
  default     = true
  description = "Déployer un Redis dédié pour la queue n8n (chart officiel redis)"
}

variable "n8n_redis_port" {
  type        = number
  default     = 6379
  description = "Port Redis externe pour la queue n8n"
}

variable "n8n_redis_db" {
  type        = number
  default     = 0
  description = "Index de DB Redis pour la queue n8n"
}

variable "n8n_redis_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Mot de passe Redis externe pour la queue n8n"
  validation {
    condition     = !var.enable_n8n_redis || length(var.n8n_redis_password) > 0
    error_message = "n8n_redis_password doit être renseigné si enable_n8n_redis=true."
  }
}

variable "n8n_redis_storage_size" {
  type        = string
  default     = "1Gi"
  description = "Taille du PVC Redis pour la queue n8n"
}

# WordPress (MariaDB externe)
variable "wp_tls_secret_name" {
  type        = string
  default     = "wordpress-tls"
  description = "Secret TLS pour l’ingress WordPress"
}

variable "wp_db_port" {
  type        = number
  default     = 3306
  description = "Port MariaDB pour WordPress"
}

variable "wp_replicas" {
  type        = number
  default     = 1
  description = "Réplicas WordPress"
}

variable "wp_memory_request" {
  type        = string
  default     = "512Mi"
  description = "Mémoire demandée par le WordPress FFE"
}

variable "wp_memory_limit" {
  type        = string
  default     = "1Gi"
  description = "Limite mémoire du WordPress FFE"
}

variable "wp_storage_size" {
  type        = string
  default     = "2Gi"
  description = "Taille du PVC WordPress"
}

variable "wp_private_guides_storage_size" {
  type        = string
  default     = "1Gi"
  description = "Taille du PVC FFE monté dans /var/www/ffe-private-guides"
}

variable "wp_php_upload_max_filesize" {
  type        = string
  default     = "2G"
  description = "Limite PHP upload_max_filesize du WordPress FFE"
}

variable "wp_php_post_max_size" {
  type        = string
  default     = "2G"
  description = "Limite PHP post_max_size du WordPress FFE"
}

variable "wp_image" {
  type        = string
  default     = "wordpress@sha256:2b94518b206b4a9eeb87244ddd251b9725b7b6a7ab8e1e64cdaf100edd0a8a1f"
  description = "Image WordPress officielle avec Apache, figée par digest"
}

variable "wp_cache" {
  type        = bool
  default     = true
  description = "Activer WP_CACHE"
}

variable "wpms_on" {
  type        = bool
  default     = true
  description = "Activer WPMS_ON (WP Mail SMTP)"
}

variable "wp_hsts_max_age" {
  type        = number
  default     = 31536000
  description = "Max-age HSTS (secondes)"
}

variable "wp_hsts_preload" {
  type        = bool
  default     = true
  description = "Activer le flag HSTS preload"
}

variable "wp_security_txt" {
  type        = string
  default     = ""
  description = "Contenu du security.txt (vide = valeur par defaut)"
}

variable "wp_humans_txt" {
  type        = string
  default     = ""
  description = "Contenu du humans.txt (vide = valeur par defaut)"
}

variable "wp_security_contact_email" {
  type        = string
  default     = ""
  description = "Email de contact security.txt (vide = auto via security@host)"
}

variable "wp_security_txt_sig" {
  type        = string
  default     = ""
  description = "Contenu ASCII armored du security.txt.sig"
}

variable "wp_security_txt_signature_url" {
  type        = string
  default     = ""
  description = "URL du security.txt.sig (vide = https://<host>/security.txt.sig si sig presente)"
}

variable "wp_as3_provider" {
  type        = string
  default     = "do"
  description = "Provider pour AS3CF (ex: do)"
}

variable "wp_as3_access_key" {
  type        = string
  default     = ""
  description = "Access key pour AS3CF"
  sensitive   = true
}

variable "wp_as3_secret_key" {
  type        = string
  default     = ""
  description = "Secret key pour AS3CF"
  sensitive   = true
}

variable "wp_mail_from" {
  type        = string
  default     = ""
  description = "Adresse expéditeur pour WP Mail SMTP"
}

variable "wp_mail_from_name" {
  type        = string
  default     = ""
  description = "Nom expéditeur pour WP Mail SMTP"
}

variable "wp_smtp_host" {
  type        = string
  default     = ""
  description = "Host SMTP pour WP Mail SMTP"
}

variable "wp_smtp_port" {
  type        = string
  default     = "465"
  description = "Port SMTP pour WP Mail SMTP"
}

variable "wp_smtp_ssl" {
  type        = string
  default     = "ssl"
  description = "Mode SSL/TLS pour WP Mail SMTP ('', 'ssl', 'tls')"
}

variable "wp_smtp_auth" {
  type        = bool
  default     = true
  description = "Activer l'auth SMTP"
}

variable "wp_smtp_user" {
  type        = string
  default     = ""
  description = "Utilisateur SMTP"
}

variable "wp_smtp_pass" {
  type        = string
  default     = ""
  description = "Mot de passe SMTP"
  sensitive   = true
}

variable "wp_lang" {
  type        = string
  default     = "fr_FR"
  description = "Langue WordPress (constante WPLANG)"
}

# WordPress de staging pour Granges du Tilleul
variable "enable_grangesdutilleul_stage" {
  type        = bool
  default     = true
  description = "Déployer le staging public Granges du Tilleul sur DOKS; le workload reçoit APP_ENV=dev"
}

variable "grangesdutilleul_stage_host" {
  type        = string
  default     = "grangesdutilleul.staging.fullfrontend.be"
  description = "FQDN du WordPress de staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_storage_size" {
  type        = string
  default     = "2Gi"
  description = "Taille du PVC WordPress de staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_wpms_on" {
  type        = bool
  default     = false
  description = "Activer le SMTP dédié du staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_mail_from" {
  type        = string
  default     = ""
  description = "Adresse expéditeur dédiée au staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_mail_from_name" {
  type        = string
  default     = ""
  description = "Nom expéditeur dédié au staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_smtp_host" {
  type        = string
  default     = ""
  description = "Hôte SMTP dédié au staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_smtp_port" {
  type        = string
  default     = "465"
  description = "Port SMTP dédié au staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_smtp_ssl" {
  type        = string
  default     = "ssl"
  description = "Mode SSL/TLS SMTP du staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_smtp_auth" {
  type        = bool
  default     = true
  description = "Activer l'authentification SMTP du staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_smtp_user" {
  type        = string
  default     = ""
  description = "Utilisateur SMTP dédié au staging Granges du Tilleul"
}

variable "grangesdutilleul_stage_smtp_pass" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Mot de passe SMTP dédié au staging Granges du Tilleul"
}

variable "n8n_smtp_sender" {
  type        = string
  default     = ""
  description = "Adresse expéditeur SMTP n8n (vide = wp_mail_from)"
}

variable "n8n_smtp_user" {
  type        = string
  default     = ""
  description = "Utilisateur SMTP n8n (vide = wp_smtp_user)"
}

variable "n8n_smtp_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Mot de passe SMTP n8n (vide = wp_smtp_pass)"
}

variable "twenty_email_from_address" {
  type        = string
  default     = ""
  description = "Adresse expéditeur Twenty (vide = wp_mail_from)"
}

variable "twenty_email_from_name" {
  type        = string
  default     = ""
  description = "Nom expéditeur Twenty (vide = wp_mail_from_name)"
}

variable "twenty_email_system_address" {
  type        = string
  default     = ""
  description = "Adresse système Twenty (vide = twenty_email_from_address)"
}

variable "twenty_smtp_user" {
  type        = string
  default     = ""
  description = "Utilisateur SMTP Twenty (vide = wp_smtp_user)"
}

variable "twenty_smtp_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Mot de passe SMTP Twenty (vide = wp_smtp_pass)"
}

# OpenCloud
variable "enable_opencloud" {
  type        = bool
  default     = false
  description = "Déployer OpenCloud si true"
}

variable "opencloud_host" {
  type        = string
  default     = ""
  description = "FQDN pour l’ingress OpenCloud (ex: cloud.example.com). Vide = dérivé du root_domain."
}

variable "opencloud_tls_secret_name" {
  type        = string
  default     = "opencloud-tls"
  description = "Secret TLS pour l’ingress OpenCloud"
}

variable "opencloud_image" {
  type        = string
  default     = "opencloudeu/opencloud-rolling:9.2.0"
  description = "Image OpenCloud officielle"
}


variable "opencloud_admin_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Mot de passe initial de l’admin OpenCloud"
  validation {
    condition     = !var.enable_opencloud || length(var.opencloud_admin_password) > 0
    error_message = "opencloud_admin_password doit être renseigné si enable_opencloud=true."
  }
}

variable "opencloud_service_account_id" {
  type        = string
  default     = ""
  sensitive   = true
  description = "ID du service account interne OpenCloud"
  validation {
    condition     = !var.enable_opencloud || length(var.opencloud_service_account_id) > 0
    error_message = "opencloud_service_account_id doit être renseigné si enable_opencloud=true."
  }
}

variable "opencloud_service_account_secret" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Secret du service account interne OpenCloud"
  validation {
    condition     = !var.enable_opencloud || length(var.opencloud_service_account_secret) > 0
    error_message = "opencloud_service_account_secret doit être renseigné si enable_opencloud=true."
  }
}

variable "opencloud_smtp_sender" {
  type        = string
  default     = ""
  description = "Adresse expéditeur SMTP OpenCloud (vide = wp_mail_from)"
}

variable "opencloud_smtp_user" {
  type        = string
  default     = ""
  description = "Utilisateur SMTP OpenCloud (vide = wp_smtp_user)"
}

variable "opencloud_smtp_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Mot de passe SMTP OpenCloud (vide = wp_smtp_pass)"
}

variable "opencloud_config_storage_size" {
  type        = string
  default     = "2Gi"
  description = "Taille du PVC de configuration OpenCloud"
}

variable "opencloud_data_storage_size" {
  type        = string
  default     = "50Gi"
  description = "Taille du PVC de données OpenCloud"
}







# Monitoring / Grafana
variable "grafana_admin_user" {
  type        = string
  default     = "admin"
  description = "Utilisateur admin Grafana"
}

variable "grafana_admin_password" {
  type        = string
  default     = ""
  description = "Mot de passe admin Grafana"
  sensitive   = true
}

# Analytics (vince – https://www.vinceanalytics.com)
variable "analytics_tls_secret_name" {
  type        = string
  default     = "analytics-tls"
  description = "Secret TLS pour l’ingress analytics"
}

variable "analytics_domains" {
  type        = list(string)
  default     = []
  description = "Liste des domaines à ajouter par défaut dans Vince (traqués). Vide = root_domain."
}

variable "analytics_admin_username" {
  type        = string
  default     = "admin"
  description = "Compte admin initial pour Vince"
}

variable "analytics_admin_password" {
  type        = string
  default     = ""
  description = "Mot de passe admin Vince"
  sensitive   = true
}

variable "analytics_chart_version" {
  type        = string
  default     = "1.7.1"
  description = "Version du chart Helm Vince (vide = dernière)"
}

# Sentry (self-hosted)
variable "sentry_tls_secret_name" {
  type        = string
  default     = "sentry-tls"
  description = "Secret TLS pour l’ingress Sentry"
}

variable "sentry_chart_version" {
  type        = string
  default     = "35.0.0"
  description = "Version du chart Helm Sentry (vide = dernière)"
}

variable "sentry_admin_email" {
  type        = string
  default     = ""
  description = "Email admin Sentry (vide = auto via ops@<root_domain>)"
}

variable "sentry_admin_password" {
  type        = string
  default     = ""
  description = "Mot de passe admin Sentry"
  sensitive   = true
  validation {
    condition     = !var.enable_sentry || length(var.sentry_admin_password) > 0
    error_message = "sentry_admin_password doit être renseigné si enable_sentry=true."
  }
}

variable "sentry_mail_from" {
  type        = string
  default     = ""
  description = "Adresse expéditeur Sentry (vide = wp_mail_from)"
}

variable "sentry_smtp_user" {
  type        = string
  default     = ""
  description = "Utilisateur SMTP Sentry (vide = wp_smtp_user)"
}

variable "sentry_smtp_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Mot de passe SMTP Sentry (vide = wp_smtp_pass)"
}

# FRP (frps)
variable "frp_tunnel_tls_secret_name" {
  type        = string
  default     = "frp-http-tls"
  description = "Secret TLS pour les hosts HTTP proxifiés via FRP"
}

variable "frp_dashboard_tls_secret_name" {
  type        = string
  default     = "frp-dashboard-tls"
  description = "Secret TLS pour le dashboard FRP"
}

variable "frp_image" {
  type        = string
  default     = "ghcr.io/fatedier/frps:v0.71.1"
  description = "Image officielle frps"
}

variable "frp_bind_port" {
  type        = number
  default     = 7000
  description = "Port TCP principal de frps"
}

variable "frp_dashboard_port" {
  type        = number
  default     = 7500
  description = "Port du dashboard frps"
}

variable "frp_vhost_http_port" {
  type        = number
  default     = 8080
  description = "Port HTTP interne de frps pour les tunnels HTTP"
}

variable "frp_dashboard_user" {
  type        = string
  default     = "admin"
  description = "Utilisateur du dashboard frps"
}

variable "frp_dashboard_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Mot de passe du dashboard frps"
  validation {
    condition     = !var.enable_frp || length(var.frp_dashboard_password) > 0
    error_message = "frp_dashboard_password doit être renseigné si enable_frp=true."
  }
}

variable "frp_auth_token" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Token partagé entre frps et les frpc"
  validation {
    condition     = !var.enable_frp || length(var.frp_auth_token) > 0
    error_message = "frp_auth_token doit être renseigné si enable_frp=true."
  }
}

variable "frp_enable_kcp" {
  type        = bool
  default     = false
  description = "Exposer aussi le port UDP KCP de frps"
}

variable "frp_kcp_bind_port" {
  type        = number
  default     = 7000
  description = "Port UDP KCP de frps"
}

variable "frp_allow_ports_start" {
  type        = number
  default     = 2000
  description = "Début de plage de ports autorisée pour les proxies frpc"
}

variable "frp_allow_ports_end" {
  type        = number
  default     = 50000
  description = "Fin de plage de ports autorisée pour les proxies frpc"
}

variable "frp_transport_tls_force" {
  type        = bool
  default     = true
  description = "Forcer TLS entre frpc et frps"
}

# Postgres (data)
variable "postgres_image" {
  type        = string
  default     = "postgres:16.16-alpine"
  description = "Image Postgres (officielle)"
}

variable "postgres_storage_size" {
  type        = string
  default     = "5Gi"
  description = "Taille du volume Postgres"
}

variable "postgres_root_password" {
  type        = string
  default     = ""
  description = "Mot de passe superuser Postgres"
  sensitive   = true
  validation {
    condition     = length(var.postgres_root_password) > 0
    error_message = "postgres_root_password must be set (non-empty)."
  }
}

variable "postgres_app_credentials" {
  type = list(object({
    name     = string
    db_name  = string
    user     = string
    password = string
  }))
  default     = []
  description = "Liste des DB/users Postgres par application"
}

# MariaDB (data)
variable "mariadb_image" {
  type        = string
  default     = "mariadb:11.4.13"
  description = "Image MariaDB (officielle)"
}

variable "mariadb_storage_size" {
  type        = string
  default     = "5Gi"
  description = "Taille du volume MariaDB"
}

variable "mariadb_root_password" {
  type        = string
  default     = ""
  description = "Mot de passe root MariaDB"
  sensitive   = true
  validation {
    condition     = length(var.mariadb_root_password) > 0
    error_message = "mariadb_root_password must be set (non-empty)."
  }
}

variable "mariadb_app_credentials" {
  type = list(object({
    name     = string
    db_name  = string
    user     = string
    password = string
  }))
  default     = []
  description = "Liste des DB/users MariaDB par application"
}

# DigitalOcean Kubernetes Cluster
variable "doks_region" {
  type        = string
  default     = "fra1"
  description = "DigitalOcean Kubernetes region"
}

variable "doks_name" {
  type        = string
  default     = "ffe-k8s"
  description = "K8S Cluster name"
}

variable "create_doks_cluster" {
  type        = bool
  default     = false
  description = "Créer le cluster DOKS (mettre false si le cluster existe déjà et qu’on veut uniquement provisionner K8s/Helm)"
}

variable "doks_node_size" {
  type        = string
  default     = "s-1vcpu-2gb"
  description = "K8S cluster Droplet nodes size"
}

# Velero (Spaces S3 pour backups)
variable "velero_bucket" {
  type        = string
  default     = "velero-backups-ffe"
  description = "Bucket Spaces pour Velero en prod (DO Spaces)"
}

# Cert-manager / ACME
variable "acme_email" {
  type        = string
  default     = ""
  description = "Email pour Let's Encrypt (ex: ops@example.com). Vide = pas d'Issuer créé."
}

# Ingress TLS toggle (HTTPS/cert-manager)
variable "enable_tls" {
  type        = bool
  default     = true
  description = "Activer TLS/redirect HTTPS sur les ingresses (mettre false si DNS non prêt ou en dev)"
}

variable "enable_velero" {
  type        = bool
  default     = true
  description = "Déployer Velero et les ressources liées (schedules, node-agent)."
}

variable "extra_domain_filters" {
  type        = list(string)
  default     = ["perinatalite.be", "cloud.perinatalite.be"]
  description = "Domaines additionnels gérés par external-dns (ex: perinatalite.be, cloud.perinatalite.be)"
}


variable "enable_he8us_redirect" {
  type        = bool
  default     = false
  description = "Déployer un redirect pour he8us.be et www.he8us.be vers fullfrontend.be"
}

variable "he8us_redirect_target_url" {
  type        = string
  default     = "https://fullfrontend.be"
  description = "URL cible du redirect he8us.be"
}

variable "he8us_redirect_tls_secret_name" {
  type        = string
  default     = "he8us-redirect-tls"
  description = "Secret TLS pour l'ingress he8us.be"
}

variable "velero_s3_url" {
  type        = string
  default     = "https://fra1.digitaloceanspaces.com"
  description = "Endpoint Spaces (ex: https://fra1.digitaloceanspaces.com)"
}

variable "velero_access_key" {
  type        = string
  default     = ""
  description = "Access key Spaces pour Velero"
  sensitive   = true
  validation {
    condition     = var.app_env != "prod" || length(var.velero_access_key) > 0
    error_message = "velero_access_key must be set in prod."
  }
}

variable "velero_secret_key" {
  type        = string
  default     = ""
  description = "Secret key Spaces pour Velero"
  sensitive   = true
  validation {
    condition     = var.app_env != "prod" || length(var.velero_secret_key) > 0
    error_message = "velero_secret_key must be set in prod."
  }
}

variable "minio_access_key" {
  type        = string
  default     = ""
  description = "Access key dédiée MinIO (dev)"
  sensitive   = true
  validation {
    condition     = var.app_env != "dev" || length(var.minio_access_key) > 0
    error_message = "minio_access_key must be set in dev."
  }
}

variable "minio_secret_key" {
  type        = string
  default     = ""
  description = "Secret key dédiée MinIO (dev)"
  sensitive   = true
  validation {
    condition     = var.app_env != "dev" || length(var.minio_secret_key) > 0
    error_message = "minio_secret_key must be set in dev."
  }
}

# Storage class pour les PVC (utile en dev docker-desktop)
variable "storage_class_name" {
  type        = string
  default     = ""
  description = "StorageClass pour les PVC (vide = utiliser la valeur par défaut du cluster)"
}

# Docker Hub (pull images privées)
variable "dockerhub_user" {
  type        = string
  default     = ""
  description = "Utilisateur Docker Hub (pour images privées)"
}

variable "dockerhub_pat" {
  type        = string
  default     = ""
  description = "Token/pat Docker Hub (pour images privées)"
  sensitive   = true
}

variable "dockerhub_email" {
  type        = string
  default     = ""
  description = "Email Docker Hub (optionnel, pour le secret dockerconfigjson)"
}

# Registry (zot) privé
variable "registry_htpasswd" {
  type        = string
  default     = ""
  description = "Entrée htpasswd (ex: user:$2y$... bcrypted) pour l'accès au registre privé"
  sensitive   = true
}

variable "registry_storage_backend" {
  type        = string
  default     = "local"
  description = "Backend du registre: local (PVC) ou s3 (Spaces/MinIO)"
}

variable "registry_s3_endpoint" {
  type        = string
  default     = ""
  description = "Endpoint S3 pour le registre (ex: https://nyc3.digitaloceanspaces.com ou http://minio.data.svc.cluster.local:9000)"
}

variable "registry_s3_region" {
  type        = string
  default     = ""
  description = "Région S3 (ex: nyc3)"
}

variable "registry_s3_bucket" {
  type        = string
  default     = ""
  description = "Bucket S3 utilisé par le registre"
}

variable "registry_s3_access_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Access key S3 (Spaces/MinIO)"
}

variable "registry_s3_secret_key" {
  type        = string
  default     = ""
  sensitive   = true
  description = "Secret key S3 (Spaces/MinIO)"
}

variable "registry_s3_secure" {
  type        = bool
  default     = true
  description = "true si endpoint HTTPS, false si MinIO HTTP"
}
