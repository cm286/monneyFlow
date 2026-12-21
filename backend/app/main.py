from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import inspect, text

from .api import accounts, auth, budgets, categories, reports, sepay, transactions
from .db import Base, SessionLocal, engine
from .services.seed import seed_system_categories


def _ensure_columns():
    insp = inspect(engine)
    if "bank_accounts" in insp.get_table_names():
        cols = {c["name"] for c in insp.get_columns("bank_accounts")}
        if "account_number" not in cols:
            with engine.begin() as conn:
                conn.execute(text("ALTER TABLE bank_accounts ADD COLUMN account_number VARCHAR(50) DEFAULT ''"))


@asynccontextmanager
async def lifespan(app: FastAPI):
    Base.metadata.create_all(engine)
    _ensure_columns()
    with SessionLocal() as db:
        seed_system_categories(db)
    yield


app = FastAPI(title="MoneyFlow API", version="0.1.0", lifespan=lifespan)
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

for r in (auth.router, accounts.router, categories.router, transactions.router,
          budgets.router, reports.router, sepay.router):
    app.include_router(r, prefix="/api/v1")


@app.get("/health")
def health():
    return {"status": "ok"}
