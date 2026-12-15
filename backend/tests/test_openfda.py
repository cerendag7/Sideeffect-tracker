"""Unit tests for app/openfda.py: the cache, and how openFDA answers are read.

openFDA itself is never called: requests.get is replaced by a fake.
"""

import requests

import app.openfda as openfda

# conftest.py replaces _ask_openfda with a fake in every test; keep the real one to test it here
real_ask_openfda = openfda._ask_openfda


class FakeResponse:
    def __init__(self, status_code, body=None):
        self.status_code = status_code
        self.ok = 200 <= status_code < 300
        self._body = body

    def json(self):
        return self._body


def test_answer_is_cached(monkeypatch):
    calls = []
    monkeypatch.setattr(openfda, "_ask_openfda", lambda drug, se: calls.append((drug, se)) or 42)

    assert openfda.count_reports("aspirin", "Nausea") == 42
    assert openfda.count_reports("aspirin", "Nausea") == 42
    assert calls == [("aspirin", "Nausea")]  # asked only once


def test_failure_is_not_cached(monkeypatch):
    answers = iter([None, 42])
    monkeypatch.setattr(openfda, "_ask_openfda", lambda drug, se: next(answers))

    assert openfda.count_reports("aspirin", "Nausea") is None
    assert openfda.count_reports("aspirin", "Nausea") == 42  # asked again next time


def test_reads_the_total_and_builds_the_search(monkeypatch):
    seen = {}

    def fake_get(url, params, timeout):
        seen.update(params)
        return FakeResponse(200, {"meta": {"results": {"total": 28623}}})

    monkeypatch.setattr(requests, "get", fake_get)
    assert real_ask_openfda("aspirin", "Nausea") == 28623
    assert 'activesubstancename:"aspirin"' in seen["search"]
    assert 'reactionmeddrapt.exact:"NAUSEA"' in seen["search"]  # MedDRA terms are upper case there


def test_404_means_no_reports(monkeypatch):
    monkeypatch.setattr(requests, "get", lambda url, params, timeout: FakeResponse(404))
    assert real_ask_openfda("aspirin", "Made up") == 0


def test_rate_limit_means_unknown(monkeypatch):
    monkeypatch.setattr(requests, "get", lambda url, params, timeout: FakeResponse(429))
    assert real_ask_openfda("aspirin", "Nausea") is None


def test_answer_without_a_total_means_unknown(monkeypatch):
    monkeypatch.setattr(requests, "get", lambda url, params, timeout: FakeResponse(200, {"meta": {}}))
    assert real_ask_openfda("aspirin", "Nausea") is None


def test_network_error_means_unknown(monkeypatch):
    def broken_get(url, params, timeout):
        raise requests.ConnectionError("no internet")

    monkeypatch.setattr(requests, "get", broken_get)
    assert real_ask_openfda("aspirin", "Nausea") is None


def test_api_key_is_sent_when_set(monkeypatch):
    seen = {}

    def fake_get(url, params, timeout):
        seen.update(params)
        return FakeResponse(200, {"meta": {"results": {"total": 1}}})

    monkeypatch.setattr(requests, "get", fake_get)
    monkeypatch.setenv("OPENFDA_API_KEY", "test-key")
    real_ask_openfda("aspirin", "Nausea")
    assert seen["api_key"] == "test-key"
