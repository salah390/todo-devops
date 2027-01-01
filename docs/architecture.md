# Architecture To-Do DevOps

```mermaid
flowchart LR
  dev[Développeur] -->|push / pull request| gh[GitHub Actions]
  gh --> tests[pytest + couverture]
  gh --> sonar[SonarQube Cloud]
  gh --> leaks[Gitleaks]
  gh --> trivy[Trivy: dépendances + image]
  tests -->|push validé| ghcr[GHCR: image SHA]
  gh -->|recette automatique, si activée| recette
  gh -->|promotion workflow_dispatch + approbation| prod
  gh -->|déploiement dev activé| devns

  subgraph azure[Azure for Students — à créer après accord sur les coûts]
    subgraph vm[VM Ubuntu unique — K3s]
      subgraph devns[Namespace todo-dev]
        ingdev[Ingress TLS] --> svcdev[Service]
        svcdev --> apidev[FastAPI Deployment + HPA]
        apidev --> dbdev[PostgreSQL StatefulSet + PVC]
      end
      subgraph recette[Namespace todo-recette]
        ingrec[Ingress TLS] --> svcrec[Service]
        svcrec --> apirec[FastAPI Deployment + HPA]
        apirec --> dbrec[PostgreSQL StatefulSet + PVC]
      end
      subgraph prod[Namespace todo-prod]
        ingprod[Ingress TLS] --> svcprod[Service]
        svcprod --> apiprod[FastAPI Deployment + HPA]
        apiprod --> dbprod[PostgreSQL StatefulSet + PVC]
      end
      prom[Prometheus + Alertmanager]
      graf[Grafana]
      loki[Loki]
      alloy[Grafana Alloy]
      prom -->|scrape /metrics| apidev
      prom --> graf
      alloy -->|logs| loki
      graf --> loki
    end
    state[Azure Blob remote Terraform state + lease lock]
  end

  tf[Terraform modules] -->|VNet, NSG, VM, disk| azure
  ansible[Ansible idempotent K3s] --> vm
```

Le plan utilise un seul nœud pour réduire le coût, donc ne fournit pas de haute disponibilité du plan de contrôle. Les PVC locaux résident sur le disque de la VM et disparaissent lors de sa destruction. Les namespaces séparent les environnements logiquement mais partagent le nœud, son réseau physique et les ressources.
