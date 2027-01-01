# Plan du rapport EMSI

1. **Contexte et objectifs** — API existante, cahier des charges, contraintes de coût étudiant et absence de changement métier.
2. **Architecture** — schéma [architecture.md](architecture.md), flux GitHub → CI → GHCR → K3s, séparation namespaces.
3. **Conteneurisation** — étapes Docker, dépendances verrouillées/hachées, image non-root et exclusion de secrets.
4. **CI/CD et sécurité** — tests PostgreSQL/couverture, SonarCloud, Gitleaks, Trivy, politique d'échec CRITICAL, image GHCR liée au repo, déploiement progressif et approbation prod.
5. **Infrastructure as Code** — modules Terraform, VNet/NSG, VM/disque, Blob state et verrouillage par lease, garde-fous contre destruction accidentelle.
6. **Configuration management** — tâches Ansible K3s idempotentes, checksum et validation `Ready`.
7. **Kubernetes/Helm** — namespaces, Deployments/StatefulSets, Services, Ingress TLS, ConfigMaps/Secrets, probes, HPA, RBAC et NetworkPolicies.
8. **Observabilité** — métriques HTTP, Prometheus/Grafana, logs Loki/Alloy, routage Alertmanager, règles d'alertes et tests.
9. **Validation mesurée** — logs des runs CI, résultats des tests, couverture, checksums/build, latence p95, taux d'erreurs, disponibilité, chronométrage rollback et coût réellement consommé.
10. **Limites et risques** — nœud unique, auto-signé en démo, stockage de données local au disque VM, dépendance aux crédits/quota et secrets gérés hors Git.
11. **Conclusion et améliorations** — HA/backup/rétention, certificats d'AC, politiques d'accès et budgets, uniquement si les ressources le permettent.

Joindre des captures horodatées des résultats réellement observés. Distinguer clairement les tests locaux, les tests CI GitHub et les mesures sur le cluster; ne pas présenter une cible théorique comme un résultat atteint.
