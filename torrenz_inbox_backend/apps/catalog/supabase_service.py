import httpx
from django.conf import settings


def _headers() -> dict:
    key = settings.SUPABASE_SERVICE_ROLE_KEY
    return {
        "apikey": key,
        "Authorization": f"Bearer {key}",
        "User-Agent": "TorrenzInboxBackend/1.0",
    }


def is_supabase_configured() -> bool:
    return bool(settings.SUPABASE_URL and settings.SUPABASE_SERVICE_ROLE_KEY)


def fetch_table(table: str, params: dict | None = None) -> list[dict]:
    if not is_supabase_configured():
        return []
    url = f"{settings.SUPABASE_URL}/rest/v1/{table}"
    r = httpx.get(url, headers=_headers(), params=params or {"select": "*"}, timeout=10.0)
    r.raise_for_status()
    return r.json()


def get_supabase_products() -> list[dict]:
    return fetch_table("products", {"select": "*", "order": "created_at.desc"})


def get_supabase_offers() -> list[dict]:
    return fetch_table("offer_drops", {"select": "*", "active": "eq.true", "order": "display_order.asc"})


def get_supabase_store_settings() -> dict | None:
    rows = fetch_table("store_settings", {"select": "*", "limit": "1"})
    return rows[0] if rows else None
