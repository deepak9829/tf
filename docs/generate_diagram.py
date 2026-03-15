"""
AWS Three-Tier Infrastructure Diagram
Uses matplotlib for precise layout with official AWS service icons.
Run: python3 docs/generate_diagram.py
Output: docs/architecture.png
"""

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch
import matplotlib.image as mpimg
import matplotlib.patheffects as pe
import numpy as np

ICONS  = "/Users/bot/Library/Python/3.9/lib/python/site-packages/resources"
AWS    = f"{ICONS}/aws"
ONPREM = f"{ICONS}/onprem"

# ── Canvas ─────────────────────────────────────────────────────────────────────
fig, ax = plt.subplots(figsize=(14, 20))
ax.set_xlim(0, 14)
ax.set_ylim(0, 20)
ax.axis("off")
ax.set_facecolor("white")
fig.patch.set_facecolor("white")

# ── Colors ─────────────────────────────────────────────────────────────────────
C_DARK   = "#232F3E"
C_GRAY   = "#7D8998"
C_ORANGE = "#E8831A"
C_GREEN  = "#3F8624"
C_RED    = "#DD344C"
C_PURPLE = "#8C4FFF"
C_BLUE   = "#1A9EDB"
C_VPC    = "#AAB7B8"
C_MGMT   = "#546E7A"


def rounded_box(ax, x, y, w, h, label="", color="#AAB7B8", bg="#FAFAFA",
                fontsize=9, alpha=0.18, lw=1.5, style="round,pad=0.02"):
    """Draw a rounded rectangle with an optional title label."""
    rect = FancyBboxPatch((x, y), w, h,
                          boxstyle=style,
                          linewidth=lw, edgecolor=color,
                          facecolor=bg, alpha=1.0, zorder=1)
    ax.add_patch(rect)
    if label:
        ax.text(x + w / 2, y + h - 0.05, label,
                ha="center", va="top", fontsize=fontsize,
                color=color, fontweight="bold",
                fontfamily="DejaVu Sans", zorder=5)


def place_icon(ax, icon_path, cx, cy, size=0.7, label="", label_below=True,
               fontsize=7.5):
    """Place an AWS icon PNG centred at (cx, cy), with an optional label."""
    try:
        img = mpimg.imread(icon_path)
        half = size / 2
        ax.imshow(img, extent=[cx - half, cx + half, cy - half, cy + half],
                  aspect="auto", zorder=10)
    except Exception:
        # Fallback: coloured circle if icon missing
        circ = plt.Circle((cx, cy), size / 2, color="#CCCCCC", zorder=10)
        ax.add_patch(circ)
    if label:
        dy = -size / 2 - 0.05 if label_below else size / 2 + 0.08
        va = "top" if label_below else "bottom"
        ax.text(cx, cy + dy, label,
                ha="center", va=va, fontsize=fontsize,
                fontfamily="DejaVu Sans", zorder=11,
                multialignment="center")


def arrow(ax, x0, y0, x1, y1, label="", color=C_DARK, lw=1.8,
          style="->", dashed=False):
    """Draw an arrow with an optional midpoint label."""
    ls = (0, (4, 3)) if dashed else "solid"
    ax.annotate("",
                xy=(x1, y1), xytext=(x0, y0),
                arrowprops=dict(arrowstyle=style, color=color,
                                lw=lw, linestyle=ls,
                                connectionstyle="arc3,rad=0"),
                zorder=8)
    if label:
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        ax.text(mx + 0.08, my, label, fontsize=6.5, color=color,
                va="center", zorder=12, fontfamily="DejaVu Sans")


# ════════════════════════════════════════════════════════════════════════════════
# LAYOUT  (y axis: 0=bottom, 20=top — diagram flows top→bottom)
# ════════════════════════════════════════════════════════════════════════════════

# ── Row 0: Users  y=18.4 ──────────────────────────────────────────────────────
place_icon(ax, f"{ONPREM}/client/users.png",
           cx=7.0, cy=19.2, size=0.7, label="Users")

# ── Row 1: DNS + TLS  y=17.0–18.2 ─────────────────────────────────────────────
rounded_box(ax, 4.3, 16.9, 5.4, 1.2,
            label="DNS + TLS",
            color=C_PURPLE, bg="#F5F3FF", fontsize=8.5,
            style="round,pad=0.05")
place_icon(ax, f"{AWS}/network/route-53.png",
           cx=5.8, cy=17.45, size=0.65,
           label="Route 53\nweb-app.ENV.caylent.dev", fontsize=7)
place_icon(ax, f"{AWS}/security/certificate-manager.png",
           cx=8.2, cy=17.45, size=0.65,
           label="ACM\nTLS Termination", fontsize=7)

# ── VPC box  y=2.5–16.6 ────────────────────────────────────────────────────────
rounded_box(ax, 1.5, 2.5, 11.0, 14.1,
            label="VPC  10.0.0.0/16",
            color=C_VPC, bg="#FAFAFA", fontsize=9.5,
            style="round,pad=0.05")

# Internet Gateway
place_icon(ax, f"{AWS}/network/internet-gateway.png",
           cx=7.0, cy=15.95, size=0.65, label="Internet Gateway")

# ── Public Subnets box  y=13.5–15.1 ───────────────────────────────────────────
rounded_box(ax, 2.2, 13.4, 9.6, 1.65,
            label="Public Subnets /26  ·  AZ-a | AZ-b | AZ-c",
            color=C_BLUE, bg="#EBF5FB", fontsize=8,
            style="round,pad=0.04")
place_icon(ax, f"{AWS}/network/elb-application-load-balancer.png",
           cx=5.3, cy=14.05, size=0.62,
           label="Web ALB\nInternet-facing · HTTPS:443", fontsize=7)
place_icon(ax, f"{AWS}/network/nat-gateway.png",
           cx=9.2, cy=14.05, size=0.62,
           label="NAT Gateway\n1 per AZ (prod)", fontsize=7)

# ── Private App Subnets box  y=9.9–12.8 ───────────────────────────────────────
rounded_box(ax, 2.2, 9.8, 9.6, 3.1,
            label="Private App Subnets /24  ·  AZ-a | AZ-b | AZ-c",
            color=C_ORANGE, bg="#FEF9E7", fontsize=8,
            style="round,pad=0.04")
place_icon(ax, f"{AWS}/compute/ec2-auto-scaling.png",
           cx=4.4, cy=11.25, size=0.62,
           label="Web ASG\nnginx · EC2 t3.*", fontsize=7)
place_icon(ax, f"{AWS}/network/elb-application-load-balancer.png",
           cx=7.0, cy=11.25, size=0.62,
           label="App ALB\nInternal · HTTP:8000", fontsize=7)
place_icon(ax, f"{AWS}/compute/ec2-auto-scaling.png",
           cx=9.6, cy=11.25, size=0.62,
           label="App ASG\nFlask · EC2 t3.*", fontsize=7)

# ── Private DB Subnets box  y=6.5–9.1 ─────────────────────────────────────────
rounded_box(ax, 2.2, 6.4, 9.6, 2.8,
            label="Private DB Subnets /24  ·  AZ-a | AZ-b | AZ-c",
            color=C_GREEN, bg="#EAFAF1", fontsize=8,
            style="round,pad=0.04")
place_icon(ax, f"{AWS}/database/rds.png",
           cx=7.0, cy=7.8, size=0.65,
           label="RDS PostgreSQL\ndb.t3.*  ·  Multi-AZ (prod)", fontsize=7)

# ── AWS Managed Services box  y=0.4–5.8 ───────────────────────────────────────
rounded_box(ax, 1.0, 0.3, 12.0, 5.6,
            label="AWS Managed Services",
            color=C_MGMT, bg="#F8F9FA", fontsize=9,
            style="round,pad=0.05")
place_icon(ax, f"{AWS}/security/secrets-manager.png",
           cx=3.0, cy=3.1, size=0.65,
           label="Secrets Manager\nRDS credentials", fontsize=7)
place_icon(ax, f"{AWS}/management/systems-manager.png",
           cx=5.7, cy=3.1, size=0.65,
           label="SSM\nSession Manager", fontsize=7)
place_icon(ax, f"{AWS}/storage/simple-storage-service-s3.png",
           cx=8.3, cy=3.1, size=0.65,
           label="S3\nALB Logs + TF State", fontsize=7)
place_icon(ax, f"{AWS}/security/identity-and-access-management-iam.png",
           cx=11.0, cy=3.1, size=0.65,
           label="IAM Role\nEC2 Instance Profile", fontsize=7)

# ════════════════════════════════════════════════════════════════════════════════
# ARROWS
# ════════════════════════════════════════════════════════════════════════════════

# Users → Route 53
arrow(ax, 7.0, 18.86, 7.0, 18.18, label="HTTPS", color=C_DARK, lw=2.0)

# Route 53 → Internet Gateway  (via invisible vertical: r53 bottom → IGW top)
arrow(ax, 5.8, 17.1, 7.0, 16.3, label="A record → ALB", color=C_DARK, lw=2.0)

# ACM → Web ALB (dashed purple)
arrow(ax, 8.2, 17.1, 5.3, 14.7, label="cert", color=C_PURPLE,
      lw=1.2, dashed=True)

# Internet Gateway → Web ALB
arrow(ax, 7.0, 15.62, 5.3, 14.67, color=C_DARK, lw=2.0)

# Web ALB → Web ASG
arrow(ax, 5.3, 13.4, 4.4, 11.87, label="HTTP:80", color=C_DARK, lw=2.0)

# Web ASG → App ALB
arrow(ax, 4.4, 10.62, 7.0, 11.87, label="HTTP:8000", color=C_DARK, lw=2.0)

# App ALB → App ASG
arrow(ax, 7.0, 10.62, 9.6, 11.87, label="HTTP:8000", color=C_DARK, lw=2.0)

# App ASG → RDS
arrow(ax, 9.6, 10.62, 7.0, 8.48, label="TCP:5432", color=C_DARK, lw=2.0)

# ── Outbound / NAT ─────────────────────────────────────────────────────────────
# Web ASG → NAT
arrow(ax, 4.4, 11.87, 9.2, 14.67, label="outbound",
      color=C_GRAY, lw=1.1, dashed=True)
# App ASG → NAT
arrow(ax, 9.6, 11.87, 9.2, 13.4, label="outbound",
      color=C_GRAY, lw=1.1, dashed=True)
# NAT → Internet Gateway
arrow(ax, 9.2, 15.1, 7.0, 15.62, color=C_GRAY, lw=1.1, dashed=True)

# ── Managed service connections ────────────────────────────────────────────────
# App ASG → Secrets Manager
arrow(ax, 9.6, 10.62, 3.0, 3.75, label="get-secret-value",
      color=C_ORANGE, lw=1.1, dashed=True)

# Web ALB → S3 (access logs)
arrow(ax, 5.3, 13.4, 8.3, 3.75, label="access logs",
      color=C_GREEN, lw=1.1, dashed=True)

# App ALB → S3 (access logs)
arrow(ax, 7.0, 10.62, 8.3, 3.75,
      color=C_GREEN, lw=1.1, dashed=True)

# Web ASG → SSM
arrow(ax, 4.4, 10.62, 5.7, 3.75, label="ssm agent",
      color=C_GREEN, lw=1.1, dashed=True)

# App ASG → SSM
arrow(ax, 9.6, 10.62, 5.7, 3.75,
      color=C_GREEN, lw=1.1, dashed=True)

# Web ASG → IAM
arrow(ax, 4.4, 10.62, 11.0, 3.75, label="instance profile",
      color=C_RED, lw=1.1, dashed=True)

# App ASG → IAM
arrow(ax, 9.6, 10.62, 11.0, 3.75,
      color=C_RED, lw=1.1, dashed=True)

# ── Legend ─────────────────────────────────────────────────────────────────────
legend_items = [
    mpatches.Patch(color=C_DARK,   label="Primary traffic path"),
    mpatches.Patch(color=C_GRAY,   label="Outbound / NAT"),
    mpatches.Patch(color=C_ORANGE, label="Secrets Manager access"),
    mpatches.Patch(color=C_GREEN,  label="SSM / Access logs"),
    mpatches.Patch(color=C_RED,    label="IAM instance profile"),
    mpatches.Patch(color=C_PURPLE, label="ACM certificate"),
]
ax.legend(handles=legend_items, loc="lower right", fontsize=7,
          framealpha=0.85, edgecolor="#CCCCCC",
          bbox_to_anchor=(0.99, 0.01))

plt.tight_layout(pad=0)
plt.savefig("docs/architecture.png", dpi=150, bbox_inches="tight",
            facecolor="white", edgecolor="none")
plt.close()
print("Diagram saved to docs/architecture.png")
