import uuid
from datetime import date

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Budget, User
from ..schemas import BudgetIn, BudgetOut, BudgetUpdate
from ..security import current_user
from ..services.budgets import budget_statuses
from .categories import get_visible

router = APIRouter(prefix="/budgets", tags=["budgets"])


def _parse_month(month: str | None) -> date:
    if not month:
        return date.today().replace(day=1)
    try:
        y, m = month.split("-")
        return date(int(y), int(m), 1)
    except Exception:
        raise HTTPException(422, "month phải có dạng YYYY-MM")


@router.get("", response_model=list[BudgetOut])
def list_budgets(month: str | None = None, user: User = Depends(current_user),
                 db: Session = Depends(get_db)):
    return budget_statuses(db, user, _parse_month(month))


@router.post("", response_model=BudgetOut, status_code=201)
def upsert_budget(data: BudgetIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    month = data.month.replace(day=1)
    if data.category_id:
        if get_visible(db, user, data.category_id).kind != "expense":
            raise HTTPException(422, "Ngân sách chỉ áp dụng cho danh mục chi tiêu")
    b = db.scalars(select(Budget).where(
        Budget.user_id == user.id, Budget.month == month,
        Budget.category_id == data.category_id if data.category_id else Budget.category_id.is_(None))).first()
    if b:
        b.limit_amount = data.limit_amount
    else:
        b = Budget(user_id=user.id, category_id=data.category_id, month=month,
                   limit_amount=data.limit_amount)
        db.add(b)
    db.commit()
    return next(x for x in budget_statuses(db, user, month) if x["id"] == b.id)


@router.patch("/{bid}", response_model=BudgetOut)
def update_budget(bid: uuid.UUID, data: BudgetUpdate, user: User = Depends(current_user),
                  db: Session = Depends(get_db)):
    b = db.get(Budget, bid)
    if not b or b.user_id != user.id:
        raise HTTPException(404, "Không tìm thấy ngân sách")
    b.limit_amount = data.limit_amount
    db.commit()
    return next(x for x in budget_statuses(db, user, b.month) if x["id"] == b.id)


@router.delete("/{bid}", status_code=204)
def delete_budget(bid: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    b = db.get(Budget, bid)
    if not b or b.user_id != user.id:
        raise HTTPException(404, "Không tìm thấy ngân sách")
    db.delete(b)
    db.commit()
