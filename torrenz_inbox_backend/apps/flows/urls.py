from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import FlowSubmissionViewSet, WorkflowFlowViewSet

router = DefaultRouter()
router.register("definitions", WorkflowFlowViewSet, basename="flow-definitions")
router.register("submissions", FlowSubmissionViewSet, basename="flow-submissions")

urlpatterns = [path("", include(router.urls))]
