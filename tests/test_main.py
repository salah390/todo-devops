from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_task_lifecycle():
    created = client.post("/tasks", json={"title": "Apprendre Docker"})
    assert created.status_code == 201
    task_id = created.json()["id"]

    updated = client.put(f"/tasks/{task_id}", json={"title": "Docker", "done": True})
    assert updated.json()["done"] is True

    assert any(t["id"] == task_id for t in client.get("/tasks").json())
    assert client.delete(f"/tasks/{task_id}").status_code == 204
    assert client.delete(f"/tasks/{task_id}").status_code == 404
