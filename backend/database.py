from pathlib import Path
import sqlite3

DB_PATH = Path(__file__).resolve().parent / "gatimitra.db"


def get_connection() -> sqlite3.Connection:
    """Open a connection to the local SQLite database with Row factory enabled."""
    conn = sqlite3.connect(DB_PATH, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL;")
    conn.execute("PRAGMA foreign_keys=ON;")
    return conn


def _migrate_legacy_consent_logs(conn: sqlite3.Connection) -> None:
    """Recreate consent_logs if the Phase 1 prototype schema is detected."""
    rows = conn.execute("PRAGMA table_info(consent_logs)").fetchall()
    if not rows:
        return
    column_names = {row["name"] for row in rows}
    if "user_id" not in column_names or "accepted_at" not in column_names:
        conn.execute("DROP TABLE consent_logs")


def init_db() -> None:
    """Ensure the SQLite database exists and all Phase 2 tables are created."""
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    with get_connection() as conn:
        _migrate_legacy_consent_logs(conn)

        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS profiles (
                id TEXT PRIMARY KEY,
                full_name TEXT NOT NULL,
                age INTEGER NOT NULL,
                height_cm REAL NOT NULL,
                preferred_lang TEXT DEFAULT 'en',
                role TEXT NOT NULL CHECK(role IN ('senior', 'caregiver')),
                created_at TEXT NOT NULL
            )
            """
        )

        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS consent_logs (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                consent_version TEXT NOT NULL,
                accepted INTEGER NOT NULL,
                accepted_at TEXT NOT NULL
            )
            """
        )

        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS assessment_sessions (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                mode TEXT NOT NULL CHECK(mode IN ('camera_walk', 'imu_sway', 'cognitive_only', 'dual_task')),
                gait_speed_mps REAL,
                cadence_spm REAL,
                symmetry_pct REAL,
                stride_cv_pct REAL,
                reaction_ms REAL,
                digit_span_max INTEGER,
                dual_task_cost_pct REAL,
                wellness_score INTEGER,
                factor_breakdown TEXT,
                created_at TEXT NOT NULL
            )
            """
        )

        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS share_tokens (
                token TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                expires_at TEXT NOT NULL
            )
            """
        )

        conn.commit()
