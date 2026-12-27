import re
from django.utils import timezone
from apps.catalog.models import Product
from apps.catalog.supabase_service import get_supabase_offers, get_supabase_products, is_supabase_configured
from apps.inbox.models import Conversation, Message
from apps.inbox.views import MessageSerializer, broadcast_inbox_event
from .models import FlowSession, FlowSubmission, WorkflowFlow


def _render_template(template: str, data: dict) -> str:
    out = template
    for k, v in data.items():
        out = out.replace(f"{{{{{k}}}}}", str(v))
    return out


def match_flow(text: str) -> WorkflowFlow | None:
    lower = text.lower()
    for flow in WorkflowFlow.objects.filter(is_active=True):
        keywords = [k.strip().lower() for k in flow.trigger_keywords.split(",") if k.strip()]
        if any(kw in lower for kw in keywords):
            return flow
    return None


def _lookup_price_from_db(console_name: str) -> str | None:
    query = console_name.lower().strip()
    if not query:
        return None
    words = query.split()
    if is_supabase_configured():
        for p in get_supabase_products():
            name = (p.get("name") or "").lower()
            if query in name or all(w in name for w in words):
                return str(p.get("price"))
        for o in get_supabase_offers():
            title = (o.get("title") or "").lower()
            if query in title or all(w in title for w in words):
                return str(o.get("offer_price"))
    else:
        p = Product.objects.filter(name__icontains=query, is_active=True).first()
        if p:
            return str(p.price)
    return None


def _extract_fields(text: str, required_fields: list[str], existing: dict) -> dict:
    updated = dict(existing)
    phone_match = re.search(r"(\+?\d[\d\s-]{8,14}\d)", text)
    if phone_match and "phone_number" in required_fields and not updated.get("phone_number"):
        updated["phone_number"] = phone_match.group(1).strip()

    price_match = re.search(r"(?:price[:\s]*|₹\s*)?(\d+(?:\.\d+)?\s*[kK]|\d{4,6})\b", text)
    if price_match and "console_price" in required_fields and not updated.get("console_price"):
        val = price_match.group(1).strip()
        if not phone_match or val not in phone_match.group(1):
            updated["console_price"] = val

    console_match = re.search(r"(?:console(?:\s*name)?[:\s]+)?(ps\s*[45](?:\s*(?:pro|slim|digital|disc))?)", text, re.IGNORECASE)
    if console_match and "console_name" in required_fields and not updated.get("console_name"):
        updated["console_name"] = console_match.group(1).strip()

    if "console_price" in required_fields and not updated.get("console_price") and updated.get("console_name"):
        db_price = _lookup_price_from_db(updated["console_name"])
        if db_price:
            updated["console_price"] = db_price

    # Fallback: if still waiting for a single field on a follow-up turn
    if len(text.splitlines()) == 1 and len(text.strip()) > 1:
        for field in required_fields:
            if not updated.get(field):
                updated[field] = text.strip()
                break
    return updated


def process_flow_turn(conversation: Conversation, user_text: str) -> str | None:
    session = (
        FlowSession.objects.filter(conversation=conversation, status=FlowSession.Status.COLLECTING)
        .select_related("flow")
        .first()
    )
    if not session:
        flow = match_flow(user_text)
        if not flow:
            return None
        session = FlowSession.objects.create(conversation=conversation, flow=flow, collected_data={})

    required = session.flow.required_fields or []
    session.collected_data = _extract_fields(user_text, required, session.collected_data)
    session.save()

    missing = [f for f in required if not session.collected_data.get(f)]
    if missing:
        next_field = missing[0].replace("_", " ")
        return f"To proceed with {session.flow.name}, please share your {next_field}."

    data = {"flow_name": session.flow.name, **session.collected_data}
    rendered = _render_template(session.flow.group_message_template, data)
    session.status = FlowSession.Status.SENT_TO_GROUP
    session.save()

    FlowSubmission.objects.create(session=session, rendered_group_message=rendered)
    return (
        f"Thank you! Your {session.flow.name} request has been sent to "
        f"{session.flow.target_group_name}. We will update you shortly."
    )


def handle_group_reply(submission: FlowSubmission, reply_text: str) -> Message:
    submission.group_reply = reply_text
    submission.replied_at = timezone.now()
    submission.save()

    session = submission.session
    session.status = FlowSession.Status.COMPLETED
    session.save()

    data = {
        "flow_name": session.flow.name,
        "group_reply": reply_text,
        **session.collected_data,
    }
    customer_msg = _render_template(session.flow.customer_reply_template, data)
    msg = Message.objects.create(
        conversation=session.conversation,
        sender_type=Message.SenderType.AI,
        content=customer_msg,
        status=Message.DeliveryStatus.SENT,
    )
    broadcast_inbox_event({
        "event": "new_message",
        "conversation_id": session.conversation.id,
        "message": MessageSerializer(msg).data,
    })
    return msg
