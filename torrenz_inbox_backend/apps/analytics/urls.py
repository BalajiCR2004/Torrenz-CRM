from django.urls import path
from .views import dashboard_analytics_view

urlpatterns = [path("summary/", dashboard_analytics_view, name="analytics_summary")]
