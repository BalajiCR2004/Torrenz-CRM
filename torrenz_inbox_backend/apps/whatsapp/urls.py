from django.urls import path
from .views import whatsapp_status_view, simulate_incoming_view, whatsapp_webhook_view

urlpatterns = [
    path("status/", whatsapp_status_view, name="whatsapp_status"),
    path("simulate/", simulate_incoming_view, name="whatsapp_simulate"),
    path("webhook/", whatsapp_webhook_view, name="whatsapp_webhook"),
]
