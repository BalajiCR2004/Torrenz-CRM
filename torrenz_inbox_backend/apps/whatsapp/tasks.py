from celery import shared_task
from apps.ai_engine.services import generate_grounded_reply
from apps.flows.services import process_flow_turn
from apps.inbox.models import Conversation, Message
from apps.inbox.views import MessageSerializer, broadcast_inbox_event


@shared_task(bind=True, max_retries=3)
def process_incoming_ai_reply(self, conversation_id: int, customer_message: str):
    conv = Conversation.objects.get(id=conversation_id)
    if conv.mode != Conversation.Mode.AI:
        return {"skipped": "Conversation in HUMAN mode"}

    flow_reply = process_flow_turn(conv, customer_message)
    if flow_reply:
        result = {"reply": flow_reply, "detected_language": "EN", "escalated": False}
    else:
        result = generate_grounded_reply(customer_message)
    ai_msg = Message.objects.create(
        conversation=conv,
        sender_type=Message.SenderType.AI,
        content=result["reply"],
        detected_lang=result["detected_language"],
        status=Message.DeliveryStatus.SENT,
    )
    if result.get("escalated"):
        conv.mode = Conversation.Mode.HUMAN
        conv.save()

    broadcast_inbox_event({
        "event": "new_message",
        "conversation_id": conv.id,
        "message": MessageSerializer(ai_msg).data,
    })
    return {"message_id": ai_msg.id}
