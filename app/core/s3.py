"""S3/R2/MinIO client helper (P2.5).

`POST /v1/media/upload-url` used to return a fixture URL
(`?X-Amz-Signature=stub`) and `POST /v1/media/{id}/commit` always
returned `status=committed` with no verification that anything was ever
actually uploaded. This module wraps the real boto3 S3 client against
whatever `Settings.s3_*` points at (MinIO by default per
`infra/docker-compose.yml`, R2/S3-compatible in production).

Presigned URL generation is a pure local signing operation: boto3 makes no
network call for it, so it works even if the object store is unreachable.
`inspect_object` genuinely reads the store, and keeps "nothing is stored there"
(None) apart from "could not check" (StorageUnavailable).
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import TYPE_CHECKING

import structlog

from app.config import get_settings

if TYPE_CHECKING:
    from mypy_boto3_s3 import S3Client

log = structlog.get_logger(__name__)


def get_s3_client(endpoint_url: str | None = None) -> S3Client:
    import boto3

    settings = get_settings()
    return boto3.client(
        "s3",
        endpoint_url=endpoint_url or settings.s3_endpoint_url,
        aws_access_key_id=settings.s3_access_key_id,
        aws_secret_access_key=settings.s3_secret_access_key,
        # MinIO/R2 don't use AWS regions, but boto3's client requires one
        # to be set; any value is accepted.
        region_name="us-east-1",
    )


def generate_presigned_put_url(s3_key: str, mime_type: str, size_bytes: int) -> str:
    """Real presigned PUT URL — local signing only, no network call. Type and
    size are signed, so the store refuses anything else."""
    settings = get_settings()
    client = get_s3_client(settings.s3_public_endpoint_url)
    url: str = client.generate_presigned_url(
        "put_object",
        Params={
            "Bucket": settings.s3_bucket_name,
            "Key": s3_key,
            "ContentType": mime_type,
            "ContentLength": size_bytes,
        },
        ExpiresIn=settings.s3_presign_expiry_seconds,
    )
    return url


def generate_presigned_get_url(s3_key: str) -> str:
    """Real presigned GET URL — local signing only, no network call. Used
    to hand a finished report (app/reporting/jobs.py) to the client
    without making the bucket itself public."""
    settings = get_settings()
    client = get_s3_client(settings.s3_public_endpoint_url)
    url: str = client.generate_presigned_url(
        "get_object",
        Params={"Bucket": settings.s3_bucket_name, "Key": s3_key},
        ExpiresIn=settings.s3_presign_expiry_seconds,
    )
    return url


def put_object(s3_key: str, body: bytes, content_type: str) -> None:
    """Upload bytes directly — for server-generated artifacts (report
    exports) rather than client uploads, which go through a presigned PUT
    instead."""
    settings = get_settings()
    client = get_s3_client()
    client.put_object(
        Bucket=settings.s3_bucket_name, Key=s3_key, Body=body, ContentType=content_type
    )


class StorageUnavailable(Exception):
    """The store could not answer; nothing is known about the object."""


@dataclass(frozen=True)
class StoredObject:
    size_bytes: int
    start: bytes  # enough to recognise the file type


def inspect_object(s3_key: str) -> StoredObject | None:
    """What is really stored under the key, or None if nothing is."""
    from botocore.exceptions import BotoCoreError, ClientError

    try:
        response = get_s3_client().get_object(
            Bucket=get_settings().s3_bucket_name, Key=s3_key, Range="bytes=0-31"
        )
        start = response["Body"].read()
        # "bytes 0-31/<total>"
        return StoredObject(int(response["ContentRange"].rpartition("/")[2]), start)
    except ClientError as exc:
        code = exc.response.get("Error", {}).get("Code")
        if code in ("NoSuchKey", "404"):
            return None
        if code == "InvalidRange":  # an empty object has no first byte
            return StoredObject(0, b"")
        log.error("s3.inspect_failed", s3_key=s3_key, error_code=code)
        raise StorageUnavailable from exc
    except BotoCoreError as exc:
        log.warning("s3.unreachable", s3_key=s3_key, error=str(exc))
        raise StorageUnavailable from exc


def delete_object(s3_key: str) -> None:
    from botocore.exceptions import BotoCoreError, ClientError

    try:
        get_s3_client().delete_object(Bucket=get_settings().s3_bucket_name, Key=s3_key)
    except (BotoCoreError, ClientError) as exc:
        log.warning("s3.delete_failed", s3_key=s3_key, error=str(exc))
        raise StorageUnavailable from exc
