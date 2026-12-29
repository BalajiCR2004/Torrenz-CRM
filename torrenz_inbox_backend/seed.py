import os
import django

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings.dev")
django.setup()

from apps.accounts.models import User
from apps.ai_engine.models import AiConfig
from apps.catalog.models import Category, Product
from apps.customers.models import Customer
from apps.faqs.models import Faq
from apps.inbox.models import Conversation, Message
from apps.orders.models import Order, OrderItem


def run():
    # 0. Optional OWNER superuser from env (only created if missing; never resets password)
    admin_email = os.getenv("SUPERUSER_EMAIL", "").strip().lower()
    admin_password = os.getenv("SUPERUSER_PASSWORD", "")
    admin_username = os.getenv("SUPERUSER_USERNAME", "").strip() or (admin_email.split("@")[0] if admin_email else "")
    if admin_email and admin_password and not User.objects.filter(email__iexact=admin_email).exists():
        User.objects.create_superuser(
            username=admin_username,
            email=admin_email,
            password=admin_password,
            role=User.Role.OWNER,
        )
        print(f"Seeded OWNER superuser: {admin_email}")

    # 1. Categories
    consoles, _ = Category.objects.get_or_create(
        name="PlayStation Consoles", defaults={"description": "PS5, PS5 Slim, PS5 Pro & PS4 consoles"}
    )
    games, _ = Category.objects.get_or_create(
        name="PS5 & PS4 Games", defaults={"description": "Physical disc editions"}
    )
    accessories, _ = Category.objects.get_or_create(
        name="Controllers & Accessories", defaults={"description": "DualSense controllers, headsets, charging docks"}
    )

    # 2. Products
    p1, _ = Product.objects.get_or_create(
        sku="PS5-SLIM-DISC",
        defaults={
            "category": consoles,
            "name": "PlayStation 5 Slim (Disc Edition)",
            "description": "1TB SSD, 4K 120Hz gaming, Ultra HD Blu-ray disc drive",
            "specs": {"storage": "1TB SSD", "edition": "Disc", "resolution": "4K 120Hz"},
            "price": "54990.00",
            "stock": 7,
            "warranty_months": 12,
        },
    )
    p2, _ = Product.objects.get_or_create(
        sku="PS5-SLIM-DIGI",
        defaults={
            "category": consoles,
            "name": "PlayStation 5 Slim (Digital Edition)",
            "description": "1TB SSD, all-digital PS5 console",
            "specs": {"storage": "1TB SSD", "edition": "Digital", "resolution": "4K 120Hz"},
            "price": "44990.00",
            "stock": 10,
            "warranty_months": 12,
        },
    )
    p3, _ = Product.objects.get_or_create(
        sku="PS5-DS-WHITE",
        defaults={
            "category": accessories,
            "name": "DualSense Wireless Controller (White)",
            "description": "Haptic feedback, adaptive triggers, built-in mic",
            "specs": {"connectivity": "Bluetooth / USB-C", "color": "White"},
            "price": "5990.00",
            "stock": 18,
            "warranty_months": 6,
        },
    )
    Product.objects.get_or_create(
        sku="PS5-GAME-SP2",
        defaults={
            "category": games,
            "name": "Marvel's Spider-Man 2 (PS5 Disc)",
            "description": "Standard Edition physical disc for PS5",
            "specs": {"platform": "PS5", "format": "Physical Disc"},
            "price": "4999.00",
            "stock": 15,
            "warranty_months": 0,
        },
    )
    Product.objects.get_or_create(
        sku="PS5-GAME-GOWR",
        defaults={
            "category": games,
            "name": "God of War Ragnarök (PS5 Disc)",
            "description": "Standard Edition physical disc for PS5",
            "specs": {"platform": "PS5", "format": "Physical Disc"},
            "price": "4499.00",
            "stock": 12,
            "warranty_months": 0,
        },
    )

    # 3. FAQs
    Faq.objects.get_or_create(
        question="Do PS5 consoles come with official Sony India warranty?",
        defaults={
            "answer": "Yes, all brand-new PS5 consoles include 12 months official Sony India warranty.",
            "language": "EN",
        },
    )
    Faq.objects.get_or_create(
        question="Do you buy or exchange used PS4/PS5 discs?",
        defaults={
            "answer": "Yes, we accept scratch-free PS4 and PS5 game discs for store credit or exchange.",
            "language": "EN",
        },
    )

    # 4. Customers & Conversations
    c1, _ = Customer.objects.get_or_create(
        phone="+919876543210",
        defaults={"name": "Karthik Raja", "preferred_language": "TANGLISH"},
    )
    c2, _ = Customer.objects.get_or_create(
        phone="+919840011223",
        defaults={"name": "Priya Sharma", "preferred_language": "HI"},
    )

    conv1, _ = Conversation.objects.get_or_create(customer=c1)
    if not conv1.messages.exists():
        Message.objects.create(
            conversation=conv1,
            sender_type="CUSTOMER",
            content="Bro PS5 Slim Disc edition price enna? Stock irukka?",
            detected_lang="TANGLISH",
        )
        Message.objects.create(
            conversation=conv1,
            sender_type="AI",
            content="Vanakkam Karthik! PlayStation 5 Slim (Disc Edition) price ₹54,990. 7 units stock-la irukku, 12 months Sony India warranty oda.",
            detected_lang="TANGLISH",
        )

    conv2, _ = Conversation.objects.get_or_create(customer=c2)
    if not conv2.messages.exists():
        Message.objects.create(
            conversation=conv2,
            sender_type="CUSTOMER",
            content="DualSense controller aur Spider-Man 2 disc available hai kya?",
            detected_lang="HI",
        )

    # 5. Sample Order
    if not Order.objects.exists():
        staff = User.objects.first()
        order = Order.objects.create(
            customer=c1,
            assigned_to=staff,
            status="CONFIRMED",
            total_amount=p1.price,
            notes="PS5 Slim Disc Edition order",
        )
        OrderItem.objects.create(order=order, product=p1, quantity=1, unit_price=p1.price)

    # 6. AI Config
    AiConfig.objects.get_or_create(id=1)

    print("Seeded PlayStation Shop data successfully!")


if __name__ == "__main__":
    run()
