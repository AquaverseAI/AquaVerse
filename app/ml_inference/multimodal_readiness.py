"""Whether the multimodal model may answer. Imports nothing heavy.

The bundle in ml/artifacts/m2_health is ready when its `manifest.json` lists a
matching SHA-256 for every file and says it was calibrated on field data, and
PyTorch is installed. The default image ships neither, so the route says so
instead of failing.
"""

from __future__ import annotations

import hashlib
import json
from functools import lru_cache
from importlib.util import find_spec
from pathlib import Path

import numpy as np

from app.config import get_settings

_FILES = (
    "image_branch/frozen_image_branch.pt",
    "fusion/fusion_stage2_best.pt",
    "temporal/metrics.json",
    "calibrator.json",
)


def bundle_dir() -> Path:
    return Path(get_settings().model_artifacts_dir).resolve() / "m2_health"


@lru_cache(maxsize=1)
def unavailable_reason() -> str | None:
    """None when ready. Checked once per process: a new bundle needs a restart."""
    if any(find_spec(name) is None for name in ("torch", "torchvision")):
        return "the PyTorch runtime is not installed"
    try:
        model = find_spec("ml.training.m2_health.train_fusion")
    except ModuleNotFoundError:
        model = None
    if model is None:
        return "the model definition is not installed"
    root = bundle_dir()
    try:
        manifest = json.loads((root / "manifest.json").read_text())
        for name in _FILES:
            digest = hashlib.sha256((root / name).read_bytes()).hexdigest()
            if manifest["sha256"].get(name) != digest:
                return f"{name} does not match the model manifest"
    except (OSError, ValueError, KeyError, AttributeError):
        return "the model files are missing or incomplete"
    if manifest.get("calibrated_on") != "field":
        return "the model has not been calibrated on field data"
    return None


def calibrate(calibrator: dict[str, object], probability: float) -> float:
    """Apply a calibrator stored as plain numbers (ml/training/m2_health/calibrate.py)."""
    if calibrator["method"] == "platt":
        z = float(calibrator["coef"]) * probability + float(calibrator["intercept"])  # type: ignore[arg-type]
        return float(1 / (1 + np.exp(-z)))
    if calibrator["method"] == "isotonic":
        return float(np.interp(probability, calibrator["x"], calibrator["y"]))
    raise ValueError(f"Unknown calibration method: {calibrator['method']}")
