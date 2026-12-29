from django.http import HttpResponse
from config.runtime_env import get_runtime_env
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from apps.customers.models import Customer
from apps.inbox.models import Conversation, Message
from apps.inbox.views import MessageSerializer, broadcast_inbox_event
from .tasks import process_incoming_ai_reply


def _handle_incoming(phone: str, name: str, text: str, wa_message_id: str = ""):
    customer, _ = Customer.objects.get_or_create(
        phone=phone, defaults={"name": name or phone}
    )
    conv, _ = Conversation.objects.get_or_create(customer=customer)
    msg = Message.objects.create(
        conversation=conv,
        sender_type=Message.SenderType.CUSTOMER,
        content=text,
        wa_message_id=wa_message_id,
        status=Message.DeliveryStatus.DELIVERED,
    )
    broadcast_inbox_event({
        "event": "new_message",
        "conversation_id": conv.id,
        "message": MessageSerializer(msg).data,
    })
    if conv.mode == Conversation.Mode.AI:
        try:
            process_incoming_ai_reply.delay(conv.id, text)
        except Exception:
            # Fallback to synchronous execution if Celery worker isn't running
            process_incoming_ai_reply(conv.id, text)
    return conv, msg


@api_view(["GET"])
@permission_classes([IsAuthenticated])
def whatsapp_status_view(request):
    access_token = get_runtime_env("WHATSAPP_ACCESS_TOKEN")
    phone_number_id = get_runtime_env("WHATSAPP_PHONE_NUMBER_ID")
    verify_token = get_runtime_env("WHATSAPP_VERIFY_TOKEN", "torrenz_verify_token")
    configured = bool(access_token and phone_number_id)
    return Response({
        "mode": "CLOUD_API" if configured else "SIMULATOR",
        "configured": configured,
        "phone_number_id": phone_number_id or "Not configured",
        "verify_token": verify_token,
    })


@api_view(["POST"])
@permission_classes([IsAuthenticated])
def simulate_incoming_view(request):
    phone = request.data.get("phone", "+919876543210").strip()
    name = request.data.get("name", "Simulated Customer").strip()
    text = request.data.get("message", "").strip()
    if not text:
        return Response({"detail": "message is required."}, status=status.HTTP_400_BAD_REQUEST)
    conv, msg = _handle_incoming(phone, name, text, wa_message_id="sim_msg")
    return Response({"conversation_id": conv.id, "message": MessageSerializer(msg).data}, status=status.HTTP_201_CREATED)


@api_view(["GET", "POST"])
@permission_classes([AllowAny])
def whatsapp_webhook_view(request):
    if request.method == "GET":
        mode = request.query_params.get("hub.mode")
        token = request.query_params.get("hub.verify_token")
        challenge = request.query_params.get("hub.challenge")
        if mode == "subscribe" and token == get_runtime_env("WHATSAPP_VERIFY_TOKEN", "torrenz_verify_token"):
            return HttpResponse(challenge, status=200)
        return HttpResponse("Forbidden", status=403)

    # Parse Meta Cloud API webhook payload
    entries = request.data.get("entry", [])
    for entry in entries:
        for change in entry.get("changes", []):
            value = change.get("value", {})
            contacts = value.get("contacts", [])
            contact_name = contacts[0].get("profile", {}).get("name", "") if contacts else ""
            for m in value.get("messages", []):
                if m.get("type") == "text":
                    _handle_incoming(
                        phone=m.get("from", ""),
                        name=contact_name,
                        text=m.get("text", {}).get("body", ""),
                        wa_message_id=m.get("id", ""),
                    )
    return Response({"status": "ok"})
