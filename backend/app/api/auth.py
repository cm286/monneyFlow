from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import BankAccount, Profile, User
from ..schemas import LoginIn, ProfileOut, ProfileUpdate, RegisterIn, TokenOut
from ..security import create_token, current_user, hash_password, verify_password

router = APIRouter(tags=["auth"])


@router.post("/auth/register", response_model=TokenOut, status_code=201)
def register(data: RegisterIn, db: Session = Depends(get_db)):
    email = data.email.lower()
    if db.scalars(select(User).where(User.email == email)).first():
        raise HTTPException(409, "Email đã được đăng ký")
    user = User(email=email, password_hash=hash_password(data.password))
    db.add(user)
    db.flush()
    db.add(Profile(user_id=user.id, display_name=data.display_name))
    db.add(BankAccount(user_id=user.id, name="Tiền mặt", type="cash"))
    db.commit()
    return TokenOut(access_token=create_token(user.id))


@router.post("/auth/login", response_model=TokenOut)
def login(data: LoginIn, db: Session = Depends(get_db)):
    user = db.scalars(select(User).where(User.email == data.email.lower())).first()
    if not user or not verify_password(data.password, user.password_hash):
        raise HTTPException(401, "Email hoặc mật khẩu không đúng")
    return TokenOut(access_token=create_token(user.id))


def _profile_out(user: User) -> ProfileOut:
    return ProfileOut(id=user.id, email=user.email,
                      display_name=user.profile.display_name, currency=user.profile.currency)


@router.get("/me", response_model=ProfileOut)
def me(user: User = Depends(current_user)):
    return _profile_out(user)


@router.patch("/me", response_model=ProfileOut)
def update_me(data: ProfileUpdate, user: User = Depends(current_user), db: Session = Depends(get_db)):
    if data.display_name is not None:
        user.profile.display_name = data.display_name
    db.commit()
    return _profile_out(user)
