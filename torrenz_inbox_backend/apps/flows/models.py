from django.db import models
from apps.inbox.models import Conversation


class WorkflowFlow(models.Model):
    name = models.CharField(max_length=150)
    trigger_keywords = models.CharField(
        max_length=300,
        help_text="Comma-separated keywords, e.g. bajaj,emi,eligibility",
    )
    required_fields = models.JSONField(
        default=list,
        help_text='List of field keys, e.g. ["phone_number", "console_name", "console_price"]',
    )
    target_group_id = models.CharField(max_length=150, blank=True, default="")
    target_group_name = models.CharField(max_length=150, default="Bajaj Group")
    group_message_template = models.TextField(
        default="New {{flow_name}} Request:\nPhone: {{phone_number}}\nConsole: {{console_name}}\nPrice: ₹{{console_price}}"
    )
    customer_reply_template = models.TextField(
        default="Update on your {{flow_name}} request: {{group_reply}}"
    )
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self) -> str:
        return self.name


class FlowSession(models.Model):
    class Status(models.TextChoices):
        COLLECTING = "COLLECTING", "Collecting Info"
        SENT_TO_GROUP = "SENT_TO_GROUP", "Sent to Group"
        COMPLETED = "COMPLETED", "Completed"

    conversation = models.ForeignKey(Conversation, on_delete=models.CASCADE, related_name="flow_sessions")
    flow = models.ForeignKey(WorkflowFlow, on_delete=models.CASCADE)
    collected_data = models.JSONField(default=dict, blank=True)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.COLLECTING)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)


class FlowSubmission(models.Model):
    session = models.OneToOneField(FlowSession, on_delete=models.CASCADE, related_name="submission")
    rendered_group_message = models.TextField()
    group_message_id = models.CharField(max_length=150, blank=True, default="")
    group_reply = models.TextField(blank=True, default="")
    replied_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]
