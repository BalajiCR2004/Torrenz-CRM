from rest_framework import serializers, viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response
from .models import FlowSubmission, WorkflowFlow
from .services import handle_group_reply


class WorkflowFlowSerializer(serializers.ModelSerializer):
    class Meta:
        model = WorkflowFlow
        fields = [
            "id", "name", "trigger_keywords", "required_fields",
            "target_group_id", "target_group_name",
            "group_message_template", "customer_reply_template",
            "is_active", "created_at",
        ]


class FlowSubmissionSerializer(serializers.ModelSerializer):
    flow_name = serializers.CharField(source="session.flow.name", read_only=True)
    target_group_name = serializers.CharField(source="session.flow.target_group_name", read_only=True)
    customer_name = serializers.CharField(source="session.conversation.customer.name", read_only=True)
    status = serializers.CharField(source="session.status", read_only=True)

    class Meta:
        model = FlowSubmission
        fields = [
            "id", "flow_name", "target_group_name", "customer_name",
            "status", "rendered_group_message", "group_reply", "replied_at", "created_at",
        ]


class WorkflowFlowViewSet(viewsets.ModelViewSet):
    queryset = WorkflowFlow.objects.all().order_by("-created_at")
    serializer_class = WorkflowFlowSerializer


class FlowSubmissionViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = FlowSubmission.objects.select_related(
        "session__flow", "session__conversation__customer"
    ).all()
    serializer_class = FlowSubmissionSerializer

    @action(detail=True, methods=["post"])
    def reply(self, request, pk=None):
        submission = self.get_object()
        reply_text = request.data.get("reply", "").strip()
        if not reply_text:
            return Response({"detail": "reply is required."}, status=status.HTTP_400_BAD_REQUEST)
        handle_group_reply(submission, reply_text)
        return Response(FlowSubmissionSerializer(submission).data)
