import re
import httpx
from openai import OpenAI
from config.runtime_env import get_runtime_env
from apps.catalog.models import Product
from apps.catalog.supabase_service import (
    get_supabase_offers,
    get_supabase_products,
    get_supabase_store_settings,
    is_supabase_configured,
)
from apps.faqs.models import Faq
from .models import AiConfig, AiUsageLog


def detect_language(text: str) -> str:
    if re.search(r"[\u0B80-\u0BFF]", text):
        return "TA"
    if re.search(r"[\u0900-\u097F]", text):
        return "HI"
    tanglish_markers = ("enna", "evlo", "irukka", "venum", "nandri", "bro", "machan", "sollunga", "pannunga")
    lower = text.lower()
    if any(w in lower for w in tanglish_markers):
        return "TANGLISH"
    return "EN"


def build_grounded_context() -> str:
    if is_supabase_configured():
        sb_products = get_supabase_products()[:40]
        prod_lines = []
        for p in sb_products:
            stock_val = p.get("stock") or 0
            availability = "Available" if stock_val > 0 else "Out of Stock"
            prod_lines.append(
                f"- {p.get('name')} ({p.get('brand', '')} | {p.get('category', '')} | {p.get('condition', '')}) "
                f"| Current Price: ₹{p.get('price')} (MRP: ₹{p.get('mrp')}) | Status: {availability}"
            )
        offers = get_supabase_offers()[:10]
        offer_lines = [
            f"- {o.get('title')} ({o.get('badge', '')}) | Offer Price: ₹{o.get('offer_price')} (Original: ₹{o.get('original_price')})"
            for o in offers
        ]
        store = get_supabase_store_settings()
        store_text = ""
        if store:
            store_text = (
                f"\n\nSTORE INFO:\n"
                f"- Address: {store.get('address', '')}\n"
                f"- Google Maps: {store.get('maps_url', '')}\n"
                f"- Instagram: {store.get('instagram', '')} | YouTube: {store.get('youtube', '')}"
            )
    else:
        products = Product.objects.filter(is_active=True)[:30]
        prod_lines = [
            f"- {p.name} (SKU: {p.sku}) | Current Price: ₹{p.price} | Status: {'Available' if p.stock > 0 else 'Out of Stock'}"
            for p in products
        ]
        offer_lines = []
        store_text = ""

    faqs = Faq.objects.filter(is_active=True)[:20]
    faq_lines = [f"- Q: {f.question}\n  A: {f.answer}" for f in faqs]

    return (
        "AVAILABLE PRODUCTS (Never mention exact stock numbers to the customer; only say Available or Out of Stock and the Current Price):\n"
        + ("\n".join(prod_lines) if prod_lines else "No products configured.")
        + ("\n\nACTIVE OFFERS:\n" + "\n".join(offer_lines) if offer_lines else "")
        + store_text
        + "\n\nFAQs:\n"
        + ("\n".join(faq_lines) if faq_lines else "No FAQs configured.")
    )


def generate_grounded_reply(user_message: str) -> dict:
    config = AiConfig.objects.first() or AiConfig.objects.create()
    lang = detect_language(user_message)

    if not config.is_enabled:
        return {
            "reply": "AI replies are currently paused. A staff member will assist you shortly.",
            "detected_language": lang,
            "escalated": True,
        }

    gemini_key = get_runtime_env("GEMINI_API_KEY")
    api_key = get_runtime_env("OPENAI_API_KEY")
    if not gemini_key and api_key and not api_key.startswith("sk-"):
        gemini_key = api_key

    if gemini_key:
        context = build_grounded_context()
        system_msg = (
            f"{config.system_prompt}\n"
            f"Detected customer language: {lang}. Reply in the same language/style.\n\n"
            f"{context}"
        )
        model_name = get_runtime_env("GEMINI_MODEL", "gemini-2.5-flash") or "gemini-2.5-flash"
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{model_name}:generateContent?key={gemini_key}"
        payload = {
            "system_instruction": {"parts": [{"text": system_msg}]},
            "contents": [{"role": "user", "parts": [{"text": user_message}]}],
            "generationConfig": {"temperature": config.temperature},
        }
        r = httpx.post(url, json=payload, timeout=20.0)
        r.raise_for_status()
        data = r.json()
        reply_text = (
            data.get("candidates", [{}])[0]
            .get("content", {})
            .get("parts", [{}])[0]
            .get("text", "")
        )
        escalated = "human" in reply_text.lower() or "staff" in reply_text.lower()
        AiUsageLog.objects.create(
            model=model_name,
            detected_language=lang,
            escalated=escalated,
        )
        return {"reply": reply_text, "detected_language": lang, "escalated": escalated}

    if not api_key:
        # Local fallback when OPENAI_API_KEY is not set
        context = build_grounded_context()
        return {
            "reply": (
                f"[Local AI Simulator | Lang: {lang}] "
                f"I received: '{user_message}'. "
                f"(Configure OPENAI_API_KEY in .env for live GPT responses. "
                f"Catalog items loaded: {Product.objects.filter(is_active=True).count()})"
            ),
            "detected_language": lang,
            "escalated": False,
        }

    client = OpenAI(api_key=api_key)
    context = build_grounded_context()
    system_msg = (
        f"{config.system_prompt}\n"
        f"Detected customer language: {lang}. Reply in the same language/style.\n\n"
        f"{context}"
    )

    openai_model = get_runtime_env("OPENAI_MODEL", config.model) or config.model
    resp = client.chat.completions.create(
        model=openai_model,
        temperature=config.temperature,
        messages=[
            {"role": "system", "content": system_msg},
            {"role": "user", "content": user_message},
        ],
    )
    reply_text = resp.choices[0].message.content or ""
    usage = resp.usage
    escalated = "human" in reply_text.lower() or "staff" in reply_text.lower()

    AiUsageLog.objects.create(
        model=openai_model,
        detected_language=lang,
        prompt_tokens=usage.prompt_tokens if usage else 0,
        completion_tokens=usage.completion_tokens if usage else 0,
        escalated=escalated,
    )
    return {"reply": reply_text, "detected_language": lang, "escalated": escalated}
