#!/bin/bash
# App Tier Bootstrap — Flask + psycopg2 writing to RDS PostgreSQL
# ⚠️  DB credentials are embedded for demo purposes.
#     In production, retrieve them from AWS Secrets Manager at runtime.
set -euo pipefail
exec > >(tee /var/log/user-data.log) 2>&1

# ── SSM agent — enable before anything else so the instance is reachable ──────
# amazon-ssm-agent is pre-installed on AL2023; start it explicitly so it
# registers with SSM even if the rest of this script fails.
systemctl enable --now amazon-ssm-agent

dnf update -y
dnf install -y python3 python3-pip
pip3 install flask psycopg2-binary gunicorn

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
    ALB health check: validates DB connectivity.
    Returns 200 when healthy, 500 when DB is unreachable.
    """
    try:
        conn = get_conn()
        cur = conn.cursor()
        cur.execute("SELECT 1")
        cur.close()
        conn.close()
        return jsonify({"status": "healthy", "db": "connected"}), 200
    except Exception as exc:
        logging.error("Health check failed: %s", exc)
        return jsonify({"status": "unhealthy", "db": str(exc)}), 500


@app.route("/", defaults={"path": ""})
@app.route("/<path:path>")
def handle(path):
    """
    Writes a row to PostgreSQL for every request, then returns stats.
    Demonstrates end-to-end: Web → App → RDS.
    """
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


# ── Entry-point (gunicorn uses --preload so init_db runs once) ────────────────
init_db()

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000, debug=False)
APPPY

# ── Wrapper script (keeps gunicorn flags readable) ────────────────────────────
cat > /opt/start_app.sh << 'STARTSH'
#!/bin/bash
exec /usr/local/bin/gunicorn \
    --bind 0.0.0.0:8000 \
    --workers 2 \
    --timeout 60 \
    --preload \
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
systemctl start app
