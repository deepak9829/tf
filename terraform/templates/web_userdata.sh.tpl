#!/bin/bash
# Web Tier Bootstrap — installs nginx and configures reverse proxy to App ALB
set -euo pipefail
exec > >(tee /var/log/user-data.log) 2>&1

# ── SSM agent — enable before anything else so the instance is reachable ──────
systemctl enable --now amazon-ssm-agent

dnf update -y
dnf install -y nginx

# ── Write nginx reverse-proxy config ──────────────────────────────────────────
# ${app_alb_dns} and ${app_port} are substituted by Terraform templatefile().
# $host / $remote_addr etc. are nginx variables — kept literal by single-quoted
# heredoc so the shell does NOT expand them at boot time.
cat > /etc/nginx/conf.d/app.conf << 'NGINX_CONF'
upstream app_backend {
    server ${app_alb_dns}:${app_port};
    keepalive 32;
}

server {
    listen 80 default_server;

    # ALB health check — answered locally, no backend hit
    location = /health {
        return 200 "Web Tier OK\n";
        add_header Content-Type text/plain;
    }

    # All other traffic → App ALB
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
