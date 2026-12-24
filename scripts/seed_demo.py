#!/usr/bin/env python3
"""Seed and drive the AquaVerse demo.

    python scripts/seed_demo.py seed            # accounts, farms, 14 days of history
    python scripts/seed_demo.py tick --every 60 # keep readings arriving

Pond histories come from the project's own PondSimulator, with a scenario
applied to the last hours. Every reading is stored with source="simulated", and
clients label it as such. Alerts are raised by the same rules as real readings.

Refuses to run unless APP_ENV is development or demo.
"""

from __future__ import annotations

import argparse
import asyncio
import math
import os
import random
import sys
import uuid
from dataclasses import dataclass
from datetime import datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from sqlalchemy import delete, select

from app.core.timezones import utcnow
from app.db.models import (
    Advisory,
    Crop,
    FeedingRecord,
    FieldVisit,
    Intervention,
    Log,
    MortalityRecord,
    Notification,
    Pond,
    User,
)
from app.db.session import close_db, get_async_session, init_db
from app.ingest.router import raise_alerts_for_log
from app.ml_inference.numeric.m3_engine import _ensure_engine_dir_on_path
from scripts.demo_env import require_demo_env

NAMESPACE = uuid.UUID("6f1a3b1e-0d0b-4b43-9a55-0a7a3c1d5e00")
HISTORY_DAYS = 14
DISTRICT = "Nagapattinam"


def demo_id(name: str) -> uuid.UUID:
    return uuid.uuid5(NAMESPACE, name)


@dataclass(frozen=True)
class DemoPond:
    owner: str
    name: str
    species: str
    species_key: str
    day_of_culture: int
    scenario: str
    village: str
    lon: float
    lat: float


# Numbers in the 9000000xxx block: accepted by the phone validator, used only
# with the mock OTP provider, so no SMS is ever sent to them.
FARMERS = {
    "murugan": ("+919000000101", "Demo Farmer Murugan", "Vedaranyam"),
    "selvi": ("+919000000102", "Demo Farmer Selvi", "Velankanni"),
    "anbu": ("+919000000103", "Demo Farmer Anbu", "Tharangambadi"),
    "ravi": ("+919000000104", "Demo Farmer Ravi", "Vedaranyam"),
    "lakshmi": ("+919000000105", "Demo Farmer Lakshmi", "Vedaranyam"),
    "mani": ("+919000000106", "Demo Farmer Mani", "Velankanni"),
    "devi": ("+919000000107", "Demo Farmer Devi", "Tharangambadi"),
    "kumar": ("+919000000108", "Demo Farmer Kumar", "Tharangambadi"),
}
OFFICER = ("+919000000201", "Demo Officer Kavitha")

# One pond per farmer, as the app and POST /v1/ponds expect.
PONDS = (
    DemoPond("ravi", "North pond", "Litopenaeus vannamei", "vannamei", 52, "normal", "Vedaranyam", 79.846, 10.374),
    DemoPond("murugan", "Canal pond", "Litopenaeus vannamei", "vannamei", 68, "oxygen_decline", "Vedaranyam", 79.851, 10.379),
    DemoPond("lakshmi", "New pond", "Litopenaeus vannamei", "vannamei", 21, "missing_telemetry", "Vedaranyam", 79.842, 10.369),
    DemoPond("selvi", "Temple pond", "Oreochromis niloticus (GIFT)", "gift_tilapia", 75, "ammonia_buildup", "Velankanni", 79.843, 10.682),
    DemoPond("mani", "Palm pond", "Oreochromis niloticus (GIFT)", "gift_tilapia", 60, "reduced_feeding", "Velankanni", 79.839, 10.688),
    DemoPond("anbu", "Shore pond", "Litopenaeus vannamei", "vannamei", 80, "aerator_failure", "Tharangambadi", 79.855, 11.027),
    DemoPond("devi", "East pond", "Litopenaeus vannamei", "vannamei", 45, "stress", "Tharangambadi", 79.849, 11.033),
    DemoPond("kumar", "Mangrove pond", "Litopenaeus vannamei", "vannamei", 88, "mortality_risk", "Tharangambadi", 79.858, 11.021),
)  # fmt: skip


def simulate(pond: DemoPond, end: datetime) -> list[dict[str, float | datetime]]:
    """The last HISTORY_DAYS of an hourly run, ending at `end`."""
    _ensure_engine_dir_on_path()
    from sim.simulator import PondSimulator  # type: ignore[import-not-found]
    from sim.species import get_species  # type: ignore[import-not-found]

    species = get_species(pond.species_key)
    frame = PondSimulator(
        pond.species_key,
        stocking_count=60,
        management_quality=0.9,
        seed=demo_id(pond.name).int % 2**32,
    ).run(days=pond.day_of_culture)
    # The simulator's day starts at local midnight; line its hours up with ours.
    local_hour = (end + timedelta(hours=5, minutes=30)).hour
    frame = frame.iloc[: len(frame) - 23 + local_hour].tail(HISTORY_DAYS * 24)
    rows = []
    for offset, (_, r) in enumerate(frame.iloc[::-1].iterrows()):
        rows.append(
            {
                "recorded_at": end - timedelta(hours=offset),
                "temperature_c": round(float(r["water_temp_c"]), 2),
                "dissolved_oxygen_mgl": round(
                    max(float(r["do_mg_l"]), species.do_stress_threshold_mg_l + 1.0), 2
                ),
                "ph": round(float(r["ph"]), 2),
                "salinity_ppt": round(float(r["salinity_ppt"]), 1),
                "ammonia_nh3_mgl": round(min(float(r["tan_mg_l"]), 0.6), 3),
                "nitrite_mgl": round(float(r["no2_mg_l"]), 3),
                "alkalinity_mgl": round(float(r["alkalinity_mg_l"]), 1),
            }
        )
    rows.reverse()
    return rows


def apply_scenario(
    pond: DemoPond, rows: list[dict[str, float | datetime]]
) -> list[dict[str, float | datetime]]:
    _ensure_engine_dir_on_path()
    from sim.species import get_species  # type: ignore[import-not-found]

    sp = get_species(pond.species_key)
    stress, lethal = sp.do_stress_threshold_mg_l, sp.do_lethal_mg_l

    def ramp(field: str, hours: int, target: float) -> None:
        tail = rows[-hours:]
        start = float(tail[0][field])  # type: ignore[arg-type]
        for i, row in enumerate(tail):
            row[field] = round(start + (target - start) * (i / (hours - 1)) ** 1.5, 3)

    match pond.scenario:
        case "oxygen_decline":
            ramp("dissolved_oxygen_mgl", 8, stress - 0.4)
        case "aerator_failure":
            ramp("dissolved_oxygen_mgl", 4, max(lethal - 0.2, 0.3))
        case "ammonia_buildup":
            ramp("ammonia_nh3_mgl", 48, 1.6)
        case "stress":
            ramp("dissolved_oxygen_mgl", 24, stress + 0.2)
            ramp("temperature_c", 24, 33.5)
            ramp("ph", 24, 9.2)
        case "mortality_risk":
            ramp("dissolved_oxygen_mgl", 36, stress - 0.2)
            ramp("ammonia_nh3_mgl", 72, 1.3)
            ramp("temperature_c", 36, 33.0)
        case "missing_telemetry":
            return rows[:-30]
    return rows


async def seed() -> None:
    now = utcnow().replace(minute=0, second=0, microsecond=0)
    async with get_async_session() as db:
        # Only ever touch rows this script owns: its ponds, and any its demo farmers
        # gained since. Pond deletes cascade.
        demo_farmers = select(User.id).where(User.phone.in_([f[0] for f in FARMERS.values()]))
        await db.execute(
            delete(Pond).where(
                Pond.id.in_([demo_id(p.name) for p in PONDS]) | Pond.owner_user_id.in_(demo_farmers)
            )
        )
        demo_accounts = select(User.id).where(
            User.phone.in_([OFFICER[0], *(f[0] for f in FARMERS.values())])
        )
        await db.execute(delete(Notification).where(Notification.user_id.in_(demo_accounts)))
        await db.execute(delete(Advisory).where(Advisory.id == demo_id("advisory")))

        async def account(key: str, phone: str, name: str, role: str, village: str | None) -> User:
            user = (await db.execute(select(User).where(User.phone == phone))).scalar_one_or_none()
            if user is None:
                user = User(id=demo_id(key), phone=phone)
                db.add(user)
            user.name, user.role, user.district, user.village = name, role, DISTRICT, village
            user.is_active, user.preferred_language = True, "ta"
            await db.flush()
            return user

        owners = {
            key: await account(key, phone, name, "farmer", village)
            for key, (phone, name, village) in FARMERS.items()
        }
        officer = await account("officer", OFFICER[0], OFFICER[1], "staff", None)

        if password := os.environ.get("DEMO_ADMIN_PASSWORD"):
            import bcrypt

            admin = await db.get(User, demo_id("admin")) or User(id=demo_id("admin"))
            admin.username, admin.name, admin.role = "demo_admin", "Demo Admin", "admin"
            admin.password_hash = bcrypt.hashpw(password.encode(), bcrypt.gensalt()).decode()
            db.add(admin)

        for spec in PONDS:
            await _seed_pond(db, spec, owners[spec.owner], officer, now)

        db.add(
            Advisory(
                id=demo_id("advisory"),
                title="[DEMO] இரவு நேர ஆக்சிஜன் கவனம் / Watch night-time oxygen",
                body="மேகமூட்டமான நாட்களில் இரவில் ஆக்சிஜன் குறையலாம். அதிகாலையில் அளவிடுங்கள்.\n"
                "Oxygen can fall at night after cloudy days. Measure before dawn.",
                language="ta",
                target_district=DISTRICT,
                severity="warning",
                issued_by=officer.id,
                expires_at=now + timedelta(days=14),
            )
        )
        await db.commit()
    print(f"Seeded {len(FARMERS)} farmers, 1 officer and {len(PONDS)} ponds in {DISTRICT}.")
    for phone, name, _ in FARMERS.values():
        print(f"  farmer   {phone}  {name}")
    print(f"  officer  {OFFICER[0]}  {OFFICER[1]}")


async def _seed_pond(db, spec: DemoPond, owner: User, officer: User, now: datetime) -> None:
    pond = Pond(
        id=demo_id(spec.name),
        owner_user_id=owner.id,
        name=spec.name,
        district=DISTRICT,
        village=spec.village,
        area_hectares=0.5,
        depth_meters=1.4,
        species=spec.species,
        geom=f"SRID=4326;POINT({spec.lon} {spec.lat})",
        notes="Demo pond with simulated readings.",
    )
    db.add(pond)
    await db.flush()
    crop = Crop(
        id=demo_id(f"crop:{spec.name}"),
        pond_id=pond.id,
        species=spec.species,
        stocking_date=(now - timedelta(days=spec.day_of_culture)).date(),
        post_larvae_count=200_000 if spec.species_key == "vannamei" else 15_000,
    )
    db.add(crop)
    await db.flush()

    rows = apply_scenario(spec, simulate(spec, now))
    logs = [
        Log(pond_id=pond.id, crop_id=crop.id, recorded_by=owner.id, source="simulated", **r)
        for r in rows
    ]
    db.add_all(logs)
    await db.flush()
    await raise_alerts_for_log(db, logs[-1], pond)

    rng = random.Random(spec.name)
    base = 42.0 if spec.species_key == "vannamei" else 28.0
    for day in range(HISTORY_DAYS):
        reduced = spec.scenario == "reduced_feeding" and day < 4
        for hour in (7, 17):
            at = (now - timedelta(days=day)).replace(hour=hour) - timedelta(hours=5, minutes=30)
            if at > now:
                continue
            db.add(
                FeedingRecord(
                    pond_id=pond.id,
                    crop_id=crop.id,
                    recorded_at=at,
                    recorded_by=owner.id,
                    quantity_kg=round(base * (0.4 if reduced else 1) * rng.uniform(0.92, 1.06), 1),
                    tray_status="full" if reduced else rng.choice(["empty", "empty", "partial"]),
                    source="simulated",
                )
            )
    deaths = {
        "aerator_failure": 260,
        "mortality_risk": 480,
        "stress": 90,
        "ammonia_buildup": 40,
    }.get(spec.scenario, 6)
    for day in range(3):
        db.add(
            MortalityRecord(
                pond_id=pond.id,
                crop_id=crop.id,
                recorded_at=now - timedelta(days=day, hours=1),
                recorded_by=owner.id,
                count=round(deaths / 2**day),
                source="simulated",
            )
        )

    if spec.scenario == "ammonia_buildup":
        db.add(
            FieldVisit(
                id=demo_id("visit"),
                pond_id=pond.id,
                officer_id=officer.id,
                status="planned",
                scheduled_for=now + timedelta(hours=3),
                purpose="Check ammonia and the feeding routine",
            )
        )
    if spec.scenario == "oxygen_decline":
        db.add(
            Intervention(
                id=demo_id("intervention"),
                pond_id=pond.id,
                officer_id=officer.id,
                kind="aeration",
                instructions="Run both aerators from 10 pm to 6 am and record oxygen at 5 am.",
                due_at=now + timedelta(hours=18),
            )
        )


async def tick() -> None:
    """Add one reading per live pond, drifting towards its scenario's state."""
    async with get_async_session() as db:
        for spec in PONDS:
            if spec.scenario == "missing_telemetry":
                continue
            pond = await db.get(Pond, demo_id(spec.name))
            if pond is None:
                sys.exit("Run the seed command first.")
            last = (
                await db.execute(
                    select(Log)
                    .where(Log.pond_id == pond.id, Log.source == "simulated")
                    .order_by(Log.recorded_at.desc())
                    .limit(1)
                )
            ).scalar_one()
            now = utcnow()
            hour = (now + timedelta(hours=5, minutes=30)).hour
            swing = 0.05 * math.sin((hour - 9) / 24 * 2 * math.pi)
            jitter = random.gauss
            entry = Log(
                pond_id=pond.id,
                crop_id=last.crop_id,
                recorded_at=now,
                recorded_by=last.recorded_by,
                source="simulated",
                dissolved_oxygen_mgl=round(
                    max((last.dissolved_oxygen_mgl or 5) + swing + jitter(0, 0.04), 0.2), 2
                ),
                temperature_c=round((last.temperature_c or 29) + jitter(0, 0.05), 2),
                ph=round(min(max((last.ph or 8) + jitter(0, 0.01), 6), 9.6), 2),
                salinity_ppt=last.salinity_ppt,
                ammonia_nh3_mgl=round(max((last.ammonia_nh3_mgl or 0.1) + jitter(0, 0.005), 0), 3),
                nitrite_mgl=last.nitrite_mgl,
                alkalinity_mgl=last.alkalinity_mgl,
            )
            db.add(entry)
            await db.flush()
            await raise_alerts_for_log(db, entry, pond)
        await db.commit()


async def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("seed", "tick"))
    parser.add_argument("--every", type=int, default=0, help="repeat tick every N seconds")
    args = parser.parse_args()
    require_demo_env()
    await init_db()
    try:
        if args.command == "seed":
            await seed()
            return
        while True:
            await tick()
            print(f"{utcnow():%H:%M:%S} readings added", flush=True)
            if not args.every:
                return
            await asyncio.sleep(args.every)
    finally:
        await close_db()


if __name__ == "__main__":
    asyncio.run(main())
