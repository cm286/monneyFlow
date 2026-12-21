from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..models import BankAccount, Transaction as T


def _sum(db: Session, cond) -> Decimal:
    v = db.scalar(select(func.coalesce(func.sum(T.amount), 0)).where(cond, T.status == "posted"))
    return Decimal(str(v))


def account_balance(db: Session, acc: BankAccount) -> Decimal:
    a = acc.id
    plus = _sum(db, (T.bank_account_id == a) & T.type.in_(["income", "refund", "adjustment"]))
    minus = _sum(db, (T.bank_account_id == a) & (T.type == "expense"))
    t_out = _sum(db, (T.bank_account_id == a) & (T.type == "transfer"))
    t_in = _sum(db, (T.transfer_account_id == a) & (T.type == "transfer"))
    return Decimal(str(acc.opening_balance)) + plus - minus - t_out + t_in
