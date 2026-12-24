"""Digital Twin — router for /v1/twin (P2.2)."""

from __future__ import annotations

from datetime import datetime, timedelta
from typing import TYPE_CHECKING
from uuid import UUID

from fastapi import APIRouter, HTTPException, status
from fastapi.responses import HTMLResponse

from app.alerts import suppression
from app.config import get_settings
from app.core.pond_access import authorize_pond
from app.core.timezones import to_kolkata, utcnow
from app.db.models.pond import Pond
from app.deps import CurrentUser, DbSession
from app.ml_inference.numeric import m2_risk_engine
from app.ml_inference.router import _RISK_LOOKBACK_DAYS, _fetch_active_crop, _fetch_recent_logs
from app.twin import simulator_adapter
from app.twin.schemas import Provenance, StateVector, WhatIfOut, WhatIfScenario

if TYPE_CHECKING:
    from app.db.models.crop import Crop
    from app.db.models.log import Log

router = APIRouter(prefix="/twin", tags=["Digital Twin"])


_MEASURED = (
    "temperature_c",
    "dissolved_oxygen_mgl",
    "ph",
    "salinity_ppt",
    "ammonia_nh3_mgl",
    "turbidity_ntu",
)
_MODELLED = ("biomass_kg_estimated", "fcr_estimated")


def _simulate(pond: Pond, crop: Crop | None, now: datetime) -> simulator_adapter.SimulatedState:
    species_key = m2_risk_engine.resolve_species_key(pond.species)
    if crop is not None:
        doc = max((now.date() - crop.stocking_date).days, 0)
        stocking_count = crop.post_larvae_count or m2_risk_engine.STOCKING_COUNT_PLACEHOLDER
    else:
        doc = m2_risk_engine.DEFAULT_DOC
        stocking_count = m2_risk_engine.STOCKING_COUNT_PLACEHOLDER
    return simulator_adapter.simulate_state(pond.id, species_key, doc, stocking_count)


async def _build_state_vector(
    session: DbSession, pond: Pond, logs: list[Log], crop: Crop | None
) -> StateVector:
    """The newest value of each parameter that is still fresh, with its source.

    Biomass and FCR have no telemetry behind them anywhere in this repo, so
    outside a demo environment they are unavailable, like any other gap.
    """
    now = utcnow()
    settings = get_settings()
    blind = await suppression.check_blind_state(session, pond.id, now)
    fresh_from = now - timedelta(hours=settings.alert_stale_threshold_hours)

    values: dict[str, float] = {}
    recorded_at: dict[str, datetime] = {}
    sources: dict[str, Provenance] = dict.fromkeys((*_MEASURED, *_MODELLED), "unavailable")
    for entry in reversed(logs):  # newest first
        if entry.recorded_at < fresh_from:
            break
        for field in _MEASURED:
            value = getattr(entry, field)
            if value is not None and field not in values:
                values[field] = value
                recorded_at[field] = entry.recorded_at
                sources[field] = "simulated" if entry.source == "simulated" else "recorded"

    if settings.app_env == "demo":
        sim = _simulate(pond, crop, now)
        for field in sources:
            if field not in values:
                values[field] = getattr(sim, field)
                sources[field] = "simulated"

    return StateVector(
        pond_id=pond.id,
        as_of=now,
        **values,
        sources=sources,
        recorded_at=recorded_at,
        suppressed=blind.suppressed,
        suppression_reason=blind.suppression_reason,
    )


async def _load(session: DbSession, pond: Pond) -> tuple[list[Log], Crop | None]:
    since = utcnow() - timedelta(days=_RISK_LOOKBACK_DAYS)
    return (
        await _fetch_recent_logs(session, pond.id, since),
        await _fetch_active_crop(session, pond.id),
    )


@router.get(
    "/{pond_id}/state",
    response_model=StateVector,
    summary="Get the current digital twin state for a pond",
    description=(
        "Returns the current state vector. `sources` says for every value whether it was "
        "recorded, simulated or is unavailable; only a demo environment returns simulated "
        "values. suppressed/suppression_reason are always populated when the pond is blind-state."
    ),
)
async def get_twin_state(pond_id: UUID, user: CurrentUser, session: DbSession) -> StateVector:
    pond = await authorize_pond(session, user, pond_id)
    return await _build_state_vector(session, pond, *await _load(session, pond))


def _card(state: StateVector, field: str, label: str, unit: str) -> str:
    value, source = getattr(state, field), state.sources[field]
    if value is None:
        shown = '<span class="metric-unit">Not available</span>'
    else:
        shown = f'{value}<span class="metric-unit">{unit}</span>'
    note = source.capitalize()
    if field in state.recorded_at:
        note += f" {to_kolkata(state.recorded_at[field]):%d %b, %H:%M}"
    return f"""
            <div class="metric-card" data-source="{source}">
                <div class="metric-label">{label}</div>
                <div class="metric-value">{shown}</div>
                <div class="metric-source">{note}</div>
            </div>"""


@router.get(
    "/{pond_id}/view",
    response_class=HTMLResponse,
    summary="Get a visual dashboard of the digital twin state",
)
async def get_twin_view(pond_id: UUID, user: CurrentUser, session: DbSession) -> str:
    state = await get_twin_state(pond_id, user, session)

    visualizer_url = get_settings().twin_visualizer_url
    visualise_button = (
        f'<a href="{visualizer_url}" class="visualise-btn">Visualize in 3D Twin</a>'
        if visualizer_url
        else ""
    )
    badge_class = "badge-suppressed" if state.suppressed else "badge-live"
    badge_text = f"Blind state: {state.suppression_reason}" if state.suppressed else "Recent data"
    cards = "".join(
        _card(state, field, label, unit)
        for field, label, unit in (
            ("temperature_c", "Temperature", "°C"),
            ("dissolved_oxygen_mgl", "Dissolved oxygen", "mg/L"),
            ("ph", "pH", ""),
            ("salinity_ppt", "Salinity", "ppt"),
            ("ammonia_nh3_mgl", "Ammonia (TAN)", "mg/L"),
            ("turbidity_ntu", "Turbidity", "NTU"),
            ("biomass_kg_estimated", "Biomass", "kg"),
            ("fcr_estimated", "FCR", ""),
        )
    )

    html_content = f"""
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Digital Twin | Pond {state.pond_id}</title>
        <link href="https://fonts.googleapis.com/css2?family=Outfit:wght@300;400;500;600;700&display=swap" rel="stylesheet">
        <style>
            :root {{
                --bg-gradient: linear-gradient(135deg, #020617 0%, #0f172a 50%, #1e3a8a 100%);
                --card-bg: rgba(255, 255, 255, 0.03);
                --card-border: rgba(255, 255, 255, 0.08);
                --text-main: #f8fafc;
                --text-muted: #94a3b8;
                --accent: #38bdf8;
                --accent-glow: rgba(56, 189, 248, 0.4);
            }}

            * {{ margin: 0; padding: 0; box-sizing: border-box; }}

            body {{
                font-family: 'Outfit', sans-serif;
                background: var(--bg-gradient);
                color: var(--text-main);
                min-height: 100vh;
                display: flex;
                flex-direction: column;
                align-items: center;
                padding: 3rem 1rem;
                overflow-x: hidden;
            }}

            .header {{
                text-align: center;
                margin-bottom: 3rem;
                animation: fadeInDown 0.8s ease-out;
            }}

            .header h1 {{
                font-size: 2.5rem;
                font-weight: 700;
                background: linear-gradient(to right, #38bdf8, #818cf8);
                -webkit-background-clip: text;
                -webkit-text-fill-color: transparent;
                margin-bottom: 0.5rem;
            }}

            .header p {{
                color: var(--text-muted);
                font-size: 1.1rem;
            }}

            .badge {{
                display: inline-block;
                margin-top: 0.5rem;
                padding: 0.3rem 0.9rem;
                border-radius: 9999px;
                font-size: 0.85rem;
                font-weight: 600;
                letter-spacing: 0.03em;
            }}
            .badge-live {{ background: rgba(16, 185, 129, 0.15); color: #10b981; }}
            .badge-suppressed {{ background: rgba(245, 158, 11, 0.15); color: #f59e0b; }}

            .dashboard {{
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
                gap: 1.5rem;
                width: 100%;
                max-width: 1200px;
                animation: fadeInUp 0.8s ease-out forwards;
                opacity: 0;
            }}

            .metric-card {{
                background: var(--card-bg);
                border: 1px solid var(--card-border);
                backdrop-filter: blur(12px);
                -webkit-backdrop-filter: blur(12px);
                border-radius: 16px;
                padding: 1.5rem;
                display: flex;
                flex-direction: column;
                position: relative;
                overflow: hidden;
                transition: transform 0.3s ease, box-shadow 0.3s ease, border-color 0.3s ease;
            }}

            .metric-card::before {{
                content: '';
                position: absolute;
                top: 0; left: 0; right: 0; height: 2px;
                background: linear-gradient(90deg, transparent, var(--accent), transparent);
                opacity: 0;
                transition: opacity 0.3s ease;
            }}

            .metric-card:hover {{
                transform: translateY(-5px);
                box-shadow: 0 10px 30px -10px rgba(0, 0, 0, 0.5), 0 0 20px -5px var(--accent-glow);
                border-color: rgba(255, 255, 255, 0.15);
            }}

            .metric-card:hover::before {{
                opacity: 1;
            }}

            .metric-label {{
                font-size: 0.95rem;
                color: var(--text-muted);
                font-weight: 500;
                text-transform: uppercase;
                letter-spacing: 0.05em;
                margin-bottom: 0.75rem;
            }}

            .metric-value {{
                font-size: 2.5rem;
                font-weight: 700;
                color: var(--text-main);
                display: flex;
                align-items: baseline;
                gap: 0.25rem;
            }}

            .metric-source {{ margin-top: 0.75rem; color: var(--text-muted); }}
            .metric-card[data-source="simulated"] {{ border-style: dashed; border-color: #f59e0b; }}

            .metric-unit {{
                font-size: 1.1rem;
                font-weight: 400;
                color: var(--text-muted);
            }}

            @keyframes fadeInUp {{
                from {{ opacity: 0; transform: translateY(30px); }}
                to {{ opacity: 1; transform: translateY(0); }}
            }}

            @keyframes fadeInDown {{
                from {{ opacity: 0; transform: translateY(-30px); }}
                to {{ opacity: 1; transform: translateY(0); }}
            }}

            .visualise-btn {{
                display: inline-block;
                margin-top: 1.5rem;
                padding: 0.85rem 2.5rem;
                background: linear-gradient(135deg, #38bdf8, #818cf8);
                color: #ffffff;
                text-decoration: none;
                font-weight: 600;
                font-size: 1.1rem;
                border-radius: 9999px;
                box-shadow: 0 4px 15px rgba(56, 189, 248, 0.4);
                transition: transform 0.2s ease, box-shadow 0.2s ease;
                letter-spacing: 0.05em;
                animation: fadeInUp 0.8s ease-out 0.4s both;
            }}
            .visualise-btn:hover {{
                transform: translateY(-2px) scale(1.03);
                box-shadow: 0 8px 25px rgba(56, 189, 248, 0.6);
            }}
        </style>
    </head>
    <body>
        <div class="header">
            <h1>Digital Twin</h1>
            <p>Pond ID: {state.pond_id}</p>
            <span class="badge {badge_class}">
                {badge_text}
            </span>
            {visualise_button}
        </div>

        <div class="dashboard">
{cards}
        </div>
    </body>
    </html>
    """
    return html_content


@router.post(
    "/{pond_id}/whatif",
    response_model=WhatIfOut,
    status_code=status.HTTP_200_OK,
    summary="Run a what-if simulation",
    description=(
        "Applies the given scenario deltas to the current twin state and returns the simulated "
        "outcome. risk_delta is computed by re-running the real M2 risk-scoring model "
        "(app/ml_inference/numeric/m2_risk_engine.py) against the pond's actual recent chemistry "
        "with the scenario's deltas applied — not a hardcoded estimate. "
        "delta_feed_rate_pct currently has no effect: no feed-log ingestion pipeline exists to "
        "translate a feed-rate change into a chemistry or risk effect."
    ),
)
async def whatif(
    pond_id: UUID, scenario: WhatIfScenario, user: CurrentUser, session: DbSession
) -> WhatIfOut:
    pond = await authorize_pond(session, user, pond_id)
    now = utcnow()

    logs, crop = await _load(session, pond)
    doc = max((now.date() - crop.stocking_date).days, 0) if crop else None
    stocking_count = crop.post_larvae_count if crop else None

    current = await _build_state_vector(session, pond, logs, crop)
    if current.dissolved_oxygen_mgl is None:
        raise HTTPException(
            status.HTTP_409_CONFLICT,
            detail="Measure dissolved oxygen first: a what-if needs the pond's current state.",
        )
    simulated = _apply(current, scenario)

    # Both runs share the pond's history and differ only in the latest point.
    history = _points_from_logs(logs)
    baseline_points = [*history[:-1], _point(current, history)]
    scenario_points = [*history[:-1], _point(simulated, history)]

    baseline_result = m2_risk_engine.score_pond(
        points=baseline_points,
        species_text=pond.species,
        doc_value=doc,
        stocking_count=stocking_count,
        now=now,
    )
    scenario_result = m2_risk_engine.score_pond(
        points=scenario_points,
        species_text=pond.species,
        doc_value=doc,
        stocking_count=stocking_count,
        now=now,
    )
    risk_delta = round(scenario_result.risk_score - baseline_result.risk_score, 4)

    return WhatIfOut(
        pond_id=pond_id,
        scenario=scenario,
        simulated_state=simulated,
        risk_delta=risk_delta,
        generated_at=now,
    )


def _apply(state: StateVector, scenario: WhatIfScenario) -> StateVector:
    """A value nobody measured stays unavailable: there is nothing to add to."""
    changes: dict[str, float] = {}
    for field, delta, lowest in (
        ("temperature_c", scenario.delta_temperature_c, None),
        ("dissolved_oxygen_mgl", scenario.delta_dissolved_oxygen_mgl, 0.0),
        ("salinity_ppt", scenario.delta_salinity_ppt, 0.0),
    ):
        value = getattr(state, field)
        if delta and value is not None:
            changed = round(value + delta, 2)
            changes[field] = changed if lowest is None else max(changed, lowest)
    return state.model_copy(
        update={
            **changes,
            "sources": {**state.sources, **dict.fromkeys(changes, "simulated")},
            "recorded_at": {k: v for k, v in state.recorded_at.items() if k not in changes},
        }
    )


def _point(
    state: StateVector, history: list[m2_risk_engine.RawLogPoint]
) -> m2_risk_engine.RawLogPoint:
    last = history[-1] if history else None
    return m2_risk_engine.RawLogPoint(
        recorded_at=last.recorded_at if last else state.as_of,
        do_mg_l=state.dissolved_oxygen_mgl,
        tan_mg_l=state.ammonia_nh3_mgl,
        ph=state.ph,
        water_temp_c=state.temperature_c,
        alkalinity_mg_l=last.alkalinity_mg_l if last else None,
        no2_mg_l=last.no2_mg_l if last else None,
        no3_mg_l=last.no3_mg_l if last else None,
        salinity_ppt=state.salinity_ppt,
    )


def _points_from_logs(logs: list[Log]) -> list[m2_risk_engine.RawLogPoint]:
    return [
        m2_risk_engine.RawLogPoint(
            recorded_at=log.recorded_at,
            do_mg_l=log.dissolved_oxygen_mgl,
            tan_mg_l=log.ammonia_nh3_mgl,
            ph=log.ph,
            water_temp_c=log.temperature_c,
            alkalinity_mg_l=log.alkalinity_mgl,
            no2_mg_l=log.nitrite_mgl,
            no3_mg_l=log.nitrate_mgl,
            salinity_ppt=log.salinity_ppt,
        )
        for log in logs
    ]
