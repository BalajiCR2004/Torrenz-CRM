from django.contrib import admin
from .models import Order, OrderItem


class OrderItemInline(admin.TabularInline):
    model = OrderItem
    extra = 1


@admin.register(Order)
class OrderAdmin(admin.ModelAdmin):
    list_display = ("id", "customer", "assigned_to", "status", "total_amount", "created_at")
    list_filter = ("status",)
    search_fields = ("customer__name", "customer__phone")
    inlines = [OrderItemInline]
