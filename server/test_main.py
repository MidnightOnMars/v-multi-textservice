import pytest
from fastapi.testclient import TestClient
from server.main import app

client = TestClient(app)


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


@pytest.mark.parametrize(
    "text,expected",
    [
        ("The quick brown fox. Jumped.", {"word_count": 5, "char_count": 28, "sentence_count": 2}),
        ("", {"word_count": 0, "char_count": 0, "sentence_count": 0}),
        ("   ", {"word_count": 0, "char_count": 3, "sentence_count": 0}),
        ("Wait... really?", {"word_count": 2, "char_count": 15, "sentence_count": 4}),
    ],
)
def test_analyze(text, expected):
    response = client.post("/analyze", json={"text": text})
    assert response.status_code == 200
    assert response.json() == expected


def test_analyze_missing_text():
    response = client.post("/analyze", json={})
    assert response.status_code == 422
    # FastAPI returns a validation error with a "detail" key
    assert "detail" in response.json()


@pytest.mark.parametrize(
    "text,operation,expected_result",
    [
        ("hello world", "reverse", "dlrow olleh"),
        ("hello world", "uppercase", "HELLO WORLD"),
        ("", "reverse", ""),
    ],
)
def test_transform_success(text, operation, expected_result):
    response = client.post(
        "/transform", json={"text": text, "operation": operation}
    )
    assert response.status_code == 200
    assert response.json() == {"result": expected_result}


def test_transform_unsupported():
    response = client.post(
        "/transform", json={"text": "hello", "operation": "rot13"}
    )
    assert response.status_code == 400
    assert response.json() == {
        "detail": "Unsupported operation: rot13. Supported: reverse, uppercase"
    }