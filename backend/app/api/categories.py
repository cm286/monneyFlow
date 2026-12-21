import uuid

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Budget, Category, Transaction, TransactionRule, User
from ..schemas import (
    CategoryIn,
    CategoryOut,
    CategoryUpdate,
    TransactionRuleIn,
    TransactionRuleOut,
)
from ..security import current_user
from ..services.classifier import FALLBACK, normalize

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


def _rule_out(r: TransactionRule, cat: Category, updated_existing: int = 0) -> TransactionRuleOut:
    return TransactionRuleOut(
        id=r.id,
        pattern=r.pattern,
        kind=r.kind,
        category_id=r.category_id,
        category_name=cat.name,
        category_color=cat.color,
        priority=r.priority,
        updated_existing=updated_existing,
    )


@router.get("/rules", response_model=list[TransactionRuleOut])
def list_rules(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.scalars(
        select(TransactionRule)
        .where(TransactionRule.user_id == user.id)
        .order_by(TransactionRule.priority.desc(), TransactionRule.pattern)
    ).all()
    cat_ids = {r.category_id for r in rows}
    cats = {c.id: c for c in db.scalars(select(Category).where(Category.id.in_(cat_ids)))} if cat_ids else {}
    return [_rule_out(r, cats[r.category_id]) for r in rows if r.category_id in cats]


@router.post("/rules", response_model=TransactionRuleOut, status_code=201)
def create_rule(data: TransactionRuleIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    pattern = normalize(data.pattern)
    if not pattern:
        raise HTTPException(422, "Từ khóa không hợp lệ")
    cat = get_visible(db, user, data.category_id)
    if cat.kind != data.kind:
        raise HTTPException(422, "Danh mục không khớp với loại giao dịch")

    rule = db.scalars(
        select(TransactionRule).where(
            TransactionRule.user_id == user.id,
            TransactionRule.pattern == pattern,
            TransactionRule.kind == data.kind,
        )
    ).first()
    if rule:
        rule.category_id = cat.id
        rule.priority = data.priority
    else:
        rule = TransactionRule(
            user_id=user.id,
            pattern=pattern,
            kind=data.kind,
            category_id=cat.id,
            priority=data.priority,
        )
        db.add(rule)

    updated = 0
    if data.apply_existing:
        fallback_name = FALLBACK[data.kind]
        fallback_ids = set(
            db.scalars(
                select(Category.id).where(
                    Category.name == fallback_name,
                    Category.kind == data.kind,
                    or_(Category.user_id == user.id, Category.user_id.is_(None)),
                )
            )
        )
        tx_types = ("income",) if data.kind == "income" else ("expense", "refund")
        txs = db.scalars(
            select(Transaction).where(
                Transaction.user_id == user.id,
                Transaction.type.in_(tx_types),
            )
        ).all()
        for tx in txs:
            if tx.category_id is None or tx.category_id in fallback_ids:
                if tx.description and pattern in normalize(tx.description):
                    tx.category_id = cat.id
                    updated += 1

    db.commit()
    db.refresh(rule)
    return _rule_out(rule, cat, updated_existing=updated)


@router.delete("/rules/{rid}", status_code=204)
def delete_rule(rid: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    rule = db.get(TransactionRule, rid)
    if not rule or rule.user_id != user.id:
        raise HTTPException(404, "Không tìm thấy quy tắc")
    db.delete(rule)
    db.commit()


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
