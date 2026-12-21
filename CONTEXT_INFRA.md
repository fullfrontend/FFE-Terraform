# CONTEXTE DE L’INFRA (humain)

Public : personnes qui veulent comprendre l’architecture et les règles de la plateforme (au-delà du quickstart du README).

## Objectif et périmètre
- Migrer vers Kubernetes DigitalOcean (DOKS) géré via OpenTofu/Helm pour maîtriser coûts, résilience et état.
- Prod : cluster DOKS. Dev : cluster local (docker-desktop/minikube). Pas de bases managées.
- Diagramme prod : `docs/architecture-prod.png`. Blog post : `INITIAL_BLOG_POST.md`.

## Architecture cible
- Namespaces :  
  - `infra` (Traefik, cert-manager, external-dns, Velero)  
  - `data` (Postgres, MariaDB)  
  - `metrics` (kube-prometheus-stack)  
  - `apps/<app>` (wordpress, n8n, crm, opencloud, analytics, registry)
- Ingress : Traefik en prod, nginx via minikube en dev. Certificats : cert-manager (Let’s Encrypt) en prod. DNS : external-dns (DO).
- Backups : Velero (prod → DO Spaces, dev → Silo sur hostPath). Silo est le fork communautaire maintenu et compatible avec l’API MinIO/S3. Planification 03:00, rétention 30 jours.
- Registry : Zot exposé via ingress `registry.<root_domain>`.
- Interdit : images/charts Bitnami.

## Environnements
- Variables : `APP_ENV=prod|dev`, `TF_VAR_app_env` optionnel pour aligner Terraform.
- Prod : kubeconfig dans `${path.root}/.kube/config` via `doctl ... kubeconfig save ...`. cert-manager + external-dns actifs.
- Dev : kubeconfig `~/.kube/config` (docker-desktop/minikube). cert-manager/external-dns désactivés. Velero utilise Silo local (`./data/<cluster_name>`), compatible avec l’API MinIO/S3.

## Secrets (SOPS/age)
- Générer la clé age (`bin/age-init.sh`), exporter `SOPS_AGE_KEY_FILE` et `SOPS_AGE_RECIPIENTS`.
- Copier/compléter `secrets.tfvars` depuis l’exemple, chiffrer en `secrets.tfvars.enc` via `bin/sops-encrypt.sh ...`.
- Wrapper tofu : `APP_ENV=... ./scripts/tofu-secrets.sh plan|apply` (déchiffre dans un dossier temporaire privé, puis nettoie). Jamais de secrets en clair (tfvars clairs hors git, `.secrets.auto.tfvars` ignoré).

## Stockage
1) Block storage (PVC) pour tout le stateful : Postgres/MariaDB, OpenCloud data/config, wp-content.  
2) Objet (DO Spaces ou Silo, compatible MinIO/S3) pour médias et backups. OpenCloud reste ici en stockage bloc local au namespace, sans S3 câblé.
Ne jamais monter Spaces comme volume POSIX principal.

## Bases de données
- Auto-hébergées (pas de managed DB). Postgres prioritaire ; MariaDB seulement si l’app l’exige (WordPress).
- 1 StatefulSet + 1 PVC par SGBD. Backups vers Spaces/Silo.
- Init Jobs (TTL 120s) créent DB/utilisateur par app en `IF NOT EXISTS`. Si le Job disparaît ou qu’une app est ajoutée, un apply recrée uniquement les bases manquantes.

## Domaines et applications
- Domaine par environnement (défauts : prod `fullfrontend.be`, dev `fullfrontend.kube`). Convention absolue : tout hostname sous `*.staging.fullfrontend.be` est un environnement applicatif DEV et reçoit `APP_ENV=dev`, même si le workload est hébergé sur DOKS pour disposer du DNS et de TLS. Le staging Granges du Tilleul utilise `grangesdutilleul.staging.fullfrontend.be`.
- FQDN : WordPress `<root_domain>` ; n8n `n8n.<root_domain>` + webhooks `webhook.<root_domain>` ; OpenCloud `cloud.<root_domain>` ; Analytics `insights.<root_domain>` ; Sentry `sentry.<root_domain>` ; FRP `frp.<root_domain>` ; dashboard `tunnels.<root_domain>` ; tunnel HTTP `social.<root_domain>` ; Registry `registry.<root_domain>`.
- Redirect dédié : `staging.fullfrontend.be` redirige en 301 vers `https://fullfrontend.be` en conservant le chemin et la query string.
- Règles app :  
  - WordPress : MariaDB + PVC wp-content, plugin S3 optionnel, ingress cert-manager en prod. Le WordPress FFE dispose aussi d’un PVC privé de 1 GiB monté dans `/var/www/ffe-private-guides`, avec `upload_max_filesize` et `post_max_size` réglés à 2 GiB. Le staging Granges du Tilleul réutilise le module de `fullfrontend.be` avec `APP_ENV=dev`, sans S3 ni cache et avec un SMTP dédié optionnel; il est isolé dans son propre namespace, avec base/utilisateur MariaDB, PVC, certificat et sauvegarde Velero dédiés.
  - n8n : Postgres partagé, S3 optionnel, ingress.  
  - CRM (à choisir) : Postgres par défaut, S3 si fichiers.  
  - OpenCloud : OpenCloud en conteneur unique avec LDAP embarqué et PVC config/data.  
  - Analytics (Vince) : ingress dédié, admin bootstrap Helm, PVC data.  
  - FRP : `frps` stateless, Service `LoadBalancer` en prod / `NodePort` en dev, port TCP `7000` pour les clients FRP, dashboard HTTPS via Traefik sur `tunnels.<root_domain>` et tunnels HTTP comme `social.<root_domain>`. D’autres hosts peuvent être ajoutés via `frp_additional_http_hosts`. Pas de Velero nécessaire.  
  - Registry (Zot) : ingress dédié, PVC, htpasswd optionnel.

## DNS
- Migration DNS vers DigitalOcean ; external-dns gère les enregistrements.
- Mail : MX/SPF/DKIM/DMARC gérés dans DO ; réduire les TTL en phase de migration.

## Ajout d’une application (cluster live)
- Créer un module dédié (namespace `apps/<app>`), ingress Traefik, chart non-Bitnami.
- Ajouter les credentials DB dans `postgres_app_credentials` ou `mariadb_app_credentials` (secret généré). Si la DB tourne déjà, créer DB/user manuellement avant déploiement avec les mêmes creds.
- Les FQDN restent dérivés de `root_domain` (pas d’override).

## Priorités de migration
1) Cluster DOKS + infra (Ingress, cert-manager, external-dns)  
2) Postgres (stateful + backups)  
3) MariaDB (si nécessaire)  
4) WordPress  
5) n8n  
6) DNS DigitalOcean  
7) OpenCloud

## Références utiles
- Providers OpenTofu : DigitalOcean / Kubernetes / Helm.  
- Diagramme : `docs/architecture-prod.png`.  
- Blog post : `INITIAL_BLOG_POST.md`.

- Domaine additionnel possible via OVH/external-dns: `he8us.be` avec redirect `(www.)he8us.be -> https://fullfrontend.be`.
