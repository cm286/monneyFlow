"""Tích hợp SePay đọc biến động số dư (MBBank & các ngân hàng được SePay hỗ trợ)."""
from datetime import datetime, timezone
from decimal import Decimal

import httpx
from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import settings
from ..models import BankAccount, Transaction
from .classifier import classify


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def parse_sepay_datetime(raw: str) -> datetime:
    """Chuyển chuỗi thời gian từ SePay về datetime (naive UTC/local nhất quán)."""
    s = (raw or "").strip()
    if not s:
        return _now()
    for fmt in ("%Y-%m-%d %H:%M:%S", "%Y-%m-%dT%H:%M:%S", "%Y-%m-%dT%H:%M:%S.%fZ", "%Y-%m-%d"):
        try:
            return datetime.strptime(s, fmt)
        except ValueError:
            continue
    try:
        return datetime.fromisoformat(s.replace("Z", "+00:00")).replace(tzinfo=None)
    except ValueError:
        return _now()


def ingest_sepay_transaction(
    db: Session,
    acc: BankAccount,
    ext_id: str | int,
    transfer_type: str,
    amount: Decimal,
    content: str,
    tx_date: datetime,
    reference_code: str = "",
) -> bool:
    """Lưu 1 giao dịch từ SePay nếu chưa tồn tại. Trả về True nếu tạo mới, False nếu trùng."""
    external_id = f"sepay_{ext_id}"
    exists = db.scalars(
        select(Transaction.id).where(
            Transaction.bank_account_id == acc.id,
            Transaction.transaction_id == external_id,
        )
    ).first()
    if exists:
        return False

    tx_type = "income" if transfer_type == "in" else "expense"
    desc = (content or "").strip()[:255] or f"{acc.bank_name or 'MBBank'} ({transfer_type})"
    cat_id = classify(db, acc.user_id, desc, tx_type)
    note = f"Ref: {reference_code.strip()}" if reference_code and reference_code.strip() else ""

    tx = Transaction(
        user_id=acc.user_id,
        bank_account_id=acc.id,
        transaction_id=external_id,
        amount=amount,
        type=tx_type,
        description=desc,
        note=note,
        category_id=cat_id,
        transaction_date=tx_date,
        source="sepay",
        status="posted",
    )
    db.add(tx)
    acc.last_synced_at = _now()
    acc.connection_status = "connected"
    return True


def fetch_sepay_transactions(api_token: str, account_number: str = "", limit: int = 50) -> list[dict]:
    """Gọi SePay User API để lấy danh sách biến động số dư."""
    url = f"{settings.SEPAY_API_BASE.rstrip('/')}/transactions/list"
    params: dict[str, str | int] = {"limit": limit}
    if account_number.strip():
        params["account_number"] = account_number.strip()

    try:
        with httpx.Client(timeout=15.0) as client:
            resp = client.get(
                url,
                headers={"Authorization": f"Bearer {api_token.strip()}"},
                params=params,
            )
    except httpx.RequestError as exc:
        raise HTTPException(502, f"Không thể kết nối tới SePay API: {exc}") from exc

    if resp.status_code in (401, 403):
        raise HTTPException(401, "SePay API Token không hợp lệ hoặc đã hết hạn")
    if resp.status_code >= 400:
        raise HTTPException(502, f"SePay API trả về lỗi ({resp.status_code})")

    data = resp.json()
    txs = data.get("transactions")
    if not isinstance(txs, list):
        raise HTTPException(502, "Dữ liệu trả về từ SePay API không đúng định dạng")
    return txs
