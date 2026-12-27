from rest_framework import serializers, viewsets, filters
from rest_framework.response import Response
from .models import Category, Product
from .supabase_service import get_supabase_products, is_supabase_configured


class CategorySerializer(serializers.ModelSerializer):
    product_count = serializers.IntegerField(source="products.count", read_only=True)

    class Meta:
        model = Category
        fields = ["id", "name", "description", "product_count", "created_at"]


class ProductSerializer(serializers.ModelSerializer):
    category_name = serializers.CharField(source="category.name", read_only=True, default="")

    class Meta:
        model = Product
        fields = [
            "id", "category", "category_name", "name", "sku", "description",
            "specs", "price", "stock", "warranty_months", "is_active", "created_at", "updated_at",
        ]


class CategoryViewSet(viewsets.ModelViewSet):
    queryset = Category.objects.all()
    serializer_class = CategorySerializer


class ProductViewSet(viewsets.ModelViewSet):
    queryset = Product.objects.select_related("category").all()
    serializer_class = ProductSerializer
    filter_backends = [filters.SearchFilter]
    search_fields = ["name", "sku", "description"]

    def list(self, request, *args, **kwargs):
        if is_supabase_configured():
            items = get_supabase_products()
            mapped = [
                {
                    "id": p.get("id"),
                    "name": p.get("name", ""),
                    "category_name": p.get("category", ""),
                    "brand": p.get("brand", ""),
                    "price": p.get("price", 0),
                    "mrp": p.get("mrp", 0),
                    "stock": p.get("stock", 0),
                    "condition": p.get("condition", ""),
                    "warranty_months": 0,
                }
                for p in items
            ]
            return Response(mapped)
        return super().list(request, *args, **kwargs)
