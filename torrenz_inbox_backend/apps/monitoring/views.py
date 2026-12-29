from django.db import connection
from django.conf import settings
import redis
from config.runtime_env import get_runtime_env
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response


@api_view(["GET"])
@permission_classes([AllowAny])
def health_view(request):
    db_ok = True
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
    except Exception:
        db_ok = False

    redis_ok = True
    try:
        r = redis.from_url(settings.REDIS_URL)
        r.ping()
    except Exception:
        redis_ok = False

    return Response({
        "status": "healthy" if (db_ok and redis_ok) else "degraded",
        "postgres": "up" if db_ok else "down",
        "redis": "up" if redis_ok else "down",
        "whatsapp_mode": "CLOUD_API" if get_runtime_env("WHATSAPP_ACCESS_TOKEN") else "SIMULATOR",
    })
