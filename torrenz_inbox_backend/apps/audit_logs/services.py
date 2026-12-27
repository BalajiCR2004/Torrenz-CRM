from .models import AuditLog


def log_action(user, action: str, entity: str, entity_id: str = "", metadata: dict | None = None):
    AuditLog.objects.create(
        user=user if (user and getattr(user, "is_authenticated", False)) else None,
        action=action,
        entity=entity,
        entity_id=str(entity_id),
        metadata=metadata or {},
    )
