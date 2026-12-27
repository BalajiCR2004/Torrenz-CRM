from rest_framework import serializers, viewsets
from apps.accounts.permissions import IsOwnerOrAdmin
from .models import AuditLog


class AuditLogSerializer(serializers.ModelSerializer):
    user_email = serializers.CharField(source="user.email", read_only=True, default="System")

    class Meta:
        model = AuditLog
        fields = ["id", "user", "user_email", "action", "entity", "entity_id", "metadata", "created_at"]


class AuditLogViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = AuditLog.objects.select_related("user").all()
    serializer_class = AuditLogSerializer
    permission_classes = [IsOwnerOrAdmin]
