from django.contrib import admin
from .models import Faq


@admin.register(Faq)
class FaqAdmin(admin.ModelAdmin):
    list_display = ("question", "language", "is_active", "created_at")
    list_filter = ("language", "is_active")
    search_fields = ("question", "answer")
