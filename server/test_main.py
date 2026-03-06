from fastapi.testclient import TestClient
from server.main import app

client = TestClient(app)


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_analyze_basic():
    response = client.post(
        "/analyze",
        json={"text": "The quick brown fox. Jumped."},
    )
    assert response.status_code == 200
    assert response.json() == {
        "word_count": 5,
        "char_count": 28,
        "sentence_count": 2,
    }


def test_analyze_empty():
    response = client.post("/analyze", json={"text": ""})
    assert response.status_code == 200
    assert response.json() == {
        "word_count": 0,
        "char_count": 0,
        "sentence_count": 0,
    }


def test_analyze_punctuation():
    response = client.post("/analyze", json={"text": "Wait... really?"})
    assert response.status_code == 200
    assert response.json() == {
        "word_count": 2,
        "char_count": 15,
        "sentence_count": 4,
    }


def test_transform_reverse():
    response = client.post(
        "/transform",
        json={"text": "hello world", "operation": "reverse"},
    )
    assert response.status_code == 200
    assert response.json() == {"result": "dlrow olleh"}


def test_transform_uppercase():
    response = client.post(
        "/transform",
        json={"text": "hello world", "operation": "uppercase"},
    )
    assert response.status_code == 200
    assert response.json() == {"result": "HELLO WORLD"}


def test_transform_unsupported():
    response = client.post(
        "/transform",
        json={"text": "hello", "operation": "rot13"},
    )
    assert response.status_code == 400
    assert response.json() == {
        "detail": "Unsupported operation: rot13. Supported: reverse, uppercase"
    }