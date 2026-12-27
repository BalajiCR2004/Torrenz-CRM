from django.contrib import admin
from django.conf import settings
from django.urls import path, include, re_path
from django.views.static import serve

urlpatterns = [
    path("admin/", admin.site.urls),
    re_path(r"^static/(?P<path>.*)$", serve, {"document_root": settings.STATIC_ROOT}),
    path("api/auth/", include("apps.accounts.urls")),
    path("api/customers/", include("apps.customers.urls")),
    path("api/catalog/", include("apps.catalog.urls")),
    path("api/orders/", include("apps.orders.urls")),
    path("api/faqs/", include("apps.faqs.urls")),
    path("api/flows/", include("apps.flows.urls")),
    path("api/inbox/", include("apps.inbox.urls")),
    path("api/ai/", include("apps.ai_engine.urls")),
    path("api/whatsapp/", include("apps.whatsapp.urls")),
    path("api/analytics/", include("apps.analytics.urls")),
    path("api/audit-logs/", include("apps.audit_logs.urls")),
    path("api/monitoring/", include("apps.monitoring.urls")),
]
