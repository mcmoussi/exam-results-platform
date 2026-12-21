import pytest
from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_liveness():
    response = client.get("/health/live")

    assert response.status_code == 200
    assert response.json() == {"status": "alive"}


def test_readiness():
    response = client.get("/health/ready")

    assert response.status_code == 200
    assert response.json() == {"status": "ready"}


@pytest.mark.parametrize("candidate_id", ["abc", "123", "1234567"])
def test_invalid_candidate_id(candidate_id):
    response = client.get(f"/api/results/{candidate_id}")

    assert response.status_code == 422


def test_homepage():
    response = client.get("/")

    assert response.status_code == 200
    assert "Exam Results" in response.text


def test_version():
    response = client.get("/version")

    assert response.status_code == 200
    assert response.json()["version"]
    assert response.json()["environment"]


def test_passed_candidate():
    response = client.get("/api/results/100001")

    assert response.status_code == 200

    result = response.json()

    assert result["candidate_id"] == "100001"
    assert result["name"] == "Emma Martin"
    assert result["score"] == 17.5
    assert result["status"] == "Passed"


def test_failed_candidate():
    response = client.get("/api/results/100003")

    assert response.status_code == 200

    result = response.json()

    assert result["name"] == "Sarah Wilson"
    assert result["score"] == 8.5
    assert result["status"] == "Failed"


def test_candidate_not_found():
    response = client.get("/api/results/999999")

    assert response.status_code == 404
    assert response.json()["detail"] == "Candidate not found"


def test_readiness_without_data(monkeypatch):
    monkeypatch.setattr("app.main.RESULTS", {})

    response = client.get("/health/ready")

    assert response.status_code == 503
    assert response.json()["detail"] == "Results unavailable"


def test_liveness_without_data(monkeypatch):
    monkeypatch.setattr("app.main.RESULTS", {})

    response = client.get("/health/live")

    assert response.status_code == 200


def test_method_not_allowed():
    response = client.post("/api/results/100001")

    assert response.status_code == 405


def test_request_id():
    response = client.get("/health/live")

    assert response.headers.get("X-Request-ID")


def test_unique_request_ids():
    first = client.get("/health/live")
    second = client.get("/health/live")

    assert first.headers["X-Request-ID"] != second.headers["X-Request-ID"]
