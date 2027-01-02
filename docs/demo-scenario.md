# Scénario de démonstration EMSI

Durée visée: 8–10 minutes. Utiliser uniquement des captures réelles; masquer IPs privées, valeurs de Secrets, kubeconfig et clés.

1. **Dashboard et PostgreSQL (1 min)** — ouvrir le dashboard responsive, ajouter/terminer/supprimer une tâche existante, appeler `/health`; montrer `DATABASE_URL` configurée sans révéler le mot de passe.
2. **Image sûre (1 min)** — afficher les stages Docker, le label OCI GHCR, `USER app`, `docker image inspect` et `id` (`uid=10001`, pas root).
3. **CI et publication (2 min)** — ouvrir le dernier run vert, montrer tests/couverture, Sonar, Gitleaks, deux scans Trivy, puis tags SHA/branche dans GHCR.
4. **Infrastructure (1 min)** — montrer Terraform modules et backend Blob; montrer le plan (sans identifiants) et K3s `Ready`. Ne jamais lancer la destruction pendant la soutenance.
5. **Recette/prod (1 min)** — montrer les namespaces Helm, les probes, HPA, TLS, NetworkPolicies et la validation requise de l'Environment `prod`.
6. **Observabilité (2 min)** — ouvrir Grafana, métriques de requêtes/latence, logs Loki; montrer trois règles Prometheus et le message Alertmanager reçu, si le webhook a été testé.
7. **Rollback et coût (1 min)** — montrer le temps réellement mesuré pour `helm rollback` et l'état du budget Azure for Students. Ne pas annoncer 99,5 %, <300 ms ou <5 min comme atteints sans mesures datées.

Captures/notes à préparer: URL du run Actions, rapport de couverture, sortie du scan, `kubectl get` sans Secrets, graphe p95 et taux d'erreurs, alerte de test, chrono rollback et relevé de coût.
