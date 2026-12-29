import os
import ssl
from urllib.parse import parse_qs, unquote, urlparse
from .base import *  # noqa: F401, F403

DEBUG = False
SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
SESSION_COOKIE_SECURE = True
CSRF_COOKIE_SECURE = True

# Allow configuring Postgres via a single DATABASE_URL (e.g. Supabase pooler URI)
# or individual POSTGRES_* environment variables from base.py.
_database_url = os.getenv("DATABASE_URL", "").strip()
if _database_url:
    _parsed = urlparse(_database_url)
    _query = parse_qs(_parsed.query)
    DATABASES["default"] = {  # noqa: F405
        "ENGINE": "django.db.backends.postgresql",
        "NAME": _parsed.path.lstrip("/") or "postgres",
        "USER": unquote(_parsed.username or ""),
        "PASSWORD": unquote(_parsed.password or ""),
        "HOST": _parsed.hostname or "",
        "PORT": str(_parsed.port or 5432),
        "OPTIONS": {
            "sslmode": _query.get("sslmode", [os.getenv("POSTGRES_SSLMODE", "require")])[0],
        },
        "CONN_MAX_AGE": int(os.getenv("POSTGRES_CONN_MAX_AGE", "60")),
    }
else:
    DATABASES["default"]["OPTIONS"] = {  # noqa: F405
        "sslmode": os.getenv("POSTGRES_SSLMODE", "require"),
    }
    DATABASES["default"]["CONN_MAX_AGE"] = int(os.getenv("POSTGRES_CONN_MAX_AGE", "60"))

# Restrict ALLOWED_HOSTS in production via comma-separated env var.
# Example: ALLOWED_HOSTS=.onrender.com,api.yourdomain.com
ALLOWED_HOSTS = [h.strip() for h in os.getenv("ALLOWED_HOSTS", ".onrender.com").split(",") if h.strip()]

# Free-tier single-service mode: run Celery tasks inline when no paid worker is deployed.
CELERY_TASK_ALWAYS_EAGER = os.getenv("CELERY_TASK_ALWAYS_EAGER", "false").lower() == "true"
CELERY_TASK_EAGER_PROPAGATES = True

# Support TLS Redis URLs (rediss://) such as Upstash Redis.
_redis_url = os.getenv("REDIS_URL", "").strip()
if _redis_url.startswith("rediss://"):
    CELERY_BROKER_USE_SSL = {"ssl_cert_reqs": ssl.CERT_NONE}
    CELERY_REDIS_BACKEND_USE_SSL = {"ssl_cert_reqs": ssl.CERT_NONE}
elif not _redis_url:
    # Single-instance fallback when running without Redis.
    CHANNEL_LAYERS = {
        "default": {
            "BACKEND": "channels.layers.InMemoryChannelLayer",
        },
    }
