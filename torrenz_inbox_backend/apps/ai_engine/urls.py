from django.urls import path
from .views import ai_config_view, ai_playground_view

urlpatterns = [
    path("config/", ai_config_view, name="ai_config"),
    path("playground/", ai_playground_view, name="ai_playground"),
]
