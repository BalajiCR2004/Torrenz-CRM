from django.contrib import admin
from .models import Conversation, Message


@admin.register(Conversation)
class ConversationAdmin(admin.ModelAdmin):
    list_display = ("id", "customer", "assigned_to", "mode", "status", "last_message_at")
    list_filter = ("mode", "status")
    search_fields = ("customer__name", "customer__phone")


@admin.register(Message)
class MessageAdmin(admin.ModelAdmin):
    list_display = ("id", "conversation", "sender_type", "detected_lang", "status", "created_at")
    list_filter = ("sender_type", "detected_lang", "status")
    search_fields = ("content",)
