from django.contrib import admin
from .models import FlowSession, FlowSubmission, WorkflowFlow


@admin.register(WorkflowFlow)
class WorkflowFlowAdmin(admin.ModelAdmin):
    list_display = ("name", "target_group_name", "is_active", "created_at")


@admin.register(FlowSession)
class FlowSessionAdmin(admin.ModelAdmin):
    list_display = ("id", "flow", "conversation", "status", "updated_at")


@admin.register(FlowSubmission)
class FlowSubmissionAdmin(admin.ModelAdmin):
    list_display = ("id", "session", "replied_at", "created_at")
