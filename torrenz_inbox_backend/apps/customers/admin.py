from django.contrib import admin
from .models import Customer


@admin.register(Customer)
class CustomerAdmin(admin.ModelAdmin):
    list_display = ("name", "phone", "preferred_language", "updated_at")
    list_filter = ("preferred_language",)
    search_fields = ("name", "phone")
