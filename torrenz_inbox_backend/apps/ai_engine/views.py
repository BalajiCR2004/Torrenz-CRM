from rest_framework import serializers, status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from apps.accounts.permissions import IsOwnerOrAdmin
from apps.flows.services import _extract_fields, _render_template, match_flow
from .models import AiConfig
from .services import detect_language, generate_grounded_reply


class AiConfigSerializer(serializers.ModelSerializer):
    class Meta:
        model = AiConfig
        fields = ["id", "provider", "model", "system_prompt", "temperature", "is_enabled", "updated_at"]


@api_view(["GET", "PUT"])
@permission_classes([IsOwnerOrAdmin])
def ai_config_view(request):
    config = AiConfig.objects.first() or AiConfig.objects.create()
    if request.method == "GET":
        return Response(AiConfigSerializer(config).data)
    serializer = AiConfigSerializer(config, data=request.data, partial=True)
    serializer.is_valid(raise_exception=True)
    serializer.save()
    return Response(serializer.data)


@api_view(["POST"])
@permission_classes([IsAuthenticated])
def ai_playground_view(request):
    message = request.data.get("message", "").strip()
    if not message:
        return Response({"detail": "message is required."}, status=status.HTTP_400_BAD_REQUEST)
    flow = match_flow(message)
    if flow:
        required = flow.required_fields or []
        extracted = _extract_fields(message, required, {})
        missing = [f.replace("_", " ") for f in required if not extracted.get(f)]
        if missing:
            reply = f"[Flow Triggered: {flow.name}]\nExtracted: {extracted}\nPlease share: {', '.join(missing)}."
        else:
            rendered = _render_template(flow.group_message_template, {"flow_name": flow.name, **extracted})
            reply = f"[Flow Completed: {flow.name}]\nReady for {flow.target_group_name}:\n\n{rendered}"
        return Response({
            "reply": reply,
            "detected_language": detect_language(message),
            "escalated": False,
            "flow_triggered": flow.name,
        })
    result = generate_grounded_reply(message)
    return Response(result)
