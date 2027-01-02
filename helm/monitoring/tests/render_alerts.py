import subprocess
from pathlib import Path

import yaml


ROOT = Path(__file__).resolve().parents[3]
CHART = ROOT / "helm" / "monitoring"


def test_monitoring_chart_contains_three_service_objectives_and_alertmanager():
    rendered = subprocess.run(
        [
            "helm",
            "template",
            "monitoring",
            str(CHART),
            "--namespace",
            "monitoring",
            "--skip-tests",
        ],
        check=True,
        capture_output=True,
        text=True,
    )
    docs = [doc for doc in yaml.safe_load_all(rendered.stdout) if doc]
    rules = next(doc for doc in docs if doc.get("kind") == "PrometheusRule"
                 and doc.get("metadata", {}).get("name") == "todo-api-alerts")
    alerts = {
        rule["alert"]: rule
        for group in rules["spec"]["groups"]
        for rule in group["rules"]
    }

    assert {"TodoApiUnavailable", "TodoApiHighErrorRate",
            "TodoApiHighLatency", "TodoApiScrapeMissing"} <= alerts.keys()
    assert alerts["TodoApiHighLatency"]["for"] == "2m"
    assert "0.3" in alerts["TodoApiHighLatency"]["expr"]
    assert alerts["TodoApiHighErrorRate"]["for"] == "2m"
