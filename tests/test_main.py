from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_dashboard_serves_the_task_interface_and_assets():
    page = client.get("/")
    assert page.status_code == 200
    assert "Taskflow" in page.text

    script = client.get("/static/app.js")
    stylesheet = client.get("/static/styles.css")
    assert script.status_code == stylesheet.status_code == 200
    assert "fetch(path" in script.text
    assert ".app-shell" in stylesheet.text


def test_prometheus_metrics_include_request_count_and_latency():
    client.get("/health")
    response = client.get("/metrics")

    assert response.status_code == 200
    assert "http_requests_total" in response.text
    assert "http_request_duration_seconds_bucket" in response.text


def test_task_lifecycle():
    created = client.post("/tasks", json={"title": "Apprendre Docker"})
    assert created.status_code == 201
    task_id = created.json()["id"]

    updated = client.put(f"/tasks/{task_id}", json={"title": "Docker", "done": True})
    assert updated.json()["done"] is True

    assert any(t["id"] == task_id for t in client.get("/tasks").json())
    assert client.delete(f"/tasks/{task_id}").status_code == 204
    assert client.delete(f"/tasks/{task_id}").status_code == 404
