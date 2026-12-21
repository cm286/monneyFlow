import uuid

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Budget, Category, Transaction, TransactionRule, User
from ..schemas import CategoryIn, CategoryOut, CategoryUpdate
from ..security import current_user

router = APIRouter(prefix="/categories", tags=["categories"])


def _out(c: Category) -> CategoryOut:
    return CategoryOut(id=c.id, kind=c.kind, name=c.name, icon=c.icon, color=c.color,
                       is_system=c.user_id is None)


def get_visible(db: Session, user: User, cid: uuid.UUID) -> Category:
    c = db.get(Category, cid)
    if not c or (c.user_id is not None and c.user_id != user.id):
        raise HTTPException(404, "Không tìm thấy danh mục")
    return c


def _own(db: Session, user: User, cid: uuid.UUID) -> Category:
    c = get_visible(db, user, cid)
    if c.user_id is None:
        raise HTTPException(403, "Không thể sửa/xóa danh mục mặc định")
    return c


@router.get("", response_model=list[CategoryOut])
def list_categories(kind: str | None = None, user: User = Depends(current_user),
                    db: Session = Depends(get_db)):
    q = select(Category).where(or_(Category.user_id == user.id, Category.user_id.is_(None)))
    if kind:
        q = q.where(Category.kind == kind)
    return [_out(c) for c in db.scalars(q.order_by(Category.user_id.is_not(None), Category.name))]


@router.post("", response_model=CategoryOut, status_code=201)
def create_category(data: CategoryIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    dup = db.scalars(select(Category).where(
        Category.kind == data.kind, Category.name == data.name,
        or_(Category.user_id == user.id, Category.user_id.is_(None)))).first()
    if dup:
        raise HTTPException(409, "Danh mục đã tồn tại")
    c = Category(user_id=user.id, **data.model_dump())
    db.add(c)
    db.commit()
    return _out(c)


@router.patch("/{cid}", response_model=CategoryOut)
def update_category(cid: uuid.UUID, data: CategoryUpdate, user: User = Depends(current_user),
                    db: Session = Depends(get_db)):
    c = _own(db, user, cid)
    for k, v in data.model_dump(exclude_unset=True).items():
        setattr(c, k, v)
    db.commit()
    return _out(c)


@router.delete("/{cid}", status_code=204)
def delete_category(cid: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    c = _own(db, user, cid)
    # Giao dịch cũ chuyển về "chưa phân loại" (SET NULL) để không mất dữ liệu.
    for t in db.scalars(select(Transaction).where(Transaction.category_id == c.id)):
        t.category_id = None
    for m in (Budget, TransactionRule):
        for row in db.scalars(select(m).where(m.category_id == c.id)):
            db.delete(row)
    db.delete(c)
    db.commit()
