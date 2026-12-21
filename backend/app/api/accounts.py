import uuid

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import BankAccount, Transaction, User
from ..schemas import AccountIn, AccountOut, AccountUpdate
from ..security import current_user
from ..services.balances import account_balance

router = APIRouter(prefix="/accounts", tags=["accounts"])


def _out(db: Session, a: BankAccount) -> AccountOut:
    return AccountOut(
        id=a.id, name=a.name, bank_name=a.bank_name, account_number=a.account_number,
        type=a.type, opening_balance=a.opening_balance, balance=account_balance(db, a),
        sync_enabled=a.sync_enabled, connection_status=a.connection_status,
        last_synced_at=a.last_synced_at)


def get_owned(db: Session, user: User, account_id: uuid.UUID) -> BankAccount:
    a = db.get(BankAccount, account_id)
    if not a or a.user_id != user.id or not a.is_active:
        raise HTTPException(404, "Không tìm thấy tài khoản")
    return a


@router.get("", response_model=list[AccountOut])
def list_accounts(user: User = Depends(current_user), db: Session = Depends(get_db)):
    accs = db.scalars(select(BankAccount).where(
        BankAccount.user_id == user.id, BankAccount.is_active).order_by(BankAccount.created_at)).all()
    return [_out(db, a) for a in accs]


@router.post("", response_model=AccountOut, status_code=201)
def create_account(data: AccountIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    a = BankAccount(user_id=user.id, **data.model_dump())
    db.add(a)
    db.commit()
    return _out(db, a)


@router.patch("/{account_id}", response_model=AccountOut)
def update_account(account_id: uuid.UUID, data: AccountUpdate,
                   user: User = Depends(current_user), db: Session = Depends(get_db)):
    a = get_owned(db, user, account_id)
    for k, v in data.model_dump(exclude_unset=True).items():
        setattr(a, k, v)
    db.commit()
    return _out(db, a)


@router.delete("/{account_id}", status_code=204)
def delete_account(account_id: uuid.UUID, user: User = Depends(current_user),
                   db: Session = Depends(get_db)):
    a = get_owned(db, user, account_id)
    has_tx = db.scalars(select(Transaction.id).where(
        (Transaction.bank_account_id == a.id) | (Transaction.transfer_account_id == a.id)).limit(1)).first()
    if has_tx:
        a.is_active = False  # lưu trữ để giữ lịch sử giao dịch
    else:
        db.delete(a)
    db.commit()
