<h1 align="center">FFE Terraform</h1>

<p align="center">
  <b><i>Déploiement complet d’une stack Kubernetes via OpenTofu/Helm</i></b><br />
  <b>🌐 <a href="https://fullfrontend.be">fullfrontend.be</a></b><br />
</p>

---

#### Contents

- **[About](#about)**
  - [Stack Overview](#stack-overview)
  - [Environments](#environments)
  - [Domains](#domains)
- **[Usage](#usage)**
  - [Prerequisites](#prerequisites)
  - [Secrets](#secrets)
  - [Quick Start](#quick-start)
  - [Configuration](#configuration)
- **[Modules](#modules)**
  - [Apps](#apps)
  - [Observability](#observability)
  - [Platform Security](#platform-security)
- **[License](#license)**
- **[Security](#security)**

---

## About
Stack Kubernetes complète, gérée en Infrastructure-as-Code avec OpenTofu + Helm. Le repo est conçu pour rester simple à opérer et 100% auto-hébergé (pas de services managés, pas de Bitnami).

### Stack Overview
- Ingress: Traefik en prod, nginx en dev (minikube)
- TLS: cert-manager (prod)
- DNS: external-dns (prod)
- Backups: Velero (prod: DO Spaces, dev: Silo, the maintained MinIO-compatible fork)
- Data: Postgres + MariaDB (stateful en PVC)

### Environments
- **prod**: DOKS, kubeconfig dans `./.kube/config`, cert-manager & external-dns actifs
- **dev**: cluster local (`~/.kube/config`), cert-manager & external-dns désactivés

### Domains
- Prod: `root_domain_prod` (défaut `fullfrontend.be`)
- Dev: `root_domain_dev` (défaut `fullfrontend.kube`)
- FQDN principaux dérivés de `root_domain`, avec les exceptions de staging indiquées :
  - WordPress: `<root_domain>`
  - WordPress Granges du Tilleul (staging): `grangesdutilleul.staging.fullfrontend.be`
  - Redirect staging: `staging.fullfrontend.be` → `https://fullfrontend.be`
  - n8n: `n8n.<root_domain>` + `webhook.<root_domain>`
  - Analytics: `insights.<root_domain>`
  - Sentry: `sentry.<root_domain>`
  - FRP server: `frp.<root_domain>` + dashboard `tunnels.<root_domain>` + tunnel HTTP `social.<root_domain>`
  - Registry: `registry.<root_domain>`
  - OpenCloud: `cloud.<root_domain>`

## Usage

### Prerequisites
- `age` et `sops`
- `tofu` (testé avec 1.13.12), `helm`, `kubectl`, `jq`
- `doctl` (prod)
- Exports requis: `SOPS_AGE_KEY_FILE`, `SOPS_AGE_RECIPIENTS`, `APP_ENV=dev|prod`

### Secrets
1. Générer la clé age: `bin/age-init.sh` puis exporter les variables.
2. Copier l’exemple: `cp secrets.tfvars.example secrets.tfvars` et remplir.
3. Chiffrer: `bin/sops-encrypt.sh secrets.tfvars secrets.tfvars.enc`.
4. Utiliser le wrapper tofu: `APP_ENV=... ./scripts/tofu-secrets.sh plan|apply`.

### Quick Start
1) `export APP_ENV=dev` (ou `prod`) et `export TF_VAR_app_env=$APP_ENV` si besoin.
2) `scripts/tofu-secrets.sh init` dans un clone sans état local, puis `scripts/tofu-secrets.sh state list` pour contrôler l’environnement. Voir [SECURITY.md](SECURITY.md).
3) Prod (cluster absent): `APP_ENV=prod ./scripts/tofu-secrets.sh apply -target=module.doks-cluster`.
4) Prod: récupérer le kubeconfig DO dans `./.kube/config` via `doctl kubernetes cluster kubeconfig save ...`.
5) Déployer: `APP_ENV=... ./scripts/tofu-secrets.sh apply` (ou `plan`).
6) Dev: minikube installe l’ingress nginx via la commande de launch.

### Configuration
Principaux toggles:
- `app_env`: `prod` / `dev`
- `enable_tls`: active TLS + redirect HTTPS
- `enable_velero`: backups Velero

Docs utiles:
- Contexte infra: [CONTEXT_INFRA.md](CONTEXT_INFRA.md)
- Règles IA: [docs/CONTEXT.md](docs/CONTEXT.md)
- Blog post: [INITIAL_BLOG_POST.md](INITIAL_BLOG_POST.md)

## Modules

### Apps
- WordPress (MariaDB + PVC principal, plus PVC privé de 1 GiB monté dans `/var/www/ffe-private-guides`, uploads PHP limités à 2 GiB)
- WordPress Granges du Tilleul en staging (même socle que `fullfrontend.be`, avec `APP_ENV=dev`, sans S3 ni cache, et SMTP dédié optionnel)

Convention : tout hostname sous `*.staging.fullfrontend.be` est un environnement applicatif DEV et doit recevoir `APP_ENV=dev`. Ces workloads peuvent être hébergés sur le cluster public DOKS pour bénéficier du DNS et de TLS sans devenir des environnements applicatifs de production.
- n8n (Postgres + Redis optionnel)
- Twenty CRM (optionnel)
- Analytics (Vince)
- Sentry (optionnel)
- FRP server (optionnel)
  Usage cible: `frpc` tourne sur le NAS et publie `social.<root_domain>` ainsi que d’autres tunnels HTTP
- OpenCloud (optionnel)
- Registry (Zot)

### Observability

| `enable_monitoring` | `enable_monitoring_grafana` | Services actifs |
|---|---|---|
| `true` | `false` | Prometheus et ses collecteurs |
| `true` | `true` | Prometheus, collecteurs et Grafana |
| `false` | Indifférent | Aucun. OpenTofu supprime le module et son namespace. |

Pour arrêter Grafana seul, laisser `enable_monitoring = true`. Avec
`enable_monitoring_grafana = false`, Grafana passe à zéro réplique. Son Service,
son Ingress et son ServiceMonitor sont désactivés. Le volume de 2 Gi reste
provisionné et facturable. Sans pod pour le monter, Velero ne peut pas en
faire une nouvelle sauvegarde de fichiers. Remettre le flag à `true` pour
retrouver Grafana et ses données.

Dans les fichiers de variables locaux, renommer `n8n_enable_redis` en
`enable_n8n_redis` en conservant la valeur existante.

- Dashboards: [grafana/dashboards/](grafana/dashboards/)

#### Espace disque des PVC

Depuis la racine du dépôt, lancer `bin/pvc-usage.py` (Python 3 et kubectl, option `--kubeconfig` pour changer de cluster).
La commande utilise le proxy de l’API Kubernetes pour interroger Prometheus sans Grafana. Elle affiche tous les PVC par espace indisponible décroissant, réserve du système de fichiers comprise. Un PVC lié sans pod actif est marqué `IDLE`. Sa capacité libre est inconnue.

- Code 0 si aucun seuil n’est dépassé, 1 si moins de 20 % sont libres ou si la requête échoue, 2 si moins de 10 % sont libres, si un PVC actif est sans mesure ou si un PVC est non lié.
- Après application du module monitoring, consulter aussi la page Alerts de Prometheus via `kubectl --kubeconfig .kube/config -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090` puis [localhost](http://localhost:9090/alerts). Filtrer sur PVC. Alertmanager est désactivé, aucune notification externe n’est envoyée.
- Les règles signalent moins de 20 % libres pendant 10 min, moins de 10 % pendant 2 min, ou une absence de mesure sur un PVC de pod Running pendant 15 min. Une projection sur les six dernières heures signale une saturation sous 24 h si moins de 40 % restent libres, avec au moins 60 mesures et 15 min de confirmation.
- En cas d’alerte, identifier les écritures, contrôler la sauvegarde et préparer l’extension du PVC dans OpenTofu. Vérifier la capacité après application. Aucune extension ni suppression automatique.
- Si Grafana est réactivé, réimporter `grafana/dashboards/infra-apps-health.json` après application des règles. Tester les règles avec `promtool test rules tests/pvc-rules.test.yaml`.


### Platform Security
- TLS via cert-manager en prod
- Secrets chiffrés (SOPS/age)

## License
Tout le dépôt est sous WTFPL (`LICENSE`). Aucune garantie ni support.

## Security
Pour signaler une vulnérabilité, suivre [SECURITY.md](SECURITY.md). Pas de secrets ni données sensibles dans les issues/PR.

- Domaine additionnel possible via OVH/external-dns: `he8us.be` avec redirect `(www.)he8us.be -> https://fullfrontend.be`.
