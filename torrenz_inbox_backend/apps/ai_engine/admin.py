from django.contrib import admin
from .models import AiConfig, AiUsageLog


@admin.register(AiConfig)
class AiConfigAdmin(admin.ModelAdmin):
    list_display = ("provider", "model", "temperature", "is_enabled", "updated_at")


@admin.register(AiUsageLog)
class AiUsageLogAdmin(admin.ModelAdmin):
    list_display = ("model", "detected_language", "prompt_tokens", "completion_tokens", "escalated", "created_at")
    list_filter = ("detected_language", "escalated")
