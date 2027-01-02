# Guide d'installation et d'exploitation

## Pré-requis

- Docker, Python 3.12 et Compose pour le développement local.
- Ubuntu/WSL avec Terraform, Azure CLI, Ansible, `kubectl`, Helm et OpenSSL pour l'environnement cloud.
- Abonnement Azure for Students actif avec crédits suffisants et SKU/région autorisés.
- Clé SSH (clé privée hors dépôt) et son empreinte/fichier protégé.
- GitHub: `SONAR_TOKEN`, package GHCR lié au dépôt; pour les déploiements, runner Linux self-hosted de confiance portant le label `todo-k3s`, ainsi que les secrets d'environnement et variables précisées dans le README.

Ne pas committer `.env`, `.tfvars`, `backend.hcl`, kubeconfig, clé privée SSH, PAT GHCR, mot de passe Grafana, URL Slack ou certificats privés.

## Planifier et créer l'infrastructure

1. Vérifier l'abonnement courant (`az account show`), quota, région et prix réels de la VM/disque/IP/stockage. Ne pas se fier à la seule appellation « Student » pour supposer qu'un service ne consomme aucun crédit. L'accès doit pouvoir attribuer `Storage Blob Data Contributor` au compte de déploiement.
2. Exécuter `infra/azure/initialize-state.sh` uniquement après validation du crédit. Le bootstrap affiche son plan et exige une confirmation avant de créer le groupe et le Storage Account LRS.
3. Renseigner localement `infra/terraform/dev/dev.tfvars` depuis l'exemple. Le `admin_source_cidr` doit être votre IP publique `/32`; la clé est la clé publique uniquement.
4. Lancer `infra/azure/recreate.sh` avec `--confirm-destroy`, vérifier le plan affiché et taper exactement `DESTROY`. Ce script supprime les ressources applicatives et les recrée, puis exécute Ansible. N'inclut jamais le groupe contenant le remote state.
5. Résultat attendu à confirmer dans Azure et `kubectl get nodes`: VM publique, accès SSH et K3s API limités au CIDR fourni, K3s nœud `Ready`. Le script n'exécute pas de plan Terraform sans impact.

## Préparer les namespaces et Secrets

Après que le nœud K3s soit prêt et que `kubectl` utilise le kubeconfig du cluster, lancer:

```bash
bash infra/kubernetes/prepare-secrets.sh
```

Le script demande `PREPARE`, un PAT classic GHCR avec `read:packages`, puis un webhook Slack (saisie masquée). Il génère les mots de passe DB/Grafana et des certificats TLS auto-signés localement, et les envoie directement à Kubernetes. Il nettoie ensuite ses fichiers temporaires. Ne pas activer les logs de shell (`set -x`) pendant cette opération.

Les hôtes de démo sont `todo-dev.<IP>.sslip.io`, `todo-recette.<IP>.sslip.io`, `todo-prod.<IP>.sslip.io`. Le certificat de démo est auto-signé; pour une chaîne de confiance, obtenir un domaine et un certificat émis par une AC, sans stocker la clé dans Git.

## Runner GitHub self-hosted

Pour que les jobs de déploiement puissent joindre l'API K3s sans ouvrir le port 6443 à Internet, inscrire un runner GitHub de confiance sur la machine d'administration avec les labels `todo-k3s`, `linux`, `x64`. L'IP publique de cette machine doit correspondre au CIDR `/32` autorisé dans le NSG. Depuis le nœud K3s, exporter le kubeconfig avec `sudo k3s kubectl config view --raw --minify`, remplacer le serveur `127.0.0.1` par `https://<IP-publique-VM>:6443`, puis stocker le résultat comme secret `KUBECONFIG` dans chaque GitHub Environment. Le certificat TLS K3s est généré avec cette IP comme SAN. Traiter ce kubeconfig comme une clé cluster-admin: runner dédié, environnement `prod` avec approbateur et branche `main` protégée.

## Installer les charts

```bash
helm dependency build helm/monitoring
helm upgrade --install monitoring helm/monitoring \
  --namespace monitoring --create-namespace \
  --wait --atomic --timeout 10m

for env in dev recette prod; do
  kubectl create namespace "todo-$env" --dry-run=client -o yaml | kubectl apply -f -
done

helm upgrade --install todo-api helm/todo-api \
  --namespace todo-dev --create-namespace \
  --values helm/todo-api/values-dev.yaml \
  --set-string ingress.host="todo-dev.<IP>.sslip.io" \
  --set-string image.tag=sha-d477ca9 \
  --wait --atomic --timeout 5m
```

Répéter la commande API avec `todo-recette`/`values-recette.yaml` et `todo-prod`/`values-prod.yaml`. Remplacer `<IP>` par l'IP de sortie Terraform. Chaque namespace doit déjà avoir les Secrets nommés dans le chart.

Vérifier:

```bash
kubectl get pods,svc,ingress,hpa,pvc,networkpolicy -n todo-recette
kubectl rollout status deployment/todo-api-todo-api -n todo-recette --timeout=5m
curl -k "https://todo-recette.<IP>.sslip.io/health"
```

L'option `-k` n'est acceptable que pour le certificat auto-signé de démonstration.

## Rollback

Avant le changement:

```bash
helm history todo-api -n todo-recette
```

Retour à la dernière version connue:

```bash
helm rollback todo-api 0 -n todo-recette --wait --timeout 5m
```

Remplacer `0` par le numéro de révision précédent. `helm upgrade --atomic --wait --timeout 5m` restaure automatiquement la release si le rollout ne devient pas prêt. Le temps de rollback réel doit être chronométré sur le cluster; il n'est pas déclaré validé tant que cette mesure n'a pas été faite.

## Supervision et essais des alertes

- Grafana: dashboard Kubernetes et source Loki créée par la chart.
- Prometheus: ServiceMonitor des pods FastAPI sur `/metrics`.
- Alertmanager: route Slack, Secret fourni lors de la préparation.
- Règles: aucune réplique disponible, erreurs 5xx >5 %, p95 >300 ms, absence de scrape.
- CI exécute les tests `promtool` avec séries synthétiques pour les trois alertes principales. Après installation, vérifier aussi `kubectl -n monitoring get prometheusrules`, `Prometheus → Alerts` et la réception du message Slack.

