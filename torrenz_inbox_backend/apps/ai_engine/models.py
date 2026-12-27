from django.db import models


class AiConfig(models.Model):
    provider = models.CharField(max_length=40, default="openai")
    model = models.CharField(max_length=80, default="gpt-4o-mini")
    system_prompt = models.TextField(
        default=(
            "You are Torrenz Inbox AI assistant. Answer ONLY using the provided "
            "product catalog and FAQs. Never invent prices, stock, discounts, or warranties. "
            "If unsure or if the customer asks for a discount/negotiation, politely escalate to human staff."
        )
    )
    temperature = models.FloatField(default=0.2)
    is_enabled = models.BooleanField(default=True)
    updated_at = models.DateTimeField(auto_now=True)


class AiUsageLog(models.Model):
    model = models.CharField(max_length=80)
    detected_language = models.CharField(max_length=16, default="EN")
    prompt_tokens = models.IntegerField(default=0)
    completion_tokens = models.IntegerField(default=0)
    escalated = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)
