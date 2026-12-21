from datetime import date
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import Budget, User
from .reports import add_months, rows_in, spent_by_category, totals


def level_of(percent: float) -> str:
    if percent >= 100:
        return "exceeded"
    if percent >= 90:
        return "critical"
    if percent >= 70:
        return "warning"
    return "ok"


def budget_statuses(db: Session, user: User, month: date) -> list[dict]:
    month = month.replace(day=1)
    budgets = db.scalars(select(Budget).where(
        Budget.user_id == user.id, Budget.month == month)).all()
    rows = rows_in(db, user, month, add_months(month, 1))
    by_cat = spent_by_category(rows)
    _, total_spent = totals(rows)
    out = []
    for b in budgets:
        spent = total_spent if b.category_id is None else max(by_cat.get(b.category_id, Decimal(0)), Decimal(0))
        limit = Decimal(b.limit_amount)
        pct = float(spent / limit * 100) if limit else 0.0
        out.append({
            "id": b.id, "category_id": b.category_id,
            "category_name": b.category.name if b.category else "Tổng chi tiêu",
            "category_color": b.category.color if b.category else None,
            "month": b.month, "limit_amount": limit, "spent": spent,
            "remaining": limit - spent, "percent": round(pct, 1), "level": level_of(pct),
        })
    return out
