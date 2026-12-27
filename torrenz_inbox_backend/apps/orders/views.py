from rest_framework import serializers, viewsets
from .models import Order, OrderItem


class OrderItemSerializer(serializers.ModelSerializer):
    product_name = serializers.CharField(source="product.name", read_only=True)

    class Meta:
        model = OrderItem
        fields = ["id", "product", "product_name", "quantity", "unit_price"]


class OrderSerializer(serializers.ModelSerializer):
    customer_name = serializers.CharField(source="customer.name", read_only=True)
    customer_phone = serializers.CharField(source="customer.phone", read_only=True)
    items = OrderItemSerializer(many=True, read_only=True)

    class Meta:
        model = Order
        fields = [
            "id", "customer", "customer_name", "customer_phone",
            "assigned_to", "status", "total_amount", "notes",
            "items", "created_at", "updated_at",
        ]


class OrderViewSet(viewsets.ModelViewSet):
    queryset = Order.objects.select_related("customer", "assigned_to").prefetch_related("items__product").all()
    serializer_class = OrderSerializer
