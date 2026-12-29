from contextvars import ContextVar
from urllib.parse import urlparse
from django.conf import settings

# Request-scoped runtime environment overrides sent by the authenticated app.
# Stored strictly in memory for the lifetime of a single HTTP request.
# Never persisted to the database, disk, cache, or logs.
_runtime_env_var: ContextVar[dict[str, str] | None] = ContextVar("torrenz_runtime_env", default=None)

ENV_HEADER_MAP: dict[str, str] = {
    "HTTP_X_ENV_SUPABASE_URL": "SUPABASE_URL",
    "HTTP_X_ENV_SUPABASE_ANON_KEY": "SUPABASE_ANON_KEY",
    "HTTP_X_ENV_SUPABASE_SERVICE_ROLE_KEY": "SUPABASE_SERVICE_ROLE_KEY",
    "HTTP_X_ENV_GEMINI_API_KEY": "GEMINI_API_KEY",
    "HTTP_X_ENV_GEMINI_MODEL": "GEMINI_MODEL",
    "HTTP_X_ENV_OPENAI_API_KEY": "OPENAI_API_KEY",
    "HTTP_X_ENV_OPENAI_MODEL": "OPENAI_MODEL",
    "HTTP_X_ENV_WHATSAPP_ACCESS_TOKEN": "WHATSAPP_ACCESS_TOKEN",
    "HTTP_X_ENV_WHATSAPP_PHONE_NUMBER_ID": "WHATSAPP_PHONE_NUMBER_ID",
    "HTTP_X_ENV_WHATSAPP_VERIFY_TOKEN": "WHATSAPP_VERIFY_TOKEN",
    "HTTP_X_ENV_WHATSAPP_APP_SECRET": "WHATSAPP_APP_SECRET",
}

CORS_RUNTIME_ENV_HEADERS: tuple[str, ...] = (
    "x-env-supabase-url",
    "x-env-supabase-anon-key",
    "x-env-supabase-service-role-key",
    "x-env-gemini-api-key",
    "x-env-gemini-model",
    "x-env-openai-api-key",
    "x-env-openai-model",
    "x-env-whatsapp-access-token",
    "x-env-whatsapp-phone-number-id",
    "x-env-whatsapp-verify-token",
    "x-env-whatsapp-app-secret",
)

# Public endpoints ignore client-supplied env overrides.
_IGNORED_PATH_PREFIXES: tuple[str, ...] = (
    "/api/whatsapp/webhook/",
    "/api/monitoring/health/",
)


def _is_valid_supabase_url(value: str) -> bool:
    parsed = urlparse(value)
    if parsed.scheme == "https" and parsed.netloc:
        return True
    if parsed.scheme == "http" and parsed.hostname in {"localhost", "127.0.0.1"}:
        return True
    return False


class RuntimeEnvMiddleware:
    """Reads optional X-Env-* headers into a request-scoped ContextVar."""

    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        if request.path.startswith(_IGNORED_PATH_PREFIXES):
            return self.get_response(request)

        overrides: dict[str, str] = {}
        for meta_key, env_key in ENV_HEADER_MAP.items():
            raw = request.META.get(meta_key, "")
            value = raw.strip() if isinstance(raw, str) else ""
            if not value:
                continue
            if env_key == "SUPABASE_URL":
                value = value.rstrip("/")
                if not _is_valid_supabase_url(value):
                    continue
            overrides[env_key] = value

        if not overrides:
            return self.get_response(request)

        token = _runtime_env_var.set(overrides)
        try:
            return self.get_response(request)
        finally:
            _runtime_env_var.reset(token)


def get_runtime_env(key: str, default: str = "") -> str:
    """Returns request-scoped override if provided, otherwise falls back to Django settings."""
    overrides = _runtime_env_var.get()
    if overrides and key in overrides:
        return overrides[key]
    value = getattr(settings, key, default)
    if value is None:
        return default
    return str(value)
