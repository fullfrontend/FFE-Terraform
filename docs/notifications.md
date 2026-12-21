# Notifications de stockage en production

Alertmanager envoie au contact ACME les alertes portant le label `team=ffe-storage` et leurs résolutions. Les autres alertes restent consultables dans Prometheus. Un avertissement PVC est inhibé si le même volume est déjà en état critique. Les rappels sont espacés de six heures. Grafana est indépendant.

La configuration utilise le SMTP authentifié STARTTLS existant, dans le Secret Kubernetes `ffe-storage-alertmanager`. Éviter de partager le Secret, un plan ou l’état déchiffré. Le stockage d’Alertmanager est temporaire, donc un redémarrage peut entraîner un rappel supplémentaire ou perdre un silence.

Les règles suivent la capacité des PVC, les échecs Velero, les sauvegardes partielles, les échecs de validation et un délai de 30 h sans succès. Elles signalent aussi les métriques absentes pour une tâche attendue après 30 min ou pour le service Velero après 15 min. Les sauvegardes à la demande sans planning et celles de Stalwart hors Kubernetes sont exclues. Une panne complète du cluster ou du relais SMTP peut empêcher tout envoi.

## Vérification après application

```bash
export KUBECONFIG="$PWD/.kube/config"
kubectl -n monitoring get alertmanager,pods
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090
```

Dans Prometheus, contrôler `up{namespace="infra",service="velero"}`, le nombre de séries `velero_backup_last_successful_timestamp{schedule!=""}`, et `prometheus_notifications_alertmanagers_discovered`. Consulter `alertmanager_notifications_failed_total` après les premiers envois. La vérification locale des règles se fait avec `promtool test rules tests/*.test.yaml`.
