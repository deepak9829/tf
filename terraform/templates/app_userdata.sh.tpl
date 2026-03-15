#!/bin/bash
# App Tier Bootstrap — Flask + psycopg2 + RDS PostgreSQL
set -euo pipefail
exec > >(tee /var/log/user-data.log) 2>&1

dnf update -y
dnf install -y python3

# venv avoids PEP 668 errors on AL2023 (Python 3.11+)
python3 -m venv /opt/venv
/opt/venv/bin/pip install --quiet flask psycopg2-binary gunicorn

# ── Fetch DB credentials from Secrets Manager ─────────────────────────────────
SECRET_JSON=$(aws secretsmanager get-secret-value \
  --secret-id "${secret_arn}" \
  --region "${aws_region}" \
  --query SecretString \
  --output text)

DB_USER_VAL=$(python3 -c "import sys,json; print(json.loads(sys.argv[1])['username'])" "$SECRET_JSON")
DB_PASS_VAL=$(python3 -c "import sys,json; print(json.loads(sys.argv[1])['password'])" "$SECRET_JSON")

printf 'DB_HOST=%s\nDB_PORT=%s\nDB_NAME=%s\nDB_USER=%s\nDB_PASS=%s\n' \
  "${db_host}" "${db_port}" "${db_name}" "$DB_USER_VAL" "$DB_PASS_VAL" > /etc/app.env
chmod 600 /etc/app.env

# ── Write Flask application ────────────────────────────────────────────────────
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
    """Shallow ALB health check — intentionally does not test DB to avoid 502 storms on RDS outage."""
    return jsonify({"status": "healthy"}), 200


@app.route("/health/db")
def health_db():
    """Deep DB connectivity check — not used by the ALB."""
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
    """Writes a request row to PostgreSQL, returns stats. Demonstrates Web → App → RDS."""
    init_db()  # idempotent; retries if startup init_db() failed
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
# Best-effort schema init at startup; handle() retries on each request until DB is reachable.
try:
    init_db()
except Exception as exc:
    logging.warning("init_db at startup failed (will retry on first request): %s", exc)

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000, debug=False)
APPPY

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
systemctl start app || true  # guard against fast-crash under set -e
