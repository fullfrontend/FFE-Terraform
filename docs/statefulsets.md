# Migrer les volumes DigitalOcean un service à la fois

Garder cette PR en brouillon pendant les bascules. Intégrer d’abord les changements de surveillance de master dans la branche. Utiliser le répertoire de production avec son état OpenTofu courant, le contexte .kube/config et les clés SOPS habituelles. Suspendre les autres déploiements, les tâches qui écrivent sur ces disques et les applications automatiques de master jusqu’à la fin. Un apply global pourrait démarrer les nouveaux pods avant la disparition des anciens. Prévoir une interruption par service.

| Étape | Argument | Namespace | Deployment puis StatefulSet | PVC à conserver |
|---|---|---|---|---|
| 1 | staging | grangesdutilleul-stage | wordpress | wordpress-content |
| 2 | vince | analytics | vince | analytics-data |
| 3 | wordpress | ffe-website | wordpress | wordpress-content, wordpress-private-guides |
| 4 | twenty | twenty | twenty | twenty-data |
| 5 | opencloud | opencloud | opencloud | opencloud-data, opencloud-config |
| 6 | n8n | n8n | n8n | n8n-main-persistence |

Chaque plan natif remplace un Deployment par un StatefulSet à une réplique et ajoute un service sans IP. Les services applicatifs sont conservés. Pour n8n, le plan met à jour la release Helm en place. Le script de post-rendu nécessite kubectl avec Kustomize et adapte le chart 1.24.43 pour réutiliser le PVC autonome. Contrôler ce rendu à chaque changement de chart. Conserver la révision Helm précédente.

## Exemple pour le staging

1. Vérifier la dernière sauvegarde Velero, les sauvegardes des bases, la disponibilité disque et les restaurations avant de couper le trafic. Noter les UID des PVC et les noms des PV imprimés par le script. Contrôler la cible et les actions. Une prévisualisation ne conserve aucun plan.

```bash
export APP_ENV=prod
export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"
bin/plan-statefulset.sh staging
```

2. Pendant la fenêtre de maintenance, arrêter les écritures. Adapter les trois paramètres à chaque ligne du tableau. Attendre la fin du pod et la libération du disque. En cas de blocage, inspecter les événements et les VolumeAttachments sans forcer le détachement.

```bash
step=staging
ns=grangesdutilleul-stage
app=wordpress
kubectl --kubeconfig .kube/config -n "$ns" scale deployment/"$app" --replicas=0
kubectl --kubeconfig .kube/config -n "$ns" get pods
bin/plan-statefulset.sh "$step" --save
```

3. Le script refuse la sauvegarde si le Deployment tourne encore ou si un pod actif référence le PVC. Le fichier privé contient des secrets. Remplacer le chemin ci-dessous par celui affiché. Examiner le plan localement. Les deux jobs d’initialisation SQL et le remplacement du null_resource de l’émetteur ACME peuvent apparaître par dépendance. Vérifier leurs effets avant chaque validation. Interrompre en cas de changement de disque, d’action inattendue ou de doute. Un apply de plan enregistré démarre sans confirmation supplémentaire.

```bash
plan=/chemin/du/plan
scripts/tofu-secrets.sh show "$plan"
```

4. Uniquement après validation manuelle, appliquer et contrôler la réutilisation des volumes.

```bash
scripts/tofu-secrets.sh apply "$plan"
kubectl --kubeconfig .kube/config -n "$ns" rollout status statefulset/"$app" --timeout=25m
kubectl --kubeconfig .kube/config -n "$ns" get pvc -o custom-columns=NAME:.metadata.name,UID:.metadata.uid,PV:.spec.volumeName,STATUS:.status.phase
kubectl --kubeconfig .kube/config -n "$ns" get pods,svc,endpointslices
```

Supprimer le fichier de plan privé après usage. Vérifier le routage HTTPS, la lecture et l’écriture applicatives, les journaux, les métriques et la sauvegarde avant de passer à la suite. Pour n8n vérifier aussi les workflows et webhooks. Refaire un plan frais par service. À la fin examiner un plan complet avant de fusionner la branche et de reprendre les déploiements.

## Retour arrière

Si aucun changement OpenTofu n’a démarré et que le Deployment est seul présent, le remettre à une réplique. Après un changement partiel, inspecter les deux contrôleurs et, pour n8n, l’historique Helm car une restauration automatique peut avoir eu lieu. Arrêter les écritures, réduire le nouveau StatefulSet à zéro et attendre la fin des pods. Ne jamais supprimer de PVC ni de PV. Restaurer le code précédent du module dans une branche temporaire et examiner un plan ciblé sur la seule instance affectée, notamment pour le module WordPress partagé. Réappliquer manuellement après contrôle de l’état et de la libération des volumes. Vérifier les UID, les données et le service avant de reprendre.
