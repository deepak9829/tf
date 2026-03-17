#!/bin/bash
# Web Tier Bootstrap — installs nginx and configures reverse proxy to App ALB
set -euo pipefail
exec > >(tee /var/log/user-data.log) 2>&1

dnf update -y
dnf install -y nginx

# ── Write nginx reverse-proxy config ──────────────────────────────────────────
# Single-quoted heredoc keeps nginx $vars literal; Terraform substitutes template vars.
cat > /etc/nginx/conf.d/app.conf << 'NGINX_CONF'
upstream app_backend {
    server ${app_alb_dns}:${app_port};
    keepalive 32;
}

server {
    listen 80 default_server;

    # Answered locally — no backend hit
    location = /health {
        return 200 "Web Tier OK\n";
        add_header Content-Type text/plain;
    }

    location / {
        proxy_pass          http://app_backend;
        proxy_http_version  1.1;
        proxy_set_header    Host             $host;
        proxy_set_header    X-Real-IP        $remote_addr;
        proxy_set_header    X-Forwarded-For  $proxy_add_x_forwarded_for;
        proxy_set_header    Connection       "";
        proxy_read_timeout  60s;
        proxy_connect_timeout 10s;
    }
}
NGINX_CONF

rm -f /etc/nginx/conf.d/default.conf
nginx -t
systemctl enable --now nginx
