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
