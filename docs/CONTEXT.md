Objectif (IA)  
- Rappel : Kubernetes sur DOKS en prod, cluster local en dev (docker-desktop/minikube), piloté via OpenTofu/Helm.  
- Séparer bloc/objet, backups quotidiens, pas de services managés ni Bitnami.

Plateforme  
- Ingress : Traefik en prod, nginx via minikube en dev. Certificats : cert-manager (prod). DNS : external-dns (prod).
- Stockage : PVC bloc (DO CSI) pour tout le stateful ; objet Spaces/Silo (compatible MinIO/S3) pour médias et backups.
- Backups : Velero (03:00, rétention 30 jours). Apps peuvent ajouter leur `Schedule` Velero.  
- Registry : Zot via ingress `registry.<root_domain>`.

Environnements  
- prod (`APP_ENV=prod`) : DOKS, kubeconfig `${path.root}/.kube/config` via `doctl ... kubeconfig save ...`, cert-manager on, external-dns on, Velero → Spaces.  
- dev (`APP_ENV=dev`) : cluster local `~/.kube/config`, cert-manager off, external-dns off, Velero → Silo (fork maintenu, compatible MinIO/S3) sur hostPath `./data/<cluster_name>`.
- Bascule : `export APP_ENV=dev` et éventuellement `export TF_VAR_app_env=$APP_ENV`.

Secrets (SOPS/age)  
- Générer la clé (`bin/age-init.sh`), exporter `SOPS_AGE_KEY_FILE` et `SOPS_AGE_RECIPIENTS`.  
- `cp secrets.tfvars.example secrets.tfvars`, remplir, chiffrer via `bin/sops-encrypt.sh secrets.tfvars secrets.tfvars.enc` (policy `sops.yaml`).  
- Wrapper tofu : `APP_ENV=... ./scripts/tofu-secrets.sh plan|apply` (déchiffre dans un dossier temporaire privé, puis nettoie).
- Jamais de secrets en clair (tfvars clairs hors git, `.secrets.auto.tfvars` ignoré).

Architecture  
- Namespaces : infra (traefik, cert-manager, external-dns, velero), data (postgres, mariadb), metrics (kube-prometheus-stack), apps (wordpress, n8n, twenty, opencloud, analytics, registry).  
- Stockage : PVC pour stateful, objet pour médias/backups ; OpenCloud utilise ici des PVC dédiés pour sa config et ses données.  
- Domaines : prod défaut `fullfrontend.be`, dev défaut `fullfrontend.kube`. FQDN principaux dérivés de `root_domain` : WordPress `<root_domain>` ; n8n `n8n.<root_domain>` + webhooks `webhook.<root_domain>` ; OpenCloud `cloud.<root_domain>` ; Analytics `insights.<root_domain>` ; Sentry `sentry.<root_domain>` ; FRP `frp.<root_domain>` ; dashboard `tunnels.<root_domain>` ; tunnel HTTP `social.<root_domain>` ; Registry `registry.<root_domain>`. La zone `*.staging.fullfrontend.be` est réservée aux environnements applicatifs DEV (`APP_ENV=dev`), même lorsqu'ils tournent sur DOKS pour disposer du DNS et de TLS. WordPress Granges du Tilleul utilise `grangesdutilleul.staging.fullfrontend.be`, avec `staging.fullfrontend.be` redirigé vers `https://fullfrontend.be`.

Applications  
- WordPress : MariaDB, PVC wp-content, S3 optionnel, ingress cert-manager (prod), FQDN `<root_domain>`. Le staging Granges du Tilleul réutilise le module WordPress de `fullfrontend.be` avec `APP_ENV=dev`, sans S3 ni cache et avec un SMTP dédié optionnel; son namespace, son PVC, son compte/base MariaDB, son certificat et son Schedule Velero sont isolés.
- n8n : Postgres partagé, S3 optionnel, ingress, FQDN `n8n.<root_domain>` + webhooks.  
- CRM (Twenty) : Postgres (DB dédiée), ingress `twenty.<root_domain>`, Redis interne, stockage local éphémère (S3 optionnel non câblé).  
- OpenCloud : OpenCloud en conteneur unique avec PVC config/data et FQDN `cloud.<root_domain>`  
- Analytics (Vince) : ingress `insights.<root_domain>`, admin bootstrap via Helm values.  
- Sentry : ingress `sentry.<root_domain>`, chart Helm officiel, backup namespace via Velero.  
- FRP : `frps` stateless, DNS `frp.<root_domain>`, dashboard HTTPS `tunnels.<root_domain>`, et routage HTTP via Traefik vers des hosts comme `social.<root_domain>`. Ports exposés : `7000/TCP` pour les clients et `7500/TCP` pour le dashboard.  
- Registry : Zot via ingress, PVC, htpasswd optionnel.  
- Init Jobs Postgres/MariaDB (TTL 120s) créent DB/user en `IF NOT EXISTS`; si recréés, n’ajoutent que le manquant.

Règles IA (ne pas oublier)  
- 100% auto-hébergé ; pas de DB managée ; pas de Bitnami.  
- Technologies autorisées : DO, Kubernetes, OpenTofu, Helm, PVC bloc, Spaces/Silo (compatible MinIO/S3).
- Toujours séparer stateful (PVC) et objet (Spaces/Silo).
- Architecture modulaire (infra, data, apps).  
- Postgres par défaut ; MariaDB seulement si requis (WordPress).  
- kubectl OK pour debug ponctuel.

- Domaine additionnel possible via OVH/external-dns: `he8us.be` avec redirect `(www.)he8us.be -> https://fullfrontend.be`.
