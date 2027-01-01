import subprocess
from pathlib import Path

import yaml


ROOT = Path(__file__).resolve().parents[3]
CHART = ROOT / "helm" / "todo-api"


def render(environment: str) -> list[dict]:
    result = subprocess.run(
        [
            "helm",
            "template",
            "todo-api",
            str(CHART),
            "--namespace",
            f"todo-{environment}",
            "-f",
            str(CHART / f"values-{environment}.yaml"),
        ],
        check=True,
        capture_output=True,
        text=True,
    )
    return [doc for doc in yaml.safe_load_all(result.stdout) if doc]


def test_each_environment_has_tls_probes_hpa_and_network_policies():
    for environment in ("dev", "recette", "prod"):
        docs = render(environment)
        by_kind = {}
        for doc in docs:
            by_kind.setdefault(doc["kind"], []).append(doc)

        assert {"Deployment", "Service", "Ingress", "HorizontalPodAutoscaler",
                "Role", "RoleBinding", "NetworkPolicy", "StatefulSet",
                "ServiceMonitor"} <= by_kind.keys()

        ingress = by_kind["Ingress"][0]
        assert ingress["spec"]["tls"][0]["hosts"] == [
            f"todo-{environment}.example.invalid"
        ]
        deployment = by_kind["Deployment"][0]
        container = deployment["spec"]["template"]["spec"]["containers"][0]
        assert container["readinessProbe"]["httpGet"]["path"] == "/health"
        assert container["livenessProbe"]["httpGet"]["path"] == "/health"
        assert deployment["spec"]["template"]["spec"]["automountServiceAccountToken"] is False
        assert deployment["spec"]["template"]["spec"]["imagePullSecrets"][0]["name"] == "ghcr-pull-secret"


def test_prod_requires_multiple_ready_replicas():
    docs = render("prod")
    hpa = next(doc for doc in docs if doc["kind"] == "HorizontalPodAutoscaler")
    assert hpa["spec"]["minReplicas"] == 2
