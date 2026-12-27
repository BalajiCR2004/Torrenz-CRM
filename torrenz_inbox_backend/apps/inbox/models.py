from django.conf import settings
from django.db import models
from apps.customers.models import Customer


class Conversation(models.Model):
    class Mode(models.TextChoices):
        AI = "AI", "AI Mode"
        HUMAN = "HUMAN", "Human Takeover"

    class Status(models.TextChoices):
        OPEN = "OPEN", "Open"
        RESOLVED = "RESOLVED", "Resolved"

    customer = models.OneToOneField(
        Customer, on_delete=models.CASCADE, related_name="conversation"
    )
    assigned_to = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True
    )
    mode = models.CharField(max_length=16, choices=Mode.choices, default=Mode.AI)
    status = models.CharField(max_length=16, choices=Status.choices, default=Status.OPEN)
    last_message_at = models.DateTimeField(auto_now=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-last_message_at"]


class Message(models.Model):
    class SenderType(models.TextChoices):
        CUSTOMER = "CUSTOMER", "Customer"
        AI = "AI", "AI"
        STAFF = "STAFF", "Staff"

    class DeliveryStatus(models.TextChoices):
        QUEUED = "QUEUED", "Queued"
        SENT = "SENT", "Sent"
        DELIVERED = "DELIVERED", "Delivered"
        FAILED = "FAILED", "Failed"

    conversation = models.ForeignKey(
        Conversation, on_delete=models.CASCADE, related_name="messages"
    )
    sender_type = models.CharField(max_length=16, choices=SenderType.choices)
    sender = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True
    )
    content = models.TextField()
    detected_lang = models.CharField(max_length=16, default="EN")
    wa_message_id = models.CharField(max_length=128, blank=True, default="")
    status = models.CharField(
        max_length=16, choices=DeliveryStatus.choices, default=DeliveryStatus.SENT
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["created_at"]
