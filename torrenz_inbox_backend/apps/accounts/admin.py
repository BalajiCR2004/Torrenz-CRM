from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin
from .models import User


@admin.register(User)
class UserAdmin(BaseUserAdmin):
    list_display = ("email", "username", "role", "is_active", "is_staff", "created_at")
    list_filter = ("role", "is_active")
    search_fields = ("email", "username", "phone")
    fieldsets = BaseUserAdmin.fieldsets + (
        ("Torrenz CRM", {"fields": ("role", "phone")}),
    )
