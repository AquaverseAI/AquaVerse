"""
Dissolved-oxygen forecast — real empirical baseline (P1.4).

`GET /v1/ponds/{id}/forecast/do` used to return `p10=5.2-i*0.05,
p50=6.0-i*0.04, p90=6.8-i*0.03` — pure linear-decay arithmetic wearing a
fictional `model_version="patchtst-v0.3.1"` label. There is no trained
temporal model (TCN/TFT/PatchTST or otherwise) anywhere in this repo for DO
forecasting — unlike M2 risk scoring (`m2_risk_engine.py`), there is no
`.txt` booster to load here. Full model training is out of scope for this
change.

What this module does instead, honestly: a **seasonal-naive / empirical-
quantile baseline**, a standard forecasting technique, not a placeholder
pretending to be a trained model. DO in aquaculture ponds has a strong
diurnal cycle (photosynthesis raises it by day, respiration drops it
overnight), so "what has this pond's DO actually looked like at 3am
historically" is a real, meaningful predictor of "what will it look like at
3am tomorrow" — much more so than a flat/global average, and certainly more
than the old linear-decay fixture.

Algorithm
---------
1. Bucket the pond's real historical (non-null) `dissolved_oxygen_mgl`
   readings by hour-of-day (`recorded_at.hour`, 0-23).
2. For each requested future timestamp, use its hour-of-day bucket's real
   p10/p50/p90 (`numpy.percentile`) if that bucket has >= `MIN_BUCKET_SAMPLES`
   readings.
3. If the specific hour-of-day bucket is too small, fall back to the pooled
   all-hours empirical distribution for this pond (still real data, just
   less time-specific).
4. If the pond has fewer than `MIN_BUCKET_SAMPLES` DO readings in total,
   there is no forecast (`build_do_forecast` returns None).
5. p10 <= p50 <= p90 is enforced by construction (`numpy.percentile` on a
   sorted-by-value array cannot produce an out-of-order triple by itself,
   but a bucket with very few samples plus floating point could in
   principle tie/round oddly at the boundary — sorted() defensively here
   documents the invariant rather than trusting percentile silently).
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime

import numpy as np

MODEL_VERSION = "empirical-do-quantile-baseline-v1"

# Minimum samples in a bucket before its own empirical quantiles are
# trusted. Below this, numpy.percentile on 1-2 points is not a meaningful
# distribution — fall back to a broader (but still real) pool.
MIN_BUCKET_SAMPLES = 3

UNCERTAINTY_NOTE_BASELINE = (
    "Baseline forecast — p10/p50/p90 are this pond's own historical DO readings "
    "at each target hour-of-day, not a trained temporal model (no TCN/TFT/PatchTST "
    "exists in this repo). Treat as a naive seasonal reference, not a validated "
    "prediction."
)
NO_HISTORY = "There are too few oxygen readings from this pond to forecast from."


@dataclass(frozen=True)
class DoBand:
    p10: float
    p50: float
    p90: float


@dataclass(frozen=True)
class ForecastResult:
    bands_by_timestamp: list[tuple[datetime, DoBand]]
    model_version: str
    uncertainty_note: str


def _sorted_band(p10: float, p50: float, p90: float) -> DoBand:
    """Enforce p10 <= p50 <= p90 by construction. `numpy.percentile` on a
    real array cannot itself produce an out-of-order triple, but this is
    cheap insurance against a pathological few-sample bucket and documents
    the invariant explicitly rather than trusting it silently.
    """
    lo, mid, hi = sorted((p10, p50, p90))
    return DoBand(p10=lo, p50=mid, p90=hi)


def _quantile_band(values: list[float]) -> DoBand:
    arr = np.asarray(values, dtype=float)
    p10, p50, p90 = np.percentile(arr, [10, 50, 90])
    return _sorted_band(float(p10), float(p50), float(p90))


def build_do_forecast(
    historical_readings: list[tuple[datetime, float]],
    target_timestamps: list[datetime],
) -> ForecastResult | None:
    """Build an empirical-quantile DO forecast for one pond, or None when it has
    too little history. There is no stand-in: a species-typical band would look
    like a forecast of this pond.

    `historical_readings`: real `(recorded_at, dissolved_oxygen_mgl)` pairs
    for the pond, non-null values only, any lookback window (the caller —
    `router.py` — decides how far back to query).
    `target_timestamps`: the future timestamps to forecast for
    (`now + 1h ... now + horizon_hours`).
    """
    by_hour: dict[int, list[float]] = {h: [] for h in range(24)}
    pooled: list[float] = []
    for recorded_at, value in historical_readings:
        by_hour[recorded_at.hour].append(value)
        pooled.append(value)

    if len(pooled) < MIN_BUCKET_SAMPLES:
        return None
    pooled_band = _quantile_band(pooled)

    bands_by_timestamp: list[tuple[datetime, DoBand]] = []
    for ts in target_timestamps:
        bucket = by_hour[ts.hour]
        band = _quantile_band(bucket) if len(bucket) >= MIN_BUCKET_SAMPLES else pooled_band
        bands_by_timestamp.append((ts, band))

    return ForecastResult(
        bands_by_timestamp=bands_by_timestamp,
        model_version=MODEL_VERSION,
        uncertainty_note=UNCERTAINTY_NOTE_BASELINE,
    )
