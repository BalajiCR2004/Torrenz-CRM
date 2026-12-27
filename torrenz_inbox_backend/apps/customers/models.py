from django.db import models


class Customer(models.Model):
    class Language(models.TextChoices):
        EN = "EN", "English"
        TA = "TA", "Tamil"
        TANGLISH = "TANGLISH", "Tanglish"
        HI = "HI", "Hindi"

    phone = models.CharField(max_length=32, unique=True)
    name = models.CharField(max_length=150, blank=True, default="")
    preferred_language = models.CharField(
        max_length=16, choices=Language.choices, default=Language.EN
    )
    notes = models.TextField(blank=True, default="")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-updated_at"]

    def __str__(self) -> str:
        return f"{self.name or self.phone} ({self.phone})"
