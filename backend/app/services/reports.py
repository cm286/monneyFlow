from collections import defaultdict
from datetime import date, datetime, timedelta
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import Transaction as T, User


def add_months(d: date, n: int) -> date:
    m = d.month - 1 + n
    return date(d.year + m // 12, m % 12 + 1, 1)


def period_range(period: str, d: date) -> tuple[date, date]:
    if period == "day":
        return d, d + timedelta(days=1)
    if period == "week":
        s = d - timedelta(days=d.weekday())
        return s, s + timedelta(days=7)
    if period == "year":
        return date(d.year, 1, 1), date(d.year + 1, 1, 1)
    s = d.replace(day=1)
    return s, add_months(s, 1)


def prev_range(period: str, s: date, e: date) -> tuple[date, date]:
    if period == "month":
        return add_months(s, -1), s
    if period == "year":
        return date(s.year - 1, 1, 1), s
    return s - (e - s), s


def rows_in(db: Session, user: User, s: date, e: date) -> list[T]:
    return list(db.scalars(select(T).where(
        T.user_id == user.id, T.status == "posted",
        T.transaction_date >= datetime.combine(s, datetime.min.time()),
        T.transaction_date < datetime.combine(e, datetime.min.time()),
    )))


def totals(rows: list[T]) -> tuple[Decimal, Decimal]:
    """Thu/chi thực. Chuyển khoản và điều chỉnh số dư KHÔNG được tính; hoàn tiền trừ vào chi."""
    inc = sum((Decimal(r.amount) for r in rows if r.type == "income"), Decimal(0))
    exp = sum((Decimal(r.amount) for r in rows if r.type == "expense"), Decimal(0))
    ref = sum((Decimal(r.amount) for r in rows if r.type == "refund"), Decimal(0))
    return inc, max(exp - ref, Decimal(0))


def spent_by_category(rows: list[T]) -> dict:
    out: dict = defaultdict(Decimal)
    for r in rows:
        if r.type == "expense":
            out[r.category_id] += Decimal(r.amount)
        elif r.type == "refund":
            out[r.category_id] -= Decimal(r.amount)
    return out


def summary(db: Session, user: User, period: str, d: date) -> dict:
    s, e = period_range(period, d)
    rows = rows_in(db, user, s, e)
    inc, exp = totals(rows)
    ps, pe = prev_range(period, s, e)
    p_inc, p_exp = totals(rows_in(db, user, ps, pe))

    cats = {}
    for r in rows:
        if r.category:
            cats[r.category_id] = r.category
    by_cat = []
    for cid, amt in spent_by_category(rows).items():
        if amt <= 0:
            continue
        c = cats.get(cid)
        by_cat.append({
            "category_id": cid, "name": c.name if c else "Chưa phân loại",
            "color": c.color if c else "#64748B", "amount": amt,
            "percent": float(amt / exp * 100) if exp else 0.0,
        })
    by_cat.sort(key=lambda x: x["amount"], reverse=True)

    buckets: dict = {}
    if period == "day":
        for h in range(24):
            buckets[f"{h:02d}h"] = [Decimal(0), Decimal(0)]
        key = lambda r: f"{r.transaction_date.hour:02d}h"
    elif period == "year":
        for m in range(1, 13):
            buckets[f"T{m}"] = [Decimal(0), Decimal(0)]
        key = lambda r: f"T{r.transaction_date.month}"
    else:
        cur = s
        while cur < e:
            buckets[cur.strftime("%d/%m")] = [Decimal(0), Decimal(0)]
            cur += timedelta(days=1)
        key = lambda r: r.transaction_date.strftime("%d/%m")
    for r in rows:
        if r.type == "income":
            buckets[key(r)][0] += Decimal(r.amount)
        elif r.type == "expense":
            buckets[key(r)][1] += Decimal(r.amount)
        elif r.type == "refund":
            buckets[key(r)][1] -= Decimal(r.amount)
    series = [{"label": k, "income": v[0], "expense": max(v[1], Decimal(0))}
              for k, v in buckets.items()]
    change = float((exp - p_exp) / p_exp * 100) if p_exp else None
    return {
        "period": period, "start": s, "end": e - timedelta(days=1),
        "income": inc, "expense": exp, "net": inc - exp,
        "previous_income": p_inc, "previous_expense": p_exp, "expense_change_percent": change,
        "by_category": by_cat, "series": series,
    }
