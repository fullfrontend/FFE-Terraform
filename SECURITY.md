# Security Policy

- Signalement : ouvrir une issue en la taguant "security" sans inclure de secrets ni données sensibles. Fournir l’environnement (`APP_ENV`), les versions et étapes de reproduction.
- Communication : si des détails sensibles sont nécessaires, demandez un canal privé dans l’issue.
- Corrections : proposer des PR sans divulguer de secrets ; les secrets doivent rester gérés via SOPS/age ou variables d’environnement.

## État et plans locaux

Utiliser `umask 077` avant toute commande OpenTofu directe. Pour les plans et les applications, le script `scripts/tofu-secrets.sh` fixe ce masque, protège les fichiers locaux existants et utilise un fichier de variables temporaire distinct par invocation. Le fichier chiffré est obligatoire pour générer un plan. Le script refuse de travailler en présence d’un ancien `.secrets.auto.tfvars`. Inspecter ce fichier hors Git avant de le déplacer.

Garder les plans privés, même après application. Les supprimer dès qu’ils ne sont plus utiles. Ne jamais joindre un plan, un export JSON ou une copie d’état à une PR.

## État distant

Le Space privé `tofu-state-ffe` à Francfort conserve les versions de l’état. Le verrou natif S3 protège les opérations concurrentes. OpenTofu impose le chiffrement AES-GCM de l’état et des plans. Le fichier `backend.enc.json` contient les identifiants Spaces dédiés et la phrase secrète sous SOPS. Conserver la clé privée Age séparément. Ne pas régénérer la phrase secrète lors d’une rotation des accès S3.

Utiliser un répertoire distinct par environnement. La clé de production est `prod/terraform.tfstate`. Ne pas initialiser un clone contenant un ancien état local. Après un clonage propre, définir `APP_ENV=prod`, exécuter `scripts/tofu-secrets.sh init`, puis contrôler `scripts/tofu-secrets.sh state list` avant tout plan. Si la liste est vide en production, arrêter immédiatement.

Pour restaurer, suspendre les opérations concurrentes, récupérer la version voulue dans un emplacement isolé et conserver la version courante. Vérifier la décryption, la lignée, le numéro de série et les ressources dans une copie avec une clé S3 de test distincte avant toute intervention sur la clé active. Ne pas forcer une réécriture sur la production ni supprimer un verrou sans avoir identifié son propriétaire.
