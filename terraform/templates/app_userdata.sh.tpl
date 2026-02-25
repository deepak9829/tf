#!/bin/bash
# App Tier Bootstrap — Flask + psycopg2 writing to RDS PostgreSQL
# ⚠️  DB credentials are embedded for demo purposes.
#     In production, retrieve them from AWS Secrets Manager at runtime.
set -euo pipefail
exec > >(tee /var/log/user-data.log) 2>&1

dnf update -y
# python3 is sufficient — psycopg2-binary is a pre-compiled wheel that bundles
# libpq internally, so no gcc/libpq-devel needed. venv ships its own pip.
dnf install -y python3

# Use a virtualenv to avoid PEP 668 "externally-managed-environment" errors
# that newer AL2023 AMIs (Python 3.11+) raise for bare pip3 installs.
python3 -m venv /opt/venv
/opt/venv/bin/pip install --quiet flask psycopg2-binary gunicorn

# ── Write DB connection config ─────────────────────────────────────────────────
# ${db_host}, ${db_port}, ${db_name}, ${db_user}, ${db_pass} are substituted
# by Terraform templatefile() at plan/apply time — before this script runs.
cat > /etc/app.env << 'APPENV'
DB_HOST=${db_host}
DB_PORT=${db_port}
DB_NAME=${db_name}
DB_USER=${db_user}
DB_PASS=${db_pass}
APPENV
chmod 600 /etc/app.env

# ── Write Flask application ────────────────────────────────────────────────────
# Single-quoted heredoc: shell does NOT expand variables inside.
# Python f-strings use {var} (no $), so templatefile() ignores them. ✓
cat > /opt/app.py << 'APPPY'
import socket
import logging
from flask import Flask, jsonify, request
import psycopg2

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
app = Flask(__name__)


# ── Config ────────────────────────────────────────────────────────────────────
def load_cfg():
    cfg = {}
    with open("/etc/app.env") as fh:
        for line in fh:
            line = line.strip()
            if "=" in line and not line.startswith("#"):
                k, v = line.split("=", 1)
                cfg[k.strip()] = v.strip()
    return cfg


def get_conn():
    c = load_cfg()
    return psycopg2.connect(
        host=c["DB_HOST"],
        port=int(c["DB_PORT"]),
        dbname=c["DB_NAME"],
        user=c["DB_USER"],
        password=c["DB_PASS"],
        sslmode="require",
        connect_timeout=5,
    )


# ── Schema init (idempotent) ──────────────────────────────────────────────────
def init_db():
    conn = get_conn()
    cur = conn.cursor()
    cur.execute("""
        CREATE TABLE IF NOT EXISTS requests (
            id          SERIAL PRIMARY KEY,
            instance_id TEXT        NOT NULL,
            path        TEXT        NOT NULL,
            client_ip   TEXT,
            created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
        )
    """)
    conn.commit()
    cur.close()
    conn.close()
    logging.info("Schema ready")


# ── Routes ────────────────────────────────────────────────────────────────────
@app.route("/health")
def health():
    """
    Shallow ALB health check — confirms the gunicorn process is alive.
    Does NOT test DB connectivity so that a transient RDS outage (reboot,
    maintenance, modification) does not mark ALL instances unhealthy at once
    and trigger a 502 storm. Use /health/db for deep DB liveness probing.
    """
    return jsonify({"status": "healthy"}), 200


@app.route("/health/db")
def health_db():
    """
    Deep health check — validates live DB connectivity.
    Not used by the ALB; call manually to confirm end-to-end DB access.
    """
    try:
        conn = get_conn()
        cur = conn.cursor()
        cur.execute("SELECT 1")
        cur.close()
        conn.close()
        return jsonify({"status": "healthy", "db": "connected"}), 200
    except Exception as exc:
        logging.error("DB health check failed: %s", exc)
        return jsonify({"status": "unhealthy", "db": str(exc)}), 500


@app.route("/", defaults={"path": ""})
@app.route("/<path:path>")
def handle(path):
    """
    Writes a row to PostgreSQL for every request, then returns stats.
    Demonstrates end-to-end: Web → App → RDS.
    """
    init_db()  # idempotent; retries schema creation if startup init_db() failed
    instance_id = socket.getfqdn()
    client_ip   = request.headers.get("X-Real-IP", request.remote_addr)
    req_path    = f"/{path}"

    conn = get_conn()
    cur  = conn.cursor()
    cur.execute(
        "INSERT INTO requests (instance_id, path, client_ip) VALUES (%s, %s, %s) RETURNING id",
        (instance_id, req_path, client_ip),
    )
    row_id = cur.fetchone()[0]
    cur.execute("SELECT COUNT(*) FROM requests")
    total = cur.fetchone()[0]
    conn.commit()
    cur.close()
    conn.close()

    logging.info("Inserted row %s (total=%s) from %s", row_id, total, client_ip)
    return jsonify({
        "status":        "ok",
        "instance":      instance_id,
        "path":          req_path,
        "row_id":        row_id,
        "total_written": total,
        "message":       "Written to PostgreSQL successfully",
    })


# ── Entry-point ────────────────────────────────────────────────────────────────
# init_db() is attempted at worker startup; wrapped in try/except so a
# temporary DB outage does NOT crash gunicorn. handle() calls init_db() on
# every request (idempotent CREATE TABLE IF NOT EXISTS) to ensure the schema
# exists once the DB is reachable.
try:
    init_db()
except Exception as exc:
    logging.warning("init_db at startup failed (will retry on first request): %s", exc)

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000, debug=False)
APPPY

# ── Wrapper script (keeps gunicorn flags readable) ────────────────────────────
cat > /opt/start_app.sh << 'STARTSH'
#!/bin/bash
exec /opt/venv/bin/gunicorn \
    --bind 0.0.0.0:8000 \
    --workers 2 \
    --timeout 60 \
    --log-level info \
    app:app
STARTSH
chmod +x /opt/start_app.sh

# ── Systemd service ───────────────────────────────────────────────────────────
cat > /etc/systemd/system/app.service << 'SVC'
[Unit]
Description=Three-Tier App (Flask + PostgreSQL)
After=network.target

[Service]
WorkingDirectory=/opt
ExecStart=/opt/start_app.sh
Restart=on-failure
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
SVC

systemctl daemon-reload
systemctl enable app
# || true: systemd Type=simple returns immediately after fork, but guard anyway
# so a fast-crash gunicorn doesn't exit the user-data script under set -e.
systemctl start app || true
