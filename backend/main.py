from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
import json
import math
import os
from pathlib import Path
import secrets
from typing import Any, Literal
import urllib.error
import urllib.request
from uuid import uuid4

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

try:
    from .database import get_connection, init_db
except ImportError:
    from database import get_connection, init_db


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


# ---------------------------------------------------------------------------
# Explainable ML Wellness Scorer (pure Python, safe fallback if missing)
# ---------------------------------------------------------------------------

_SCORER_PATH = Path(__file__).resolve().parent / "wellness_scorer.json"

_DEFAULT_SCORER_MODEL: dict[str, Any] = {
    "model_version": "gm-default-fallback-v1",
    "features": [
        "gait_speed_mps",
        "cadence_spm",
        "symmetry_pct",
        "stride_cv_pct",
        "reaction_ms",
        "digit_span_max",
        "dual_task_cost_pct",
    ],
    "means": {
        "gait_speed_mps": 0.88,
        "cadence_spm": 97.0,
        "symmetry_pct": 89.5,
        "stride_cv_pct": 5.3,
        "reaction_ms": 510.0,
        "digit_span_max": 4.4,
        "dual_task_cost_pct": 16.5,
    },
    "stds": {
        "gait_speed_mps": 0.21,
        "cadence_spm": 13.0,
        "symmetry_pct": 6.5,
        "stride_cv_pct": 2.7,
        "reaction_ms": 125.0,
        "digit_span_max": 1.1,
        "dual_task_cost_pct": 9.8,
    },
    "weights": {
        "gait_speed_mps": 0.85,
        "cadence_spm": 0.55,
        "symmetry_pct": 0.65,
        "stride_cv_pct": -0.75,
        "reaction_ms": -0.60,
        "digit_span_max": 0.50,
        "dual_task_cost_pct": -0.70,
    },
    "bias": 0.10,
    "thresholds": {"green_min": 75, "amber_min": 50},
}

_SCORER_MODEL: dict[str, Any] | None = None
_SCORER_LOADED_FROM_FILE = False


def _load_scorer_model(force_recheck: bool = False) -> dict[str, Any]:
    global _SCORER_MODEL, _SCORER_LOADED_FROM_FILE
    if _SCORER_MODEL is not None and (_SCORER_LOADED_FROM_FILE or not force_recheck):
        return _SCORER_MODEL
    if _SCORER_PATH.exists():
        try:
            data = json.loads(_SCORER_PATH.read_text(encoding="utf-8"))
            if isinstance(data, dict) and "weights" in data and "means" in data:
                _SCORER_MODEL = data
                _SCORER_LOADED_FROM_FILE = True
                return _SCORER_MODEL
        except Exception:
            pass
    _SCORER_MODEL = _DEFAULT_SCORER_MODEL
    _SCORER_LOADED_FROM_FILE = False
    return _SCORER_MODEL


def _sigmoid(z: float) -> float:
    if z >= 0:
        return 1.0 / (1.0 + math.exp(-z))
    ep = math.exp(z)
    return ep / (1.0 + ep)


def _tier_for_score(score: int, thresholds: dict[str, Any]) -> str:
    green_min = int(thresholds.get("green_min", 75))
    amber_min = int(thresholds.get("amber_min", 50))
    if score >= green_min:
        return "Baseline Steady"
    if score >= amber_min:
        return "Watch Trend"
    return "Consult a Specialist"


def _format_target_note(feat: str, val: float) -> str:
    return {
        "gait_speed_mps": f"Gait Speed: {val:.2f} m/s (below typical target)",
        "cadence_spm": f"Cadence: {round(val)} spm (slower than typical target)",
        "symmetry_pct": f"Step Symmetry: {round(val)}% (below typical target)",
        "stride_cv_pct": f"Stride Variability: {val:.1f}% (higher than typical target)",
        "reaction_ms": f"Reaction Time: {round(val)} ms (slower than typical target)",
        "digit_span_max": f"Digit Span: {round(val)} digits (below typical target)",
        "dual_task_cost_pct": f"Dual-Task Cost: {val:.1f}% (higher than typical target)",
    }.get(feat, f"{feat}: {val:.1f} (watch trend)")


def _score_session_dict(
    session: dict[str, Any],
    baseline: dict[str, Any] | None = None,
) -> tuple[int, dict[str, Any]]:
    model = _load_scorer_model(force_recheck=True)
    features: list[str] = model.get("features", _DEFAULT_SCORER_MODEL["features"])
    means: dict[str, float] = model.get("means", {})
    stds: dict[str, float] = model.get("stds", {})
    weights: dict[str, float] = model.get("weights", {})
    bias = float(model.get("bias", 0.0))
    thresholds: dict[str, Any] = model.get("thresholds", {"green_min": 75, "amber_min": 50})

    z_sum = bias
    factors: list[dict[str, Any]] = []

    for feat in features:
        raw_val = session.get(feat)
        mean_val = float(means.get(feat, 0.0))
        std_val = float(stds.get(feat, 1.0)) or 1.0
        w = float(weights.get(feat, 0.0))

        # Safeguard: null features default to feature mean (z = 0, no penalty).
        if raw_val is None:
            z = 0.0
            contrib = 0.0
        else:
            val = float(raw_val)
            z = (val - mean_val) / std_val
            contrib = w * z

            delta_pct: float | None = None
            base_val = baseline.get(feat) if baseline else None
            if base_val is not None and float(base_val) != 0:
                delta_pct = ((val - float(base_val)) / abs(float(base_val))) * 100.0
            elif mean_val != 0:
                delta_pct = ((val - mean_val) / abs(mean_val)) * 100.0

            label_text = (
                _format_target_note(feat, val)
                if contrib < 0 and (delta_pct is None or abs(delta_pct) < 2.0)
                else f"{feat} ({delta_pct:+.1f}%)"
                if delta_pct is not None
                else f"{feat}: {val:.2f}"
            )

            factors.append(
                {
                    "feature": feat,
                    "value": round(val, 3),
                    "contribution": round(contrib, 4),
                    "delta_pct": round(delta_pct, 1) if delta_pct is not None else None,
                    "description": label_text,
                }
            )

        z_sum += contrib

    prob = _sigmoid(z_sum)
    score = max(0, min(100, round(prob * 100.0)))
    factors.sort(key=lambda item: abs(item["contribution"]), reverse=True)

    return score, {
        "model_version": model.get("model_version", "gm-default-fallback-v1"),
        "tier": _tier_for_score(score, thresholds),
        "factors": factors[:3],
    }


# ---------------------------------------------------------------------------
# Pydantic Models
# ---------------------------------------------------------------------------


class ProfileUpsertRequest(BaseModel):
    id: str | None = None
    full_name: str = Field(..., min_length=1, max_length=120)
    age: int = Field(..., ge=1, le=125)
    height_cm: float = Field(..., ge=50, le=250)
    preferred_lang: Literal["en", "hi", "mr"] = "en"
    role: Literal["senior", "caregiver"] = "senior"
    created_at: str | None = None


class ProfileResponse(BaseModel):
    id: str
    full_name: str
    age: int
    height_cm: float
    preferred_lang: str
    role: str
    created_at: str


class ConsentRequest(BaseModel):
    id: str | None = None
    user_id: str = Field(..., min_length=1)
    consent_version: str = Field(default="dpdp-v1", min_length=1)
    accepted: bool = True
    accepted_at: str | None = None


class ConsentResponse(BaseModel):
    id: str
    user_id: str
    consent_version: str
    accepted: bool
    accepted_at: str


class SessionCreateRequest(BaseModel):
    id: str | None = None
    user_id: str = Field(..., min_length=1)
    mode: Literal["camera_walk", "imu_sway", "cognitive_only", "dual_task"]
    gait_speed_mps: float | None = None
    cadence_spm: float | None = None
    symmetry_pct: float | None = None
    stride_cv_pct: float | None = None
    reaction_ms: float | None = None
    digit_span_max: int | None = None
    dual_task_cost_pct: float | None = None
    wellness_score: int | None = Field(default=None, ge=0, le=100)
    factor_breakdown: dict[str, Any] | str | None = None
    created_at: str | None = None


class SessionResponse(BaseModel):
    id: str
    user_id: str
    mode: str
    gait_speed_mps: float | None = None
    cadence_spm: float | None = None
    symmetry_pct: float | None = None
    stride_cv_pct: float | None = None
    reaction_ms: float | None = None
    digit_span_max: int | None = None
    dual_task_cost_pct: float | None = None
    wellness_score: int | None = None
    factor_breakdown: str | None = None
    created_at: str


class ShareTokenResponse(BaseModel):
    token: str
    user_id: str
    expires_at: str


class ShareSnapshotResponse(BaseModel):
    first_name: str
    generated_at: str
    expires_at: str
    sessions: list[SessionResponse]


class DeleteUserResponse(BaseModel):
    user_id: str
    deleted: dict[str, int]
    status: str


# ---------------------------------------------------------------------------
# FastAPI App
# ---------------------------------------------------------------------------


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    _load_scorer_model(force_recheck=True)
    yield


app = FastAPI(
    title="GatiMitra API",
    version="0.2.0",
    description=(
        "Privacy-first FastAPI + SQLite backend for GatiMitra preventive "
        "wellness numeric metrics and DPDP consent logs."
    ),
    lifespan=lifespan,
)

# Permissive CORS for local Flutter Web development.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health_check() -> dict[str, str]:
    return {"status": "ok", "service": "GatiMitra API", "db": "sqlite"}


# ---------------------------------------------------------------------------
# Profiles
# ---------------------------------------------------------------------------


@app.post("/api/profiles", response_model=ProfileResponse)
def upsert_profile(payload: ProfileUpsertRequest) -> ProfileResponse:
    user_id = (payload.id or str(uuid4())).strip()
    created_at = payload.created_at or _utc_now_iso()

    with get_connection() as conn:
        conn.execute(
            """
            INSERT INTO profiles (id, full_name, age, height_cm, preferred_lang, role, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                full_name = excluded.full_name,
                age = excluded.age,
                height_cm = excluded.height_cm,
                preferred_lang = excluded.preferred_lang,
                role = excluded.role
            """,
            (
                user_id,
                payload.full_name.strip(),
                payload.age,
                payload.height_cm,
                payload.preferred_lang,
                payload.role,
                created_at,
            ),
        )
        conn.commit()
        row = conn.execute("SELECT * FROM profiles WHERE id = ?", (user_id,)).fetchone()

    return ProfileResponse(**dict(row))


@app.get("/api/profiles/{user_id}", response_model=ProfileResponse)
def get_profile(user_id: str) -> ProfileResponse:
    with get_connection() as conn:
        row = conn.execute("SELECT * FROM profiles WHERE id = ?", (user_id,)).fetchone()

    if row is None:
        raise HTTPException(status_code=404, detail="Profile not found")

    return ProfileResponse(**dict(row))


# ---------------------------------------------------------------------------
# Consent (DPDP)
# ---------------------------------------------------------------------------


@app.post("/api/consent", response_model=ConsentResponse)
def save_consent(payload: ConsentRequest) -> ConsentResponse:
    consent_id = payload.id or str(uuid4())
    accepted_at = payload.accepted_at or _utc_now_iso()
    accepted_int = 1 if payload.accepted else 0

    with get_connection() as conn:
        conn.execute(
            """
            INSERT INTO consent_logs (id, user_id, consent_version, accepted, accepted_at)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                consent_version = excluded.consent_version,
                accepted = excluded.accepted,
                accepted_at = excluded.accepted_at
            """,
            (
                consent_id,
                payload.user_id.strip(),
                payload.consent_version,
                accepted_int,
                accepted_at,
            ),
        )
        conn.commit()
        row = conn.execute(
            "SELECT * FROM consent_logs WHERE id = ?", (consent_id,)
        ).fetchone()

    return ConsentResponse(
        id=row["id"],
        user_id=row["user_id"],
        consent_version=row["consent_version"],
        accepted=bool(row["accepted"]),
        accepted_at=row["accepted_at"],
    )


# ---------------------------------------------------------------------------
# Right to Erasure (DPDP)
# ---------------------------------------------------------------------------


@app.delete("/api/users/{user_id}", response_model=DeleteUserResponse)
def delete_user_data(user_id: str) -> DeleteUserResponse:
    conn = get_connection()
    try:
        conn.execute("BEGIN")
        share_cur = conn.execute(
            "DELETE FROM share_tokens WHERE user_id = ?", (user_id,)
        )
        sessions_cur = conn.execute(
            "DELETE FROM assessment_sessions WHERE user_id = ?", (user_id,)
        )
        consent_cur = conn.execute(
            "DELETE FROM consent_logs WHERE user_id = ?", (user_id,)
        )
        profiles_cur = conn.execute("DELETE FROM profiles WHERE id = ?", (user_id,))
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()

    return DeleteUserResponse(
        user_id=user_id,
        deleted={
            "share_tokens": share_cur.rowcount,
            "assessment_sessions": sessions_cur.rowcount,
            "consent_logs": consent_cur.rowcount,
            "profiles": profiles_cur.rowcount,
        },
        status="erased",
    )


# ---------------------------------------------------------------------------
# Assessment Sessions (numeric metrics only)
# ---------------------------------------------------------------------------


@app.post("/api/sessions", response_model=SessionResponse)
def create_session(payload: SessionCreateRequest) -> SessionResponse:
    session_id = payload.id or str(uuid4())
    created_at = payload.created_at or _utc_now_iso()
    user_id = payload.user_id.strip()

    raw_session_metrics = {
        "gait_speed_mps": payload.gait_speed_mps,
        "cadence_spm": payload.cadence_spm,
        "symmetry_pct": payload.symmetry_pct,
        "stride_cv_pct": payload.stride_cv_pct,
        "reaction_ms": payload.reaction_ms,
        "digit_span_max": payload.digit_span_max,
        "dual_task_cost_pct": payload.dual_task_cost_pct,
    }

    wellness_score = payload.wellness_score
    factor_breakdown_str: str | None
    if isinstance(payload.factor_breakdown, dict):
        factor_breakdown_str = json.dumps(payload.factor_breakdown)
    else:
        factor_breakdown_str = payload.factor_breakdown

    with get_connection() as conn:
        if wellness_score is None or factor_breakdown_str is None:
            baseline_row = conn.execute(
                """
                SELECT * FROM assessment_sessions
                WHERE user_id = ?
                ORDER BY created_at ASC
                LIMIT 1
                """,
                (user_id,),
            ).fetchone()
            baseline_dict = dict(baseline_row) if baseline_row is not None else None
            auto_score, auto_breakdown = _score_session_dict(
                raw_session_metrics,
                baseline=baseline_dict,
            )
            if wellness_score is None:
                wellness_score = auto_score
            if factor_breakdown_str is None:
                factor_breakdown_str = json.dumps(auto_breakdown)

        conn.execute(
            """
            INSERT INTO assessment_sessions (
                id, user_id, mode, gait_speed_mps, cadence_spm, symmetry_pct,
                stride_cv_pct, reaction_ms, digit_span_max, dual_task_cost_pct,
                wellness_score, factor_breakdown, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                session_id,
                user_id,
                payload.mode,
                payload.gait_speed_mps,
                payload.cadence_spm,
                payload.symmetry_pct,
                payload.stride_cv_pct,
                payload.reaction_ms,
                payload.digit_span_max,
                payload.dual_task_cost_pct,
                wellness_score,
                factor_breakdown_str,
                created_at,
            ),
        )
        conn.commit()
        row = conn.execute(
            "SELECT * FROM assessment_sessions WHERE id = ?", (session_id,)
        ).fetchone()

    return SessionResponse(**dict(row))


@app.get("/api/sessions/{user_id}", response_model=list[SessionResponse])
def list_sessions(user_id: str) -> list[SessionResponse]:
    with get_connection() as conn:
        rows = conn.execute(
            """
            SELECT * FROM assessment_sessions
            WHERE user_id = ?
            ORDER BY created_at DESC
            """,
            (user_id,),
        ).fetchall()

    return [SessionResponse(**dict(row)) for row in rows]


# ---------------------------------------------------------------------------
# Read-only Clinician Share Snapshot
# ---------------------------------------------------------------------------


@app.post("/api/share/{user_id}", response_model=ShareTokenResponse)
def create_share_token(user_id: str, days_valid: int = 7) -> ShareTokenResponse:
    safe_days = max(1, min(days_valid, 30))
    token = secrets.token_urlsafe(18)
    expires_at = (datetime.now(timezone.utc) + timedelta(days=safe_days)).isoformat()

    with get_connection() as conn:
        profile = conn.execute(
            "SELECT id FROM profiles WHERE id = ?", (user_id,)
        ).fetchone()
        if profile is None:
            raise HTTPException(status_code=404, detail="Profile not found")

        conn.execute(
            "INSERT INTO share_tokens (token, user_id, expires_at) VALUES (?, ?, ?)",
            (token, user_id, expires_at),
        )
        conn.commit()

    return ShareTokenResponse(token=token, user_id=user_id, expires_at=expires_at)


@app.get("/api/share/{token}", response_model=ShareSnapshotResponse)
def get_share_snapshot(token: str) -> ShareSnapshotResponse:
    with get_connection() as conn:
        token_row = conn.execute(
            "SELECT * FROM share_tokens WHERE token = ?", (token,)
        ).fetchone()
        if token_row is None:
            raise HTTPException(status_code=404, detail="Share token not found")

        expires_at_str = token_row["expires_at"]
        expires_at = datetime.fromisoformat(expires_at_str)
        if expires_at.tzinfo is None:
            expires_at = expires_at.replace(tzinfo=timezone.utc)
        if datetime.now(timezone.utc) > expires_at:
            raise HTTPException(status_code=410, detail="Share token expired")

        profile_row = conn.execute(
            "SELECT full_name FROM profiles WHERE id = ?", (token_row["user_id"],)
        ).fetchone()
        if profile_row is None:
            raise HTTPException(status_code=404, detail="Profile not found")

        session_rows = conn.execute(
            """
            SELECT * FROM assessment_sessions
            WHERE user_id = ?
            ORDER BY created_at DESC
            """,
            (token_row["user_id"],),
        ).fetchall()

    full_name = (profile_row["full_name"] or "").strip()
    first_name = full_name.split()[0] if full_name else "Member"

    return ShareSnapshotResponse(
        first_name=first_name,
        generated_at=_utc_now_iso(),
        expires_at=expires_at_str,
        sessions=[SessionResponse(**dict(row)) for row in session_rows],
    )


# ---------------------------------------------------------------------------
# Hackathon 30-Day Demo Profile Seeder
# ---------------------------------------------------------------------------


@app.post("/api/demo/seed/{preset}", response_model=ProfileResponse)
def seed_demo_profile(preset: Literal["stable", "drift"]) -> ProfileResponse:
    now = datetime.now(timezone.utc)
    if preset == "stable":
        user_id = "demo-ramesh-stable"
        full_name = "Ramesh Joshi"
        age = 68
        height_cm = 168.0
        points = [
            # (days_ago, mode, gait_speed, cadence, sym, cv, rt, span, dtc)
            (29, "camera_walk", 1.11, 108.0, 95.0, 2.8, None, None, None),
            (26, "cognitive_only", None, None, None, None, 398.0, 6, None),
            (23, "dual_task", 1.05, 105.0, 94.0, 3.0, None, None, 6.2),
            (19, "camera_walk", 1.13, 109.0, 95.5, 2.7, None, None, None),
            (16, "cognitive_only", None, None, None, None, 388.0, 6, None),
            (13, "dual_task", 1.06, 106.0, 94.5, 2.9, None, None, 6.8),
            (9, "camera_walk", 1.12, 108.5, 95.2, 2.8, None, None, None),
            (6, "cognitive_only", None, None, None, None, 382.0, 6, None),
            (3, "dual_task", 1.05, 105.5, 94.8, 3.1, None, None, 7.1),
            (0, "camera_walk", 1.14, 109.5, 95.8, 2.6, None, None, None),
        ]
    else:
        user_id = "demo-sunita-drift"
        full_name = "Sunita Deshmukh"
        age = 72
        height_cm = 156.0
        points = [
            (29, "camera_walk", 1.06, 104.0, 93.0, 3.4, None, None, None),
            (26, "cognitive_only", None, None, None, None, 430.0, 5, None),
            (23, "dual_task", 0.97, 99.0, 90.0, 4.3, None, None, 8.5),
            (19, "camera_walk", 1.00, 99.5, 89.0, 4.8, None, None, None),
            (16, "cognitive_only", None, None, None, None, 515.0, 4, None),
            (13, "dual_task", 0.86, 91.0, 85.0, 6.2, None, None, 14.2),
            (9, "camera_walk", 0.94, 93.0, 84.0, 6.8, None, None, None),
            (6, "cognitive_only", None, None, None, None, 600.0, 4, None),
            (3, "dual_task", 0.74, 83.0, 80.5, 8.1, None, None, 21.8),
            (0, "camera_walk", 0.90, 86.0, 81.0, 8.4, None, None, None),
        ]

    created_at = (now - timedelta(days=30)).isoformat()
    conn = get_connection()
    try:
        conn.execute("BEGIN")
        conn.execute("DELETE FROM share_tokens WHERE user_id = ?", (user_id,))
        conn.execute("DELETE FROM assessment_sessions WHERE user_id = ?", (user_id,))
        conn.execute("DELETE FROM consent_logs WHERE user_id = ?", (user_id,))
        conn.execute("DELETE FROM profiles WHERE id = ?", (user_id,))

        conn.execute(
            """
            INSERT INTO profiles (id, full_name, age, height_cm, preferred_lang, role, created_at)
            VALUES (?, ?, ?, ?, 'en', 'senior', ?)
            """,
            (user_id, full_name, age, height_cm, created_at),
        )
        conn.execute(
            """
            INSERT INTO consent_logs (id, user_id, consent_version, accepted, accepted_at)
            VALUES (?, ?, 'dpdp-v1', 1, ?)
            """,
            (f"consent-{user_id}", user_id, created_at),
        )

        earliest_metrics: dict[str, Any] = {}
        for idx, (days_ago, mode, speed, cad, sym, cv, rt, span, dtc) in enumerate(points):
            metrics = {
                "gait_speed_mps": speed,
                "cadence_spm": cad,
                "symmetry_pct": sym,
                "stride_cv_pct": cv,
                "reaction_ms": rt,
                "digit_span_max": span,
                "dual_task_cost_pct": dtc,
            }
            for k, v in metrics.items():
                if v is not None and k not in earliest_metrics:
                    earliest_metrics[k] = v

            score, breakdown = _score_session_dict(metrics, baseline=earliest_metrics)
            ts = (now - timedelta(days=days_ago)).isoformat()
            conn.execute(
                """
                INSERT INTO assessment_sessions (
                    id, user_id, mode, gait_speed_mps, cadence_spm, symmetry_pct,
                    stride_cv_pct, reaction_ms, digit_span_max, dual_task_cost_pct,
                    wellness_score, factor_breakdown, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    f"seed-{user_id}-{idx}",
                    user_id,
                    mode,
                    speed,
                    cad,
                    sym,
                    cv,
                    rt,
                    span,
                    dtc,
                    score,
                    json.dumps(breakdown),
                    ts,
                ),
            )

        conn.commit()
        row = conn.execute("SELECT * FROM profiles WHERE id = ?", (user_id,)).fetchone()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()

    return ProfileResponse(**dict(row))


# ---------------------------------------------------------------------------
# Zero-PII Multilingual Caregiver Summary (Gemini optional + rules fallback)
# ---------------------------------------------------------------------------


class InsightsSummaryRequest(BaseModel):
    wellness_score: int = Field(..., ge=0, le=100)
    tier: str
    top_factors: list[str] = Field(default_factory=list)
    latest_metrics: dict[str, float | int | None] = Field(default_factory=dict)
    baseline_metrics: dict[str, float | int | None] = Field(default_factory=dict)
    lang: Literal["en", "hi", "mr"] = "en"


class InsightsSummaryResponse(BaseModel):
    bullets: list[str]
    source: Literal["gemini", "on-device-rules"]
    pii_sent: bool = False


def _deterministic_summary_bullets(req: InsightsSummaryRequest) -> list[str]:
    score = req.wellness_score
    speed_now = req.latest_metrics.get("gait_speed_mps")
    speed_base = req.baseline_metrics.get("gait_speed_mps")
    dtc = req.latest_metrics.get("dual_task_cost_pct")
    rt = req.latest_metrics.get("reaction_ms")

    if req.lang == "hi":
        b1 = (
            f"वर्तमान वेलनेस इंडेक्स {score}/100 ({req.tier}) है। "
            "यह केवल निवारक वेलनेस ट्रेंड है।"
        )
        if isinstance(speed_now, (int, float)) and isinstance(speed_base, (int, float)) and speed_base > 0:
            pct = round(((speed_now - speed_base) / speed_base) * 100)
            b2 = f"सामान्य चाल गति {speed_now:.2f} मी/से है (बेसलाइन की तुलना में {pct:+d}%)।"
        elif isinstance(rt, (int, float)):
            b2 = f"प्रतिक्रिया समय लगभग {round(rt)} मिसे दर्ज किया गया है।"
        else:
            b2 = "नियमित साप्ताहिक चेक-इन से आपका व्यक्तिगत बेसलाइन ट्रेंड और स्पष्ट होगा।"

        if isinstance(dtc, (int, float)) and dtc > 15:
            b3 = f"डुअल-टास्क लागत {dtc:.1f}% है — कृपया शांत गति से अभ्यास जारी रखें और यह सारांश डॉक्टर से साझा करें।"
        else:
            b3 = "सुरक्षित वातावरण में नियमित वॉक और हल्की मानसिक गतिविधियाँ जारी रखें।"
        return [b1, b2, b3]

    if req.lang == "mr":
        b1 = (
            f"सध्याचा वेलनेस इंडेक्स {score}/100 ({req.tier}) आहे. "
            "हा केवळ प्रतिबंधात्मक आरोग्य ट्रेंड आहे."
        )
        if isinstance(speed_now, (int, float)) and isinstance(speed_base, (int, float)) and speed_base > 0:
            pct = round(((speed_now - speed_base) / speed_base) * 100)
            b2 = f"चाल वेग {speed_now:.2f} मी/से आहे (बेसलाइनच्या तुलनेत {pct:+d}%)."
        elif isinstance(rt, (int, float)):
            b2 = f"प्रतिसाद वेळ सुमारे {round(rt)} मिसे नोंदवली गेली आहे."
        else:
            b2 = "नियमित साप्ताहिक तपासणीमुळे वैयक्तिक बेसलाइन ट्रेंड अधिक स्पष्ट होतो."

        if isinstance(dtc, (int, float)) and dtc > 15:
            b3 = f"डुअल-टास्क भार {dtc:.1f}% आहे — सुरक्षित सराव सुरू ठेवा आणि हा सारांश डॉक्टरांशी शेअर करा."
        else:
            b3 = "सुरक्षित जागी नियमित चालणे आणि सोपे स्मरणशक्ती खेळ सुरू ठेवा."
        return [b1, b2, b3]

    # Default English
    b1 = (
        f"Current Mobility & Cognitive Wellness Index is {score}/100 ({req.tier}). "
        "This tracks a personal preventive trend over time."
    )
    if isinstance(speed_now, (int, float)) and isinstance(speed_base, (int, float)) and speed_base > 0:
        pct = round(((speed_now - speed_base) / speed_base) * 100)
        b2 = f"Latest gait speed is {speed_now:.2f} m/s ({pct:+d}% compared with earliest baseline)."
    elif isinstance(rt, (int, float)):
        b2 = f"Latest median reaction time is {round(rt)} ms."
    else:
        b2 = "Keep taking short weekly check-ins to strengthen your personal baseline trend."

    if isinstance(dtc, (int, float)) and dtc > 15:
        b3 = f"Dual-task cost is {dtc:.1f}% — consider reviewing this trend summary with your doctor at your next visit."
    else:
        b3 = "Continue calm daily walking and light cognitive check-ins; share this summary with your doctor anytime."
    return [b1, b2, b3]


def _try_gemini_summary(req: InsightsSummaryRequest) -> list[str] | None:
    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key:
        return None

    lang_name = {"en": "English", "hi": "Hindi (Devanagari)", "mr": "Marathi (Devanagari)"}[
        req.lang
    ]
    prompt = (
        f"You are writing a calm, warm caregiver wellness summary in {lang_name}. "
        "Strict rule: NEVER make medical diagnoses or predictions (never use words like "
        "dementia, diagnosed, diagnosis, fall predictor). Return ONLY a JSON array of "
        "exactly 3 short plain-text bullet sentences based solely on these anonymized "
        f"numbers: score={req.wellness_score}/100, tier={req.tier}, "
        f"top_factors={req.top_factors}, latest={req.latest_metrics}, "
        f"baseline={req.baseline_metrics}."
    )
    url = (
        "https://generativelanguage.googleapis.com/v1beta/models/"
        f"gemini-2.5-flash:generateContent?key={api_key}"
    )
    body = json.dumps(
        {
            "contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {"temperature": 0.3, "maxOutputTokens": 280},
        }
    ).encode("utf-8")

    try:
        http_req = urllib.request.Request(
            url,
            data=body,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(http_req, timeout=8) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
        text = payload["candidates"][0]["content"]["parts"][0]["text"].strip()
        # Strip optional markdown code fences
        if text.startswith("```"):
            lines = [ln for ln in text.splitlines() if not ln.startswith("```")]
            text = "\n".join(lines).strip()
        parsed = json.loads(text)
        if isinstance(parsed, list) and len(parsed) >= 3:
            return [str(x).strip() for x in parsed[:3]]
    except (urllib.error.URLError, KeyError, IndexError, ValueError, TimeoutError):
        return None
    return None


@app.post("/api/insights/summary", response_model=InsightsSummaryResponse)
def generate_insights_summary(req: InsightsSummaryRequest) -> InsightsSummaryResponse:
    gemini_bullets = _try_gemini_summary(req)
    if gemini_bullets:
        return InsightsSummaryResponse(
            bullets=gemini_bullets,
            source="gemini",
            pii_sent=False,
        )
    return InsightsSummaryResponse(
        bullets=_deterministic_summary_bullets(req),
        source="on-device-rules",
        pii_sent=False,
    )


# ---------------------------------------------------------------------------
# Static Flutter Web PWA Serving (same-origin production mode)
# ---------------------------------------------------------------------------

_WEB_BUILD_DIR = Path(__file__).resolve().parent.parent / "build" / "web"
if _WEB_BUILD_DIR.is_dir():
    app.mount("/", StaticFiles(directory=str(_WEB_BUILD_DIR), html=True), name="web")
