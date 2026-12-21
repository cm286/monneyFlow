"""Phân loại giao dịch theo luật (rule-based). Có thể thay bằng AI ở Phase 4."""
import unicodedata
import uuid
from typing import Optional

from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from ..models import Category, TransactionRule

# (từ khóa đã chuẩn hóa, tên danh mục, loại). Từ khóa dài/cụ thể đặt trước.
DEFAULT_RULES = [
    ("GRAB FOOD", "Ăn uống", "expense"), ("GRABFOOD", "Ăn uống", "expense"),
    ("SHOPEE FOOD", "Ăn uống", "expense"), ("SHOPEEFOOD", "Ăn uống", "expense"),
    ("BAEMIN", "Ăn uống", "expense"), ("HIGHLANDS", "Ăn uống", "expense"),
    ("GRAB BIKE", "Di chuyển", "expense"), ("GRAB CAR", "Di chuyển", "expense"),
    ("GRABBIKE", "Di chuyển", "expense"), ("XANH SM", "Di chuyển", "expense"),
    ("XANG", "Di chuyển", "expense"),
    ("SHOPEE", "Mua sắm", "expense"), ("LAZADA", "Mua sắm", "expense"),
    ("TIKI", "Mua sắm", "expense"),
    ("GOOGLE PLAY", "Giải trí", "expense"), ("NETFLIX", "Giải trí", "expense"),
    ("SPOTIFY", "Giải trí", "expense"), ("YOUTUBE", "Giải trí", "expense"),
    ("THANH TOAN DIEN", "Hóa đơn", "expense"), ("TIEN DIEN", "Hóa đơn", "expense"),
    ("TIEN NUOC", "Hóa đơn", "expense"), ("INTERNET", "Hóa đơn", "expense"),
    ("VIETTEL", "Hóa đơn", "expense"), ("VNPT", "Hóa đơn", "expense"),
    ("TIEN NHA", "Nhà ở", "expense"), ("TIEN TRO", "Nhà ở", "expense"),
    ("HOC PHI", "Học tập", "expense"), ("KHAM BENH", "Sức khỏe", "expense"),
    ("NHA THUOC", "Sức khỏe", "expense"),
    ("GIA SU", "Gia sư", "income"), ("LAM THEM", "Làm thêm", "income"),
    ("LUONG", "Lương", "income"), ("THUONG", "Thưởng", "income"),
]
FALLBACK = {"expense": "Khác", "income": "Thu nhập khác"}


def normalize(text: str) -> str:
    t = unicodedata.normalize("NFD", text.replace("đ", "d").replace("Đ", "D"))
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    return " ".join(t.upper().split())


def _find_category(db: Session, user_id: uuid.UUID, name: str, kind: str) -> Optional[Category]:
    q = select(Category).where(
        Category.name == name, Category.kind == kind,
        or_(Category.user_id == user_id, Category.user_id.is_(None)),
    ).order_by(Category.user_id.is_(None))  # ưu tiên danh mục của user
    return db.scalars(q).first()


def classify(db: Session, user_id: uuid.UUID, description: str, kind: str) -> Optional[uuid.UUID]:
    text = normalize(description)
    if text:
        rules = db.scalars(select(TransactionRule).where(
            TransactionRule.user_id == user_id, TransactionRule.kind == kind
        ).order_by(TransactionRule.priority.desc(), func.length(TransactionRule.pattern).desc())).all()
        for r in rules:
            if r.pattern in text:
                return r.category_id
        for pattern, name, k in DEFAULT_RULES:
            if k == kind and pattern in text:
                cat = _find_category(db, user_id, name, kind)
                if cat:
                    return cat.id
    cat = _find_category(db, user_id, FALLBACK[kind], kind)
    return cat.id if cat else None
