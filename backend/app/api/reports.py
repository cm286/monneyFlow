import csv
import io
from datetime import date
from decimal import Decimal
from typing import Literal

from fastapi import APIRouter, Depends, Query
from fastapi.responses import Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import BankAccount, Transaction, User
from ..security import current_user
from ..services.balances import account_balance
from ..services.reports import summary
from .transactions import tx_out

router = APIRouter(tags=["reports"])
Period = Literal["day", "week", "month", "year"]


@router.get("/reports/summary")
def report_summary(period: Period = "month", date_: date | None = Query(None, alias="date"),
                   user: User = Depends(current_user), db: Session = Depends(get_db)):
    return summary(db, user, period, date_ or date.today())


@router.get("/dashboard")
def dashboard(period: Period = "month", date_: date | None = Query(None, alias="date"),
              user: User = Depends(current_user), db: Session = Depends(get_db)):
    s = summary(db, user, period, date_ or date.today())
    accs = db.scalars(select(BankAccount).where(
        BankAccount.user_id == user.id, BankAccount.is_active)).all()
    total = sum((account_balance(db, a) for a in accs), Decimal(0))
    recent = db.scalars(select(Transaction).where(Transaction.user_id == user.id)
                        .order_by(Transaction.transaction_date.desc()).limit(5)).all()
    return {**s, "total_balance": total, "remaining": s["income"] - s["expense"],
            "recent": [tx_out(t).model_dump(mode="json") for t in recent]}


@router.get("/export/transactions.csv")
def export_csv(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.scalars(select(Transaction).where(Transaction.user_id == user.id)
                      .order_by(Transaction.transaction_date.desc())).all()
    buf = io.StringIO()
    w = csv.writer(buf)
    w.writerow(["date", "type", "amount", "account", "category", "description", "note"])
    for t in rows:
        w.writerow([t.transaction_date.isoformat(sep=" "), t.type, t.amount, t.account.name,
                    t.category.name if t.category else "", t.description, t.note])
    return Response("\ufeff" + buf.getvalue(), media_type="text/csv; charset=utf-8",
                    headers={"Content-Disposition": "attachment; filename=moneyflow.csv"})
