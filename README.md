# EMSI To-Do DevOps

API FastAPI existante, PostgreSQL, images Docker non-root, CI avec contrôles de sécurité, puis K3s/Helm et supervision. Le dashboard web s'appuie sur les mêmes routes CRUD existantes; aucune règle métier supplémentaire n'est ajoutée.

## État de validation

Résultats réellement observés dans cette copie locale:

| État | Contrôle | Résultat |
|---|---|---|
| PASS | Dépendances Python | Dépendances de `requirements.txt` installées dans `.venv`. |
| PASS | Tests applicatifs | Avec PostgreSQL: `4 passed`, couverture `app/main.py` à 100 % (61 instructions); un avertissement de dépréciation Starlette/httpx. |
| PASS | Docker Compose | `docker compose config --quiet` et `docker compose up --build --detach --wait api`; PostgreSQL et API healthy. |
| PASS | API dans Docker | `/health`, `/`, `/static/app.js`, `/static/styles.css`, `/static/favicon.svg` et `/metrics` répondent correctement. Création, liste, modification et suppression HTTP testées contre PostgreSQL; statuts observés: 201, 200 et 204. |
| PASS | Dashboard | La page s'ouvre dans le navigateur et son formulaire utilise l'API existante; un test navigateur a créé puis supprimé sa tâche de validation (201/204). |
| PASS | Utilisateur Docker | UID d'exécution `10001`; l'image déclare l'utilisateur `app`. Le label OCI `org.opencontainers.image.source` pointe vers ce dépôt. |
| PASS | Vérification YAML locale | 10 fichiers YAML hors templates Helm analysés par PyYAML sans erreur. C'est une vérification de syntaxe, pas un rendu ou une validation Kubernetes. |
| PASS | Références d'actions CI | Les 11 références `uses:` du workflow local sont épinglées à un SHA complet de 40 caractères. |
| PASS (historique uniquement) | GitHub Actions/GHCR | Le [run CI #3](https://github.com/salah390/todo-devops/actions/runs/53009359958) sur `d477ca941fb65af98c677440b63164ec815ee12f` a réussi, y compris « Publish scanned image ». Ce run précède les changements locaux non commités. |
| BLOCKED | Terraform | Le CLI Terraform n'est pas installé; `terraform fmt -check` et `terraform validate` n'ont pas été exécutés. |
| BLOCKED | Helm/Kubernetes | Helm n'est pas installé. `kubectl` est présent, mais aucun contexte Kubernetes n'est configuré; aucun manifeste n'a été appliqué. |
| BLOCKED | Ansible | `ansible-playbook --syntax-check` échoue avant de lire le playbook avec `OSError: [WinError 87]` dans l'environnement Windows. La syntaxe Ansible n'est donc pas validée. |
| BLOCKED | Prometheus/Alertmanager | `promtool` et `amtool` ne sont pas installés. Les règles et valeurs passent seulement l'analyse YAML; les règles n'ont pas été évaluées et aucune alerte réelle n'a été envoyée. |
| BLOCKED | Tags GHCR actuels | La lecture anonyme de la liste de tags a répondu HTTP 401. Les tags actuellement disponibles n'ont pas pu être vérifiés; aucun identifiant n'a été utilisé. |
| NOT TESTED | Scans de sécurité locaux | Trivy et Gitleaks ne sont pas installés localement. Les étapes correspondantes du run CI historique ont réussi, mais ce n'est pas un nouveau scan de l'état de travail actuel. |
| NOT TESTED | Azure et déploiement | Aucune ressource Azure créée, aucun déploiement, aucun certificat public, aucun rollback ni aucune notification d'alerte réelle testés. |

Commandes locales testées:

```powershell
docker compose config --quiet
docker compose up --build --detach --wait api
.\.venv\Scripts\python.exe -m pytest -q --cov=app --cov-report=term-missing tests
curl.exe --fail --silent --show-error http://127.0.0.1:8080/health
docker compose exec -T api id -u
```

Le test HTTP CRUD a utilisé `curl.exe --json "@<fichier JSON temporaire>"` depuis PowerShell pour éviter les problèmes de guillemets des arguments natifs Windows; les fichiers temporaires et les tâches de validation ont été nettoyés. `.env` reste ignoré par Git et exclu du contexte Docker. Le signalement « empty reply » n'a pas été reproduit: le port 8000 répond `/health` en 200 mais `/` en 404 (ancien conteneur), tandis que l'API Compose sur le port 8080 répond 200 sur les deux routes. La cause exacte de l'ancien « empty reply » reste non établie.

Le run GitHub ci-dessus valide uniquement le commit distant indiqué; le workflow et les autres fichiers modifiés dans la copie locale n'ont pas été poussés ni exécutés sur GitHub. Aucune ressource cloud n'a été créée et aucun changement n'a été commité ou poussé pendant cette validation.

## Démarrage local

L'accueil de l'API (`/`) sert un tableau de bord responsive, en français, qui utilise les routes CRUD existantes (`/tasks`). Recherche, filtres et compteurs sont côté navigateur; aucune fonctionnalité métier/API n'est ajoutée.

1. Créer un mot de passe local dans `.env` (jamais dans Git):

   ```text
   POSTGRES_PASSWORD=<mot-de-passe-local>
   ```

   `.env` est ignoré par Git et exclu du contexte Docker. Ne pas coller le mot de passe dans une commande enregistrée ou dans un ticket.
2. Démarrer l'API et PostgreSQL dans des conteneurs: `docker compose --env-file .env up -d --build --wait api`.
3. Vérifier l'API et le dashboard: `curl.exe --fail http://127.0.0.1:8080/health` puis ouvrir `http://127.0.0.1:8080/`.
4. Installer les dépendances verrouillées dans `.venv` puis lancer les tests avec PostgreSQL local:

   ```powershell
   py -3.12 -m venv .venv
   .\.venv\Scripts\python.exe -m pip install --only-binary=:all: --require-hashes -r requirements.txt
   $env:DATABASE_URL = "postgresql+psycopg://todo:<mot-de-passe>@127.0.0.1:5432/todo"
   .\.venv\Scripts\python.exe -m pytest -q --cov=app --cov-report=term-missing tests
   ```

   Fournir le mot de passe depuis le `.env` local, en échappant les caractères réservés d'URL; ne pas le committer.

Le compte local PostgreSQL est `todo`; le port est limité à loopback.

## GitHub Actions et GHCR

Le workflow `.github/workflows/ci.yml` s'exécute sur push et pull request. Il lance les tests PostgreSQL avec couverture, SonarQube Cloud, Gitleaks, Trivy (dépendances et image, échec sur CRITICAL), lint/tests Helm et tests de règles Prometheus. La publication GHCR est réservée aux pushes et utilise `GITHUB_TOKEN` avec `packages: write`.

Les Actions tierces sont épinglées à un SHA complet. `SONAR_TOKEN` reste uniquement dans GitHub Secrets. Le label `org.opencontainers.image.source` est ajouté à l'image avant le push pour l'associer au dépôt et permettre l'héritage des permissions GHCR.

Les jobs de déploiement tournent sur un runner self-hosted Linux avec labels `todo-k3s`, `linux`, `x64`, placé sur votre machine d'administration; l'accès à l'API K3s `6443` est limité à son IP publique `/32`. Il faut laisser ce runner connecté et définir `KUBECONFIG` ainsi que `APP_DOMAIN_SUFFIX` dans chacun des GitHub Environments `dev`, `recette`, `prod`. Le kubeconfig contient un certificat admin: utiliser uniquement un runner de confiance et protéger `main` contre les pushes directs. Après chaque recréation de VM, vérifier sa nouvelle IP, régénérer le kubeconfig puis actualiser le suffixe `sslip.io`. Les jobs `dev` et `recette` ne s'activent qu'avec `DEPLOY_DEV=true` et `DEPLOY_RECETTE=true`. Pour `prod`, ajouter un approbateur requis dans Settings → Environments; la promotion se lance via `workflow_dispatch` avec `promote_prod=true` depuis `main`.

## Azure for Students, Terraform et K3s

Le code IaC vise un seul serveur Ubuntu avec K3s pour limiter le coût par rapport à un cluster Kubernetes managé. Il comprend un réseau/NSG, VM, disque OS, stockage d'état Azure Blob en LRS (verrouillage d'état par lease Azure), et les modules Terraform. L'API K3s est filtrée sur l'IP d'administration donnée, jamais ouverte à Internet entier. La taille par défaut `Standard_B2ms` est une hypothèse de capacité pour les trois environnements et la supervision, pas une promesse de gratuité ou de disponibilité.

**Aucune ressource n'est créée par le dépôt ou le CI.** Vérifier les crédits, le SKU, le quota, les coûts du disque/IP et la région autorisée par le compte avant l'initialisation du backend. Le stockage d'état lui-même peut coûter. Le script exige un indicateur explicite, affiche le plan puis demande `CREATE`.

Depuis Ubuntu/WSL, après installation des outils Terraform, Azure CLI, Ansible et `kubectl`:

1. S'authentifier avec Azure CLI et sélectionner explicitement le bon abonnement.
2. Choisir une région autorisée et un nom de Storage Account globalement unique.
3. Créer uniquement le backend distant:

   ```bash
   bash infra/azure/initialize-state.sh \
     --subscription-id '<ID-abonnement>' \
     --location '<region-verifiee>' \
     --name-prefix tododevops \
     --storage-account-name '<nom-unique>' \
     --confirm-cloud-resources
   ```

4. Copier `infra/terraform/dev/terraform.tfvars.example` vers `dev.tfvars` et remplacer les valeurs: région vérifiée, CIDR public admin en `/32`, clé SSH publique et SKU disponible. Les `.tfvars`, backend local et plans sont exclus de Git.
5. Après avoir vérifié le plan et le crédit, créer/recréer l'environnement:

   ```bash
   bash infra/azure/recreate.sh --private-key '<chemin-cle-privee-hors-depot>' --confirm-destroy
   ```

   Le script affiche le plan de destruction, puis exige de taper `DESTROY`. Il détruit uniquement le groupe de ressources applicatif et le recrée, puis Ansible installe K3s. Les données PostgreSQL/PVC locales au nœud sont perdues lors de cette destruction; exporter ce qui doit être conservé avant.

La création du backend attribue au compte Azure courant le rôle `Storage Blob Data Contributor`; il faut les droits Azure IAM suffisants. Les deux scripts ne doivent pas être lancés tant que l'abonnement, le coût et les valeurs ne sont pas confirmés. Le backend de state, dans son propre groupe de ressources, n'est pas détruit par `recreate.sh`.

## Namespaces, Helm, TLS et secrets

Le chart `helm/todo-api` crée Deployment, Service, Ingress TLS, ConfigMap, ServiceAccounts/RBAC à portée namespace, HPA, sondes HTTP, NetworkPolicies, ServiceMonitor et PostgreSQL StatefulSet avec PVC local. Installer séparément dans `todo-dev`, `todo-recette` et `todo-prod` avec les fichiers de valeurs correspondants. Les commandes de recette/prod et la procédure de rollback sont dans [`docs/deployment.md`](docs/deployment.md).

Après création du cluster, `infra/kubernetes/prepare-secrets.sh` crée de façon interactive les namespaces et Secrets Kubernetes pour la base, GHCR, Grafana, Slack et les certificats TLS de démo. Les valeurs sont masquées ou générées localement; elles ne sont ni affichées ni écrites dans le dépôt. Il faut un PAT classic GHCR `read:packages` uniquement si le package est privé, et un webhook entrant Slack. Ne pas transmettre ces valeurs dans le chat.

Les certificats préparés pour `sslip.io` sont auto-signés et expirent après 90 jours: HTTPS est chiffré mais les navigateurs afficheront un avertissement. Pour une présentation publique, remplacer par un certificat d'une AC de confiance et un nom DNS contrôlé. Aucune inscription DNS ni aucun paiement n'est effectué ici.

## Prometheus, Grafana, Loki, Alertmanager

`helm/monitoring` utilise des charts upstream verrouillés pour kube-prometheus-stack, Loki et Alloy. Prometheus scrape l'endpoint `/metrics`; Grafana reçoit les sources Prometheus et Loki; Alloy expédie les logs conteneur. Les règles suivent les métriques de disponibilité, taux 5xx et p95 > 300 ms, avec test `promtool` en CI. Alertmanager utilise le Secret Slack créé localement.

Les tests de règles vérifient les expressions d'alerte avec séries synthétiques; cela ne prouve pas qu'un vrai cluster a envoyé un message Slack. Ce test réel doit être fait après déploiement et configuration du webhook.

## Protection de `main`

Configurer dans GitHub Settings → Rules → Rulesets une règle ciblant `main`: interdire suppression et force-push, exiger une pull request, et rendre obligatoire le check `verify-and-publish`. Configurer aussi les approbateurs requis de l'Environment `prod`. Ces réglages nécessitent les droits de propriétaire du dépôt et ne sont pas modifiables depuis les fichiers du projet.

## Livrables EMSI

- [Architecture](docs/architecture.md)
- [Installation et exploitation](docs/deployment.md)
- [Plan du rapport](docs/report-outline.md)
- [Scénario de démonstration](docs/demo-scenario.md)
