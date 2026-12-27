from django.db.models import Sum
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from apps.ai_engine.models import AiUsageLog
from apps.catalog.models import Product
from apps.customers.models import Customer
from apps.inbox.models import Conversation, Message
from apps.orders.models import Order


@api_view(["GET"])
@permission_classes([IsAuthenticated])
def dashboard_analytics_view(request):
    total_revenue = Order.objects.exclude(status="CANCELLED").aggregate(total=Sum("total_amount"))["total"] or 0
    return Response({
        "customers_count": Customer.objects.count(),
        "products_count": Product.objects.filter(is_active=True).count(),
        "open_conversations": Conversation.objects.filter(status="OPEN").count(),
        "human_takeover_count": Conversation.objects.filter(mode="HUMAN").count(),
        "total_messages": Message.objects.count(),
        "orders_count": Order.objects.count(),
        "total_revenue": float(total_revenue),
        "ai_calls_count": AiUsageLog.objects.count(),
        "ai_escalations_count": AiUsageLog.objects.filter(escalated=True).count(),
    })
