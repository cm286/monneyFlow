from decimal import Decimal

import httpx

from .conftest import register

P = "/api/v1"


def D(v):
    return Decimal(str(v))


def _create_mb(client, auth, account_number="0123499999"):
    r = client.post(
        f"{P}/accounts",
        json={
            "name": "MB Bank chính",
            "bank_name": "MBBank",
            "account_number": account_number,
            "type": "bank",
            "opening_balance": "1000000",
            "sync_enabled": True,
        },
        headers=auth,
    )
    assert r.status_code == 201
    return r.json()


def test_sepay_webhook_in_out_and_dedup(client, auth):
    acc = _create_mb(client, auth, "0987654321")
    client.put(f"{P}/sepay/config", json={"webhook_api_key": "secret-mb-key"}, headers=auth)

    # Sai API Key -> 401
    bad = client.post(
        f"{P}/sepay/webhook",
        json={
            "id": 1001,
            "gateway": "MBBank",
            "transactionDate": "2026-12-20 10:15:00",
            "accountNumber": "0987654321",
            "content": "LUONG THANG 12",
            "transferType": "in",
            "transferAmount": "5000000",
            "referenceCode": "FT26354",
        },
        headers={"Authorization": "Apikey wrong-key"},
    )
    assert bad.status_code == 401

    # Đúng API Key, tiền vào -> income + phân loại Lương
    ok_in = client.post(
        f"{P}/sepay/webhook",
        json={
            "id": 1001,
            "gateway": "MBBank",
            "transactionDate": "2026-12-20 10:15:00",
            "accountNumber": "0987654321",
            "content": "LUONG THANG 12",
            "transferType": "in",
            "transferAmount": "5000000",
            "referenceCode": "FT26354",
        },
        headers={"Authorization": "Apikey secret-mb-key"},
    )
    assert ok_in.status_code == 200 and ok_in.json() == {"success": True}

    # Gửi lại cùng id -> không nhân đôi, vẫn trả {"success": true}
    dup = client.post(
        f"{P}/sepay/webhook",
        json={
            "id": 1001,
            "gateway": "MBBank",
            "transactionDate": "2026-12-20 10:15:00",
            "accountNumber": "0987654321",
            "subAccount": "",
            "code": None,
            "content": "LUONG THANG 12",
            "transferType": "in",
            "transferAmount": "5000000",
            "description": None,
        },
        headers={"Authorization": "Apikey secret-mb-key"},
    )
    assert dup.status_code == 200 and dup.json() == {"success": True}

    # Tiền ra -> expense + phân loại Ăn uống (test cả form-urlencoded)
    ok_out = client.post(
        f"{P}/sepay/webhook",
        data={
            "id": "1002",
            "gateway": "MBBank",
            "transactionDate": "2026-12-20 12:30:00",
            "accountNumber": "0987654321",
            "content": "GRAB FOOD BUA TRUA",
            "transferType": "out",
            "transferAmount": "120000",
        },
        headers={"Authorization": "Apikey secret-mb-key"},
    )
    assert ok_out.status_code == 200 and ok_out.json() == {"success": True}

    accounts = {a["id"]: a for a in client.get(f"{P}/accounts", headers=auth).json()}
    mb = accounts[acc["id"]]
    assert D(mb["balance"]) == D("5880000")
    assert mb["connection_status"] == "connected"

    txs = client.get(f"{P}/transactions", headers=auth).json()
    assert len(txs) == 2
    assert {t["source"] for t in txs} == {"sepay"}
    assert {t["category_name"] for t in txs} == {"Lương", "Ăn uống"}

    logs = client.get(f"{P}/sepay/logs", headers=auth).json()
    assert len(logs) == 3


def test_sepay_webhook_unknown_account(client):
    r = client.post(
        f"{P}/sepay/webhook",
        json={
            "id": 9999,
            "gateway": "MBBank",
            "transactionDate": "2026-12-20 10:00:00",
            "accountNumber": "0000000000",
            "content": "TEST",
            "transferType": "in",
            "transferAmount": "10000",
        },
    )
    assert r.status_code == 404


def test_sepay_pull_sync_and_test_webhook(client, auth, monkeypatch):
    acc = _create_mb(client, auth, "1122334455")
    client.put(f"{P}/sepay/config", json={"api_token": "sepay-live-token-1234"}, headers=auth)

    cfg = client.get(f"{P}/sepay/config", headers=auth).json()
    assert cfg["has_api_token"] is True
    assert "sepa..." in cfg["api_token_masked"]

    sample_payload = {
        "status": 200,
        "error": None,
        "transactions": [
            {
                "id": "8801",
                "bank_brand_name": "MBBank",
                "account_number": "1122334455",
                "transaction_date": "2026-12-21 08:00:00",
                "amount_in": "250000.00",
                "amount_out": "0.00",
                "transaction_content": "THUONG DU AN",
                "reference_number": "FT8801",
            },
            {
                "id": "8802",
                "bank_brand_name": "MBBank",
                "account_number": "1122334455",
                "transaction_date": "2026-12-21 09:30:00",
                "amount_in": "0.00",
                "amount_out": "50000.00",
                "transaction_content": "HIGHLANDS COFFEE",
                "reference_number": "FT8802",
            },
        ],
    }

    class FakeResp:
        status_code = 200

        def json(self):
            return sample_payload

    class FakeClient:
        def __init__(self, *a, **kw):
            pass

        def __enter__(self):
            return self

        def __exit__(self, *a):
            return False

        def get(self, url, headers=None, params=None):
            assert headers["Authorization"] == "Bearer sepay-live-token-1234"
            assert params["account_number"] == "1122334455"
            return FakeResp()

    monkeypatch.setattr(httpx, "Client", FakeClient)

    res = client.post(f"{P}/sepay/sync", json={"account_id": acc["id"]}, headers=auth)
    assert res.status_code == 200
    assert res.json()["imported"] == 2
    assert res.json()["skipped"] == 0

    # Sync lại lần nữa phải bỏ qua toàn bộ
    res2 = client.post(f"{P}/sepay/sync", json={"account_id": acc["id"]}, headers=auth)
    assert res2.status_code == 200
    assert res2.json()["imported"] == 0
    assert res2.json()["skipped"] == 2

    # Test webhook mô phỏng
    sim = client.post(
        f"{P}/sepay/test-webhook",
        json={"account_id": acc["id"], "transfer_type": "in", "amount": "100000", "content": "Test"},
        headers=auth,
    )
    assert sim.status_code == 200 and sim.json()["imported"] == 1

    # Cô lập giữa các user
    other = register(client, "other-sepay@example.com")
    assert client.get(f"{P}/sepay/logs", headers=other).json() == []
    assert client.get(f"{P}/sepay/config", headers=other).json()["has_api_token"] is False
