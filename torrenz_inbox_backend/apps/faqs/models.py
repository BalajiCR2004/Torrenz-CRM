from django.db import models


class Faq(models.Model):
    question = models.CharField(max_length=500)
    answer = models.TextField()
    language = models.CharField(max_length=16, default="EN")
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return self.question[:80]
