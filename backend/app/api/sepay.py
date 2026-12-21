import hmac
import uuid
from datetime import datetime, timezone
from decimal import Decimal

from fastapi import APIRouter, Depends, Header, HTTPException, Request
from pydantic import ValidationError
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..config import settings
from ..db import get_db
from ..models import BankAccount, SepayIntegration, SyncLog, User
from ..schemas import (
    SepayConfigIn,
    SepayConfigOut,
    SepaySyncIn,
    SepaySyncOut,
    SepayTestWebhookIn,
    SepayWebhookIn,
    SyncLogOut,
)
from ..security import current_user
from ..services.sepay import fetch_sepay_transactions, ingest_sepay_transaction, parse_sepay_datetime
from .accounts import get_owned

router = APIRouter(prefix="/sepay", tags=["sepay"])


def _mask(secret: str) -> str:
    s = secret.strip()
    if not s:
        return ""
    if len(s) <= 8:
        return "*" * len(s)
    return f"{s[:4]}...{s[-4:]}"


def _extract_apikey(authorization: str | None, x_api_key: str | None) -> str:
    if authorization:
        parts = authorization.strip().split(None, 1)
        if len(parts) == 2 and parts[0].lower() in ("apikey", "bearer"):
            return parts[1].strip()
    if x_api_key:
        return x_api_key.strip()
    return ""


def _effective_secrets(db: Session, user_id: uuid.UUID) -> tuple[str, str]:
    cfg = db.get(SepayIntegration, user_id)
    api_token = (cfg.api_token if cfg and cfg.api_token else settings.SEPAY_API_TOKEN).strip()
    webhook_key = (cfg.webhook_api_key if cfg and cfg.webhook_api_key else settings.SEPAY_WEBHOOK_API_KEY).strip()
    return api_token, webhook_key


@router.get("/config", response_model=SepayConfigOut)
def get_sepay_config(request: Request, user: User = Depends(current_user), db: Session = Depends(get_db)):
    api_token, webhook_key = _effective_secrets(db, user.id)
    base = str(request.base_url).rstrip("/")
    return SepayConfigOut(
        has_api_token=bool(api_token),
        api_token_masked=_mask(api_token),
        has_webhook_key=bool(webhook_key),
        webhook_key_masked=_mask(webhook_key),
        webhook_url=f"{base}/api/v1/sepay/webhook",
    )


@router.put("/config", response_model=SepayConfigOut)
def update_sepay_config(
    data: SepayConfigIn,
    request: Request,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    cfg = db.get(SepayIntegration, user.id)
    if not cfg:
        cfg = SepayIntegration(user_id=user.id)
        db.add(cfg)
    if data.api_token is not None:
        cfg.api_token = data.api_token.strip()
    if data.webhook_api_key is not None:
        cfg.webhook_api_key = data.webhook_api_key.strip()
    db.commit()
    return get_sepay_config(request, user, db)


@router.post("/webhook")
async def sepay_webhook(
    request: Request,
    authorization: str | None = Header(default=None),
    x_api_key: str | None = Header(default=None),
    db: Session = Depends(get_db),
):
    ctype = (request.headers.get("content-type") or "").lower()
    if "application/x-www-form-urlencoded" in ctype:
        from urllib.parse import parse_qs

        body = (await request.body()).decode("utf-8", errors="replace")
        raw_data = {k: v[0] for k, v in parse_qs(body, keep_blank_values=True).items()}
    elif "multipart/form-data" in ctype:
        form = await request.form()
        raw_data = dict(form)
    else:
        try:
            raw_data = await request.json()
        except Exception as exc:
            raise HTTPException(400, "Payload JSON không hợp lệ") from exc

    try:
        payload = SepayWebhookIn.model_validate(raw_data)
    except ValidationError as exc:
        raise HTTPException(422, exc.errors()) from exc

    acc_num = payload.accountNumber.strip()
    if not acc_num:
        raise HTTPException(422, "Thiếu số tài khoản (accountNumber)")

    acc = db.scalars(
        select(BankAccount)
        .where(BankAccount.account_number == acc_num, BankAccount.is_active)
        .order_by(BankAccount.sync_enabled.desc(), BankAccount.created_at)
    ).first()
    if not acc:
        raise HTTPException(404, f"Không tìm thấy tài khoản ngân hàng khớp số tài khoản {acc_num}")

    _, expected_key = _effective_secrets(db, acc.user_id)
    if expected_key:
        provided = _extract_apikey(authorization, x_api_key)
        if not provided or not hmac.compare_digest(provided, expected_key):
            raise HTTPException(401, "Webhook API Key không hợp lệ")

    tx_date = parse_sepay_datetime(payload.transactionDate or "")
    content = (payload.content or "") or (payload.description or "")
    ref_parts = [p for p in (payload.referenceCode, payload.code) if p]
    created = ingest_sepay_transaction(
        db=db,
        acc=acc,
        ext_id=payload.id,
        transfer_type=payload.transferType,
        amount=payload.transferAmount,
        content=content,
        tx_date=tx_date,
        reference_code=" | ".join(ref_parts),
    )
    if created:
        db.add(SyncLog(bank_account_id=acc.id, status="ok", imported=1))
        try:
            db.commit()
        except IntegrityError:
            # Chống trùng lặp khi 2 webhook cùng transaction_id đến đồng thời
            db.rollback()
    else:
        db.add(SyncLog(bank_account_id=acc.id, status="ok", imported=0))
        db.commit()
    return {"success": True}


@router.post("/sync", response_model=SepaySyncOut)
def sync_sepay(
    data: SepaySyncIn | None = None,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    req = data or SepaySyncIn()
    api_token, _ = _effective_secrets(db, user.id)
    if not api_token:
        raise HTTPException(400, "Chưa cấu hình SePay API Token. Hãy nhập token trong mục Kết nối SePay.")

    if req.account_id:
        acc = get_owned(db, user, req.account_id)
        if not acc.account_number.strip():
            raise HTTPException(422, "Tài khoản này chưa có số tài khoản ngân hàng (account_number)")
        accounts = [acc]
    else:
        accounts = list(
            db.scalars(
                select(BankAccount).where(
                    BankAccount.user_id == user.id,
                    BankAccount.is_active,
                    BankAccount.account_number != "",
                )
            )
        )
        if not accounts:
            raise HTTPException(422, "Chưa có tài khoản ngân hàng nào gắn số tài khoản để đồng bộ SePay")

    total_imported = 0
    total_skipped = 0
    for acc in accounts:
        try:
            items = fetch_sepay_transactions(api_token, acc.account_number, req.limit)
        except HTTPException as exc:
            db.add(SyncLog(bank_account_id=acc.id, status="error", imported=0, error_message=str(exc.detail)))
            acc.connection_status = "error"
            db.commit()
            raise

        acc_imported = 0
        for item in items:
            amt_in = Decimal(str(item.get("amount_in") or "0"))
            amt_out = Decimal(str(item.get("amount_out") or "0"))
            if amt_in > 0:
                t_type, amt = "in", amt_in
            elif amt_out > 0:
                t_type, amt = "out", amt_out
            else:
                total_skipped += 1
                continue

            created = ingest_sepay_transaction(
                db=db,
                acc=acc,
                ext_id=item["id"],
                transfer_type=t_type,
                amount=amt,
                content=item.get("transaction_content") or "",
                tx_date=parse_sepay_datetime(item.get("transaction_date") or ""),
                reference_code=item.get("reference_number") or "",
            )
            if created:
                acc_imported += 1
                total_imported += 1
            else:
                total_skipped += 1

        acc.connection_status = "connected"
        acc.sync_enabled = True
        acc.last_synced_at = datetime.now(timezone.utc).replace(tzinfo=None)
        db.add(SyncLog(bank_account_id=acc.id, status="ok", imported=acc_imported))

    db.commit()
    return SepaySyncOut(
        imported=total_imported,
        skipped=total_skipped,
        accounts_synced=len(accounts),
        message=f"Đã đồng bộ {len(accounts)} tài khoản: thêm {total_imported} giao dịch mới, bỏ qua {total_skipped} giao dịch trùng.",
    )


@router.post("/test-webhook", response_model=SepaySyncOut)
def test_sepay_webhook(
    data: SepayTestWebhookIn,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    """Mô phỏng 1 biến động số dư MBBank từ SePay để kiểm tra luồng nhận, phân loại và cập nhật số dư."""
    acc = get_owned(db, user, data.account_id)
    ext_id = f"test_{uuid.uuid4().hex[:12]}"
    created = ingest_sepay_transaction(
        db=db,
        acc=acc,
        ext_id=ext_id,
        transfer_type=data.transfer_type,
        amount=data.amount,
        content=data.content,
        tx_date=datetime.now(timezone.utc).replace(tzinfo=None),
        reference_code="MBTEST",
    )
    acc.sync_enabled = True
    db.add(SyncLog(bank_account_id=acc.id, status="ok", imported=1 if created else 0))
    db.commit()
    return SepaySyncOut(
        imported=1 if created else 0,
        skipped=0,
        accounts_synced=1,
        message=f"Đã ghi nhận giao dịch test SePay ({'Tiền vào' if data.transfer_type == 'in' else 'Tiền ra'}) cho {acc.name}.",
    )


@router.get("/logs", response_model=list[SyncLogOut])
def list_sync_logs(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.execute(
        select(SyncLog, BankAccount.name)
        .join(BankAccount, SyncLog.bank_account_id == BankAccount.id)
        .where(BankAccount.user_id == user.id)
        .order_by(SyncLog.started_at.desc())
        .limit(20)
    ).all()
    return [
        SyncLogOut(
            id=log.id,
            bank_account_id=log.bank_account_id,
            account_name=acc_name,
            started_at=log.started_at,
            status=log.status,
            imported=log.imported,
            error_message=log.error_message,
        )
        for log, acc_name in rows
    ]
