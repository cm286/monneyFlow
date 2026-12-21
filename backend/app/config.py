import os


class Settings:
    DATABASE_URL = os.getenv("DATABASE_URL", "sqlite:///./moneyflow.db")
    SECRET_KEY = os.getenv("SECRET_KEY", "dev-secret-change-me")
    TOKEN_MINUTES = int(os.getenv("TOKEN_MINUTES", "43200"))
    SEPAY_API_TOKEN = os.getenv("SEPAY_API_TOKEN", "")
    SEPAY_WEBHOOK_API_KEY = os.getenv("SEPAY_WEBHOOK_API_KEY", "")
    SEPAY_API_BASE = os.getenv("SEPAY_API_BASE", "https://my.sepay.vn/userapi")


settings = Settings()
