from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer
from rest_framework import serializers, viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response
from apps.audit_logs.services import log_action
from .models import Conversation, Message


class MessageSerializer(serializers.ModelSerializer):
    sender_name = serializers.CharField(source="sender.email", read_only=True, default="")

    class Meta:
        model = Message
        fields = [
            "id", "conversation", "sender_type", "sender", "sender_name",
            "content", "detected_lang", "wa_message_id", "status", "created_at",
        ]


class ConversationSerializer(serializers.ModelSerializer):
    customer_name = serializers.CharField(source="customer.name", read_only=True)
    customer_phone = serializers.CharField(source="customer.phone", read_only=True)
    customer_language = serializers.CharField(source="customer.preferred_language", read_only=True)
    assigned_to_email = serializers.CharField(source="assigned_to.email", read_only=True, default="")
    last_message = serializers.SerializerMethodField()

    class Meta:
        model = Conversation
        fields = [
            "id", "customer", "customer_name", "customer_phone", "customer_language",
            "assigned_to", "assigned_to_email", "mode", "status",
            "last_message_at", "last_message", "created_at",
        ]

    def get_last_message(self, obj):
        msg = obj.messages.order_by("-created_at").first()
        return msg.content if msg else ""


def broadcast_inbox_event(payload: dict):
    channel_layer = get_channel_layer()
    if channel_layer:
        async_to_sync(channel_layer.group_send)(
            "inbox_updates", {"type": "inbox_message", "payload": payload}
        )


class ConversationViewSet(viewsets.ModelViewSet):
    queryset = Conversation.objects.select_related("customer", "assigned_to").all()
    serializer_class = ConversationSerializer

    @action(detail=True, methods=["get"])
    def messages(self, request, pk=None):
        conv = self.get_object()
        msgs = conv.messages.all()
        return Response(MessageSerializer(msgs, many=True).data)

    @action(detail=True, methods=["post"])
    def send_message(self, request, pk=None):
        conv = self.get_object()
        content = request.data.get("content", "").strip()
        if not content:
            return Response({"detail": "Content is required."}, status=status.HTTP_400_BAD_REQUEST)

        msg = Message.objects.create(
            conversation=conv,
            sender_type=Message.SenderType.STAFF,
            sender=request.user,
            content=content,
            status=Message.DeliveryStatus.SENT,
        )
        conv.mode = Conversation.Mode.HUMAN
        conv.assigned_to = request.user
        conv.save()

        payload = {"event": "new_message", "conversation_id": conv.id, "message": MessageSerializer(msg).data}
        broadcast_inbox_event(payload)
        return Response(MessageSerializer(msg).data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=["post"])
    def claim(self, request, pk=None):
        conv = self.get_object()
        conv.assigned_to = request.user
        conv.mode = Conversation.Mode.HUMAN
        conv.save()
        log_action(request.user, "CLAIM_CONVERSATION", "Conversation", conv.id)
        return Response(ConversationSerializer(conv).data)

    @action(detail=True, methods=["post"])
    def release_to_ai(self, request, pk=None):
        conv = self.get_object()
        conv.mode = Conversation.Mode.AI
        conv.save()
        log_action(request.user, "RELEASE_TO_AI", "Conversation", conv.id)
        return Response(ConversationSerializer(conv).data)
