from decimal import Decimal

from .conftest import register

P = "/api/v1"


def cat_id(client, auth, name):
    return next(c["id"] for c in client.get(f"{P}/categories", headers=auth).json() if c["name"] == name)


def acc_id(client, auth, name="Tiền mặt"):
    return next(a["id"] for a in client.get(f"{P}/accounts", headers=auth).json() if a["name"] == name)


def add(client, auth, **kw):
    body = {"bank_account_id": acc_id(client, auth), "transaction_date": "2026-12-10T10:00:00", **kw}
    return client.post(f"{P}/transactions", json=body, headers=auth)


def D(v):
    return Decimal(str(v))


def test_auth_flow(client):
    assert client.get(f"{P}/me").status_code == 401
    h = register(client)
    assert client.get(f"{P}/me", headers=h).json()["currency"] == "VND"
    assert client.post(f"{P}/auth/register", json={"email": "a@example.com", "password": "matkhau123"}).status_code == 409
    assert client.post(f"{P}/auth/login", json={"email": "a@example.com", "password": "sai"}).status_code == 401
    assert client.post(f"{P}/auth/login", json={"email": "a@example.com", "password": "matkhau123"}).status_code == 200


def test_default_categories_and_cash_account(client, auth):
    names = {c["name"] for c in client.get(f"{P}/categories", headers=auth).json()}
    assert {"Ăn uống", "Di chuyển", "Lương", "Thu nhập khác"} <= names
    assert len(client.get(f"{P}/accounts", headers=auth).json()) == 1


def test_auto_classification_and_validation(client, auth):
    r = add(client, auth, type="expense", amount="50000", description="GRAB FOOD HN 123")
    assert r.status_code == 201 and r.json()["category_name"] == "Ăn uống"
    r = add(client, auth, type="expense", amount="30000", description="Grab Bike đi học")
    assert r.json()["category_name"] == "Di chuyển"
    r = add(client, auth, type="expense", amount="10000", description="linh tinh")
    assert r.json()["category_name"] == "Khác"
    assert add(client, auth, type="expense", amount="0").status_code == 422
    # danh mục thu nhập không dùng cho chi tiêu
    assert add(client, auth, type="expense", amount="1000",
               category_id=cat_id(client, auth, "Lương")).status_code == 422


def test_transfer_not_income_or_expense(client, auth):
    bank = client.post(f"{P}/accounts", json={"name": "VCB", "bank_name": "Vietcombank",
                       "opening_balance": "1000000"}, headers=auth).json()
    cash = acc_id(client, auth)
    add(client, auth, type="income", amount="500000", description="Lương tháng 12")
    r = add(client, auth, type="transfer", amount="200000", transfer_account_id=bank["id"])
    assert r.status_code == 201
    assert add(client, auth, type="transfer", amount="1", transfer_account_id=cash).status_code == 422

    s = client.get(f"{P}/dashboard?period=month&date=2026-12-15", headers=auth).json()
    assert D(s["income"]) == 500000 and D(s["expense"]) == 0
    balances = {a["name"]: D(a["balance"]) for a in client.get(f"{P}/accounts", headers=auth).json()}
    assert balances["Tiền mặt"] == 300000 and balances["VCB"] == 1200000
    assert D(s["total_balance"]) == 1500000


def test_refund_and_adjustment(client, auth):
    e = add(client, auth, type="expense", amount="100000", description="SHOPEE").json()
    assert e["category_name"] == "Mua sắm"
    r = add(client, auth, type="refund", amount="40000", refund_of_id=e["id"])
    assert r.status_code == 201 and r.json()["category_name"] == "Mua sắm"
    add(client, auth, type="adjustment", amount="-5000")
    s = client.get(f"{P}/reports/summary?period=month&date=2026-12-15", headers=auth).json()
    assert D(s["expense"]) == 60000  # hoàn tiền giảm chi, điều chỉnh không tính
    assert D(client.get(f"{P}/accounts", headers=auth).json()[0]["balance"]) == -65000


def test_duplicate_external_id(client, auth):
    assert add(client, auth, type="income", amount="1000", transaction_id="FT123").status_code == 201
    assert add(client, auth, type="income", amount="1000", transaction_id="FT123").status_code == 409


def test_budget_levels_and_alerts(client, auth):
    food = cat_id(client, auth, "Ăn uống")
    b = client.post(f"{P}/budgets", json={"category_id": food, "month": "2026-12-01",
                                           "limit_amount": "1000000"}, headers=auth)
    assert b.status_code == 201 and b.json()["level"] == "ok"
    r = add(client, auth, type="expense", amount="700000", category_id=food)
    assert r.json()["budget_alerts"][0]["level"] == "warning"
    r = add(client, auth, type="expense", amount="200000", category_id=food)
    assert r.json()["budget_alerts"][0]["level"] == "critical"
    r = add(client, auth, type="expense", amount="100000", category_id=food)
    assert r.json()["budget_alerts"][0]["level"] == "exceeded"
    lst = client.get(f"{P}/budgets?month=2026-12", headers=auth).json()
    assert lst[0]["percent"] == 100.0 and D(lst[0]["remaining"]) == 0
    # upsert cùng danh mục/tháng không tạo bản ghi mới
    client.post(f"{P}/budgets", json={"category_id": food, "month": "2026-12-20",
                                      "limit_amount": "2000000"}, headers=auth)
    assert len(client.get(f"{P}/budgets?month=2026-12", headers=auth).json()) == 1


def test_save_rule_learns(client, auth):
    t = add(client, auth, type="expense", amount="20000", description="Quán cô Lan").json()
    assert t["category_name"] == "Khác"
    study = cat_id(client, auth, "Học tập")
    client.patch(f"{P}/transactions/{t['id']}", json={"category_id": study, "save_rule": True}, headers=auth)
    t2 = add(client, auth, type="expense", amount="30000", description="QUAN CO LAN - Q1").json()
    assert t2["category_name"] == "Học tập"


def test_filters_day_summary_delete(client, auth):
    add(client, auth, type="income", amount="1000000", description="Lương")
    t = add(client, auth, type="expense", amount="50000", description="cafe").json()
    day = client.get(f"{P}/transactions/day?date=2026-12-10", headers=auth).json()
    assert D(day["income"]) == 1000000 and D(day["expense"]) == 50000 and len(day["items"]) == 2
    assert len(client.get(f"{P}/transactions?type=income", headers=auth).json()) == 1
    assert len(client.get(f"{P}/transactions?q=caf", headers=auth).json()) == 1
    assert client.delete(f"{P}/transactions/{t['id']}", headers=auth).status_code == 204
    assert client.get(f"{P}/transactions/{t['id']}", headers=auth).status_code == 404


def test_user_isolation(client, auth):
    t = add(client, auth, type="income", amount="1000").json()
    other = register(client, "b@example.com")
    assert client.get(f"{P}/transactions/{t['id']}", headers=other).status_code == 404
    assert client.delete(f"{P}/transactions/{t['id']}", headers=other).status_code == 404
    assert client.get(f"{P}/transactions", headers=other).json() == []
    mine = acc_id(client, auth)
    r = client.post(f"{P}/transactions", headers=other, json={
        "type": "income", "amount": "5", "bank_account_id": mine})
    assert r.status_code == 404
    assert client.patch(f"{P}/accounts/{mine}", json={"name": "x"}, headers=other).status_code == 404


def test_category_crud_and_system_protected(client, auth):
    sys_id = cat_id(client, auth, "Ăn uống")
    assert client.delete(f"{P}/categories/{sys_id}", headers=auth).status_code == 403
    c = client.post(f"{P}/categories", json={"kind": "expense", "name": "Thú cưng"}, headers=auth).json()
    assert client.patch(f"{P}/categories/{c['id']}", json={"name": "Mèo"}, headers=auth).json()["name"] == "Mèo"
    assert client.delete(f"{P}/categories/{c['id']}", headers=auth).status_code == 204


def test_year_series_and_csv(client, auth):
    add(client, auth, type="expense", amount="1000", description="x")
    s = client.get(f"{P}/reports/summary?period=year&date=2026-12-10", headers=auth).json()
    assert len(s["series"]) == 12 and D(s["series"][11]["expense"]) == 1000
    csv = client.get(f"{P}/export/transactions.csv", headers=auth)
    assert csv.status_code == 200 and "expense" in csv.text
