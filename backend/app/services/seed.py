from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import Category

EXPENSE = [
    ("Ăn uống", "restaurant", "#F97316"), ("Di chuyển", "directions_car", "#3B82F6"),
    ("Mua sắm", "shopping_bag", "#EC4899"), ("Học tập", "school", "#8B5CF6"),
    ("Giải trí", "movie", "#EAB308"), ("Nhà ở", "home", "#14B8A6"),
    ("Sức khỏe", "favorite", "#EF4444"), ("Hóa đơn", "receipt_long", "#06B6D4"),
    ("Khác", "more_horiz", "#64748B"),
]
INCOME = [
    ("Lương", "payments", "#10B981"), ("Làm thêm", "work", "#22C55E"),
    ("Gia sư", "menu_book", "#84CC16"), ("Thưởng", "card_giftcard", "#F59E0B"),
    ("Đầu tư", "trending_up", "#0EA5E9"), ("Thu nhập khác", "add_circle", "#64748B"),
]


def seed_system_categories(db: Session) -> None:
    if db.scalars(select(Category).where(Category.user_id.is_(None))).first():
        return
    for kind, items in (("expense", EXPENSE), ("income", INCOME)):
        for name, icon, color in items:
            db.add(Category(user_id=None, kind=kind, name=name, icon=icon, color=color))
    db.commit()
