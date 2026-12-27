from django.urls import path
from .views import health_view

urlpatterns = [path("health/", health_view, name="monitoring_health")]
