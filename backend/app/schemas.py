import uuid
from datetime import date, datetime, timezone
from decimal import Decimal
from typing import Literal, Optional

from pydantic import BaseModel, EmailStr, Field

TxType = Literal["income", "expense", "transfer", "refund", "adjustment"]


def _now():
    return datetime.now(timezone.utc).replace(tzinfo=None)


class RegisterIn(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    display_name: str = ""


class LoginIn(BaseModel):
    email: EmailStr
    password: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"


class ProfileOut(BaseModel):
    id: uuid.UUID
    email: str
    display_name: str
    currency: str


class ProfileUpdate(BaseModel):
    display_name: Optional[str] = Field(None, max_length=100)


class AccountIn(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    bank_name: str = ""
    account_number: str = Field("", max_length=50)
    type: Literal["cash", "bank"] = "bank"
    opening_balance: Decimal = Decimal(0)
    sync_enabled: bool = False


class AccountUpdate(BaseModel):
    name: Optional[str] = Field(None, min_length=1, max_length=100)
    bank_name: Optional[str] = None
    account_number: Optional[str] = Field(None, max_length=50)
    sync_enabled: Optional[bool] = None


class AccountOut(BaseModel):
    id: uuid.UUID
    name: str
    bank_name: str
    account_number: str
    type: str
    opening_balance: Decimal
    balance: Decimal
    sync_enabled: bool
    connection_status: str
    last_synced_at: Optional[datetime]


class CategoryIn(BaseModel):
    kind: Literal["income", "expense"]
    name: str = Field(min_length=1, max_length=100)
    icon: str = "category"
    color: str = "#64748B"


class CategoryUpdate(BaseModel):
    name: Optional[str] = Field(None, min_length=1, max_length=100)
    icon: Optional[str] = None
    color: Optional[str] = None


class CategoryOut(BaseModel):
    id: uuid.UUID
    kind: str
    name: str
    icon: str
    color: str
    is_system: bool


class TransactionRuleIn(BaseModel):
    pattern: str = Field(min_length=1, max_length=100)
    kind: Literal["income", "expense"]
    category_id: uuid.UUID
    priority: int = 200
    apply_existing: bool = True


class TransactionRuleOut(BaseModel):
    id: uuid.UUID
    pattern: str
    kind: str
    category_id: uuid.UUID
    category_name: str
    category_color: str
    priority: int
    updated_existing: int = 0


class TransactionIn(BaseModel):
    type: TxType
    amount: Decimal = Field(max_digits=18, decimal_places=2)
    bank_account_id: uuid.UUID
    category_id: Optional[uuid.UUID] = None
    description: str = Field("", max_length=255)
    note: str = ""
    transaction_date: datetime = Field(default_factory=_now)
    transfer_account_id: Optional[uuid.UUID] = None
    refund_of_id: Optional[uuid.UUID] = None
    transaction_id: Optional[str] = Field(None, max_length=100)
    source: str = "manual"


class TransactionUpdate(BaseModel):
    amount: Optional[Decimal] = Field(None, max_digits=18, decimal_places=2)
    bank_account_id: Optional[uuid.UUID] = None
    category_id: Optional[uuid.UUID] = None
    description: Optional[str] = Field(None, max_length=255)
    note: Optional[str] = None
    transaction_date: Optional[datetime] = None
    transfer_account_id: Optional[uuid.UUID] = None
    save_rule: bool = False


class BudgetAlert(BaseModel):
    budget_id: uuid.UUID
    category_name: str
    percent: float
    level: str


class TransactionOut(BaseModel):
    id: uuid.UUID
    type: str
    amount: Decimal
    description: str
    note: str
    transaction_date: datetime
    bank_account_id: uuid.UUID
    account_name: str
    transfer_account_id: Optional[uuid.UUID]
    category_id: Optional[uuid.UUID]
    category_name: Optional[str]
    category_icon: Optional[str]
    category_color: Optional[str]
    source: str
    status: str
    refund_of_id: Optional[uuid.UUID]
    budget_alerts: list[BudgetAlert] = []


class DaySummary(BaseModel):
    date: date
    income: Decimal
    expense: Decimal
    items: list[TransactionOut]


class BudgetIn(BaseModel):
    category_id: Optional[uuid.UUID] = None  # null = ngân sách tổng của tháng
    month: date
    limit_amount: Decimal = Field(gt=0, max_digits=18, decimal_places=2)


class BudgetUpdate(BaseModel):
    limit_amount: Decimal = Field(gt=0, max_digits=18, decimal_places=2)


class BudgetOut(BaseModel):
    id: uuid.UUID
    category_id: Optional[uuid.UUID]
    category_name: str
    category_color: Optional[str]
    month: date
    limit_amount: Decimal
    spent: Decimal
    remaining: Decimal
    percent: float
    level: str  # ok | warning(70) | critical(90) | exceeded(100)


class SepayWebhookIn(BaseModel):
    id: int | str
    gateway: Optional[str] = ""
    transactionDate: Optional[str] = ""
    accountNumber: str = ""
    code: Optional[str] = None
    content: Optional[str] = ""
    transferType: Literal["in", "out"]
    transferAmount: Decimal = Field(gt=0, max_digits=18, decimal_places=2)
    accumulated: Optional[Decimal] = None
    subAccount: Optional[str] = ""
    referenceCode: Optional[str] = ""
    description: Optional[str] = ""


class SepayConfigIn(BaseModel):
    api_token: Optional[str] = Field(None, max_length=500)
    webhook_api_key: Optional[str] = Field(None, max_length=255)


class SepayConfigOut(BaseModel):
    has_api_token: bool
    api_token_masked: str
    has_webhook_key: bool
    webhook_key_masked: str
    webhook_url: str


class SepaySyncIn(BaseModel):
    account_id: Optional[uuid.UUID] = None
    limit: int = Field(50, ge=1, le=200)


class SepayTestWebhookIn(BaseModel):
    account_id: uuid.UUID
    transfer_type: Literal["in", "out"] = "in"
    amount: Decimal = Field(default=Decimal("50000"), gt=0, max_digits=18, decimal_places=2)
    content: str = Field(default="MBBANK CHUYEN KHOAN TEST SEPAY", max_length=255)


class SepaySyncOut(BaseModel):
    imported: int
    skipped: int
    accounts_synced: int
    message: str


class SyncLogOut(BaseModel):
    id: uuid.UUID
    bank_account_id: uuid.UUID
    account_name: str
    started_at: datetime
    status: str
    imported: int
    error_message: str
