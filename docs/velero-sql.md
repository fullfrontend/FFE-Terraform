# Exports SQL dans la sauvegarde Velero

La tâche existante `velero-db` du namespace `infra` démarre à 03 h UTC. Un hook par pod de base crée un export logique avant la copie des fichiers par Velero. Les données restent sur le volume existant, puis sont copiées par Kopia. La rétention Velero reste de 30 jours.

| Pod dans data | Export dans le conteneur | Format |
| --- | --- | --- |
| postgres-0 | /var/lib/postgresql/data/.velero.sql.gz | pg_dumpall, bases et rôles |
| mariadb-0 | /var/lib/mysql/.velero.sql.gz | mariadb-dump, toutes les bases, routines, événements et déclencheurs |

Les exports utilisent les variables déjà montées dans chaque conteneur. Ils peuvent contenir des données personnelles et des empreintes de mots de passe. Ne pas les intégrer au dépôt. L’export PostgreSQL est cohérent par base. La transaction MariaDB protège les tables transactionnelles. Éviter les migrations de schéma pendant cette fenêtre. Les applications et les deux moteurs ne partagent pas un point de restauration atomique.

Le hook refuse de démarrer sous 512 Mio libres et limite le nouveau fichier à la moitié de la place restante. Le dernier export valide est remplacé seulement après succès du pipeline et de gzip. Chaque hook a dix minutes. Une erreur remonte à Velero. Les copies complètes hors de ce planning peuvent contenir l’export de la nuit précédente.

## Vérification après application manuelle

Les hooks ciblent les pods des StatefulSets PostgreSQL et MariaDB. Le label `statefulset.kubernetes.io/pod-name` exclut les jobs d’initialisation qui partagent le label `app`. Un pod absent ne déclenche aucun hook. Après la première exécution, vérifier deux hooks réussis et les copies des deux volumes, puis la date et l’intégrité des exports.

```bash
export KUBECONFIG="$PWD/.kube/config"
kubectl -n data get pods -l 'app in (postgres,mariadb),statefulset.kubernetes.io/pod-name'
kubectl -n infra get backups.velero.io -l velero.io/schedule-name=velero-db --sort-by=.metadata.creationTimestamp
kubectl -n data exec postgres-0 -- sh -ec 'ls -l /var/lib/postgresql/data/.velero.sql.gz && gzip -t /var/lib/postgresql/data/.velero.sql.gz'
kubectl -n data exec mariadb-0 -- sh -ec 'ls -l /var/lib/mysql/.velero.sql.gz && gzip -t /var/lib/mysql/.velero.sql.gz'
```

Pour valider la restauration, restaurer les volumes dans un environnement isolé sans exposition réseau. Lire l’archive depuis un montage en lecture seule. Importer le SQL dans un moteur vierge de même version avec le client psql ou mariadb. Tenir compte des rôles préexistants, vérifier les erreurs et comparer les bases, tables et comptes. Ne jamais injecter directement un dump complet dans le serveur de production.

Le test local `bash tests/velero-dump.sh` simule le succès, la panne du moteur et le manque de place.
