import uuid
from datetime import date, datetime, timedelta
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Category, Transaction, TransactionRule, User
from ..schemas import DaySummary, TransactionIn, TransactionOut, TransactionUpdate
from ..security import current_user
from ..services.budgets import budget_statuses
from ..services.classifier import classify, normalize
from ..services.reports import totals
from .accounts import get_owned
from .categories import get_visible

router = APIRouter(prefix="/transactions", tags=["transactions"])


def tx_out(t: Transaction, alerts: list | None = None) -> TransactionOut:
    c = t.category
    return TransactionOut(
        id=t.id, type=t.type, amount=t.amount, description=t.description, note=t.note,
        transaction_date=t.transaction_date, bank_account_id=t.bank_account_id,
        account_name=t.account.name, transfer_account_id=t.transfer_account_id,
        category_id=t.category_id, category_name=c.name if c else None,
        category_icon=c.icon if c else None, category_color=c.color if c else None,
        source=t.source, status=t.status, refund_of_id=t.refund_of_id,
        budget_alerts=alerts or [])


def _check_amount(type_: str, amount: Decimal):
    if type_ == "adjustment":
        if amount == 0:
            raise HTTPException(422, "Số tiền điều chỉnh phải khác 0")
    elif amount <= 0:
        raise HTTPException(422, "Số tiền phải lớn hơn 0")


def _alerts(db: Session, user: User, t: Transaction) -> list[dict]:
    if t.type not in ("expense", "refund"):
        return []
    out = []
    for b in budget_statuses(db, user, t.transaction_date.date()):
        applies = b["category_id"] is None or b["category_id"] == t.category_id
        if applies and b["level"] != "ok":
            out.append({"budget_id": b["id"], "category_name": b["category_name"],
                        "percent": b["percent"], "level": b["level"]})
    return out


@router.post("", response_model=TransactionOut, status_code=201)
def create_transaction(data: TransactionIn, user: User = Depends(current_user),
                       db: Session = Depends(get_db)):
    _check_amount(data.type, data.amount)
    acc = get_owned(db, user, data.bank_account_id)
    category_id = data.category_id
    transfer_id = None
    refund_of = None

    if data.type == "transfer":
        if not data.transfer_account_id or data.transfer_account_id == acc.id:
            raise HTTPException(422, "Chuyển khoản cần tài khoản đích khác tài khoản nguồn")
        transfer_id = get_owned(db, user, data.transfer_account_id).id
        category_id = None
    elif data.type == "adjustment":
        category_id = None
    else:
        if data.type == "refund" and data.refund_of_id:
            orig = db.get(Transaction, data.refund_of_id)
            if not orig or orig.user_id != user.id or orig.type != "expense":
                raise HTTPException(404, "Không tìm thấy giao dịch chi gốc để hoàn tiền")
            refund_of = orig.id
            category_id = category_id or orig.category_id
        kind = "income" if data.type == "income" else "expense"
        if category_id:
            cat = get_visible(db, user, category_id)
            if cat.kind != kind:
                raise HTTPException(422, "Danh mục không khớp với loại giao dịch")
        else:
            category_id = classify(db, user.id, data.description, kind)

    t = Transaction(
        user_id=user.id, bank_account_id=acc.id, transaction_id=data.transaction_id,
        amount=data.amount, type=data.type, description=data.description, note=data.note,
        category_id=category_id, transaction_date=data.transaction_date, source=data.source,
        transfer_account_id=transfer_id, refund_of_id=refund_of)
    db.add(t)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "Giao dịch bị trùng (đã tồn tại mã giao dịch này)")
    return tx_out(t, _alerts(db, user, t))


@router.get("", response_model=list[TransactionOut])
def list_transactions(
    q: str | None = None, start: date | None = None, end: date | None = None,
    category_id: uuid.UUID | None = None, account_id: uuid.UUID | None = None,
    type: str | None = None, limit: int = Query(100, le=500), offset: int = 0,
    user: User = Depends(current_user), db: Session = Depends(get_db),
):
    s = select(Transaction).where(Transaction.user_id == user.id)
    if q:
        like = f"%{q}%"
        s = s.where(or_(Transaction.description.ilike(like), Transaction.note.ilike(like)))
    if start:
        s = s.where(Transaction.transaction_date >= datetime.combine(start, datetime.min.time()))
    if end:
        s = s.where(Transaction.transaction_date < datetime.combine(end + timedelta(days=1), datetime.min.time()))
    if category_id:
        s = s.where(Transaction.category_id == category_id)
    if account_id:
        s = s.where(or_(Transaction.bank_account_id == account_id,
                        Transaction.transfer_account_id == account_id))
    if type:
        s = s.where(Transaction.type == type)
    s = s.order_by(Transaction.transaction_date.desc(), Transaction.created_at.desc())
    return [tx_out(t) for t in db.scalars(s.limit(limit).offset(offset))]


@router.get("/day", response_model=DaySummary)
def day(date: date, user: User = Depends(current_user), db: Session = Depends(get_db)):
    start = datetime.combine(date, datetime.min.time())
    rows = list(db.scalars(select(Transaction).where(
        Transaction.user_id == user.id, Transaction.status == "posted",
        Transaction.transaction_date >= start,
        Transaction.transaction_date < start + timedelta(days=1),
    ).order_by(Transaction.transaction_date.desc())))
    inc, exp = totals(rows)
    return DaySummary(date=date, income=inc, expense=exp, items=[tx_out(t) for t in rows])


def _owned_tx(db: Session, user: User, tid: uuid.UUID) -> Transaction:
    t = db.get(Transaction, tid)
    if not t or t.user_id != user.id:
        raise HTTPException(404, "Không tìm thấy giao dịch")
    return t


@router.get("/{tid}", response_model=TransactionOut)
def get_transaction(tid: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return tx_out(_owned_tx(db, user, tid))


@router.patch("/{tid}", response_model=TransactionOut)
def update_transaction(tid: uuid.UUID, data: TransactionUpdate, user: User = Depends(current_user),
                       db: Session = Depends(get_db)):
    t = _owned_tx(db, user, tid)
    d = data.model_dump(exclude_unset=True)
    save_rule = d.pop("save_rule", False)
    if "amount" in d:
        _check_amount(t.type, d["amount"])
    if "bank_account_id" in d:
        get_owned(db, user, d["bank_account_id"])
    if t.type == "transfer" and "transfer_account_id" in d:
        get_owned(db, user, d["transfer_account_id"])
    if "category_id" in d and d["category_id"] is not None:
        if t.type in ("transfer", "adjustment"):
            raise HTTPException(422, "Loại giao dịch này không có danh mục")
        cat = get_visible(db, user, d["category_id"])
        if cat.kind != ("income" if t.type == "income" else "expense"):
            raise HTTPException(422, "Danh mục không khớp với loại giao dịch")
    new_src = d.get("bank_account_id", t.bank_account_id)
    new_dst = d.get("transfer_account_id", t.transfer_account_id)
    if t.type == "transfer" and new_src == new_dst:
        raise HTTPException(422, "Tài khoản nguồn và đích phải khác nhau")
    for k, v in d.items():
        setattr(t, k, v)
    if save_rule and t.category_id and t.description:
        pattern = normalize(t.description)
        rule = db.scalars(select(TransactionRule).where(
            TransactionRule.user_id == user.id, TransactionRule.pattern == pattern)).first()
        kind = "income" if t.type == "income" else "expense"
        if rule:
            rule.category_id = t.category_id
        else:
            db.add(TransactionRule(user_id=user.id, pattern=pattern, kind=kind,
                                   category_id=t.category_id, priority=200))
    db.commit()
    return tx_out(t, _alerts(db, user, t))


@router.delete("/{tid}", status_code=204)
def delete_transaction(tid: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    t = _owned_tx(db, user, tid)
    for r in db.scalars(select(Transaction).where(Transaction.refund_of_id == t.id)):
        r.refund_of_id = None
    db.delete(t)
    db.commit()
