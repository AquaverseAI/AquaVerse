"""ORM model registry — import all models here so Alembic can discover them."""

from app.db.models.advisory import Advisory
from app.db.models.alert import Alert
from app.db.models.auth_session import AuthSession
from app.db.models.client_operation import ClientOperation
from app.db.models.crop import Crop
from app.db.models.log import Log
from app.db.models.media import Media
from app.db.models.model_registry import ModelRegistry
from app.db.models.notification import DeviceToken, Notification
from app.db.models.operations import FeedingRecord, FieldVisit, Intervention, MortalityRecord
from app.db.models.pond import Pond
from app.db.models.report_job import ReportJob
from app.db.models.sensor_device import SensorDevice
from app.db.models.user import User

__all__ = [
    "Advisory",
    "Alert",
    "AuthSession",
    "ClientOperation",
    "Crop",
    "DeviceToken",
    "FeedingRecord",
    "FieldVisit",
    "Intervention",
    "Log",
    "Media",
    "ModelRegistry",
    "MortalityRecord",
    "Notification",
    "Pond",
    "ReportJob",
    "SensorDevice",
    "User",
]
