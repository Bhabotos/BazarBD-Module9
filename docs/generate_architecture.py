"""Generates docs/architecture.png for BazarBD Module 9 (matplotlib only)."""
import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "architecture.png")

fig, ax = plt.subplots(figsize=(16, 10.5), dpi=130)
ax.set_xlim(0, 160)
ax.set_ylim(-6, 100)
ax.axis("off")

NAVY, ORANGE, GREEN, BLUE, GREY, PURPLE, PINK = "#232F3E", "#FF9900", "#3F8624", "#147EB4", "#8C8C8C", "#8C4FFF", "#CC2264"


def box(x, y, w, h, label, color, fill="white", lw=1.6, ls="-", fs=8, bold=False):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.25,rounding_size=0.8",
                                fc=fill, ec=color, lw=lw, ls=ls))
    if label:
        ax.text(x + w / 2, y + h / 2, label, ha="center", va="center", fontsize=fs, color=NAVY,
                fontweight="bold" if bold else "normal", linespacing=1.35)


def arrow(x1, y1, x2, y2, label=None, color=NAVY, ls="-", lx=0, ly=0, ha="center"):
    ax.annotate("", xy=(x2, y2), xytext=(x1, y1),
                arrowprops=dict(arrowstyle="-|>", color=color, lw=1.5, ls=ls, shrinkA=0, shrinkB=0))
    if label:
        ax.text((x1 + x2) / 2 + lx, (y1 + y2) / 2 + ly, label, fontsize=7.5, color=color, ha=ha,
                bbox=dict(fc="white", ec="none", pad=1.2, alpha=0.9))


def tier_title(x, y, text, color=BLUE, ha="left"):
    ax.text(x, y, text, fontsize=8, color=color, fontweight="bold", ha=ha)


ax.text(80, 97, "BazarBD - The Eid Sale Night  |  AWS Architecture (ap-south-1)", ha="center",
        fontsize=15, fontweight="bold", color=NAVY)

# Customers
box(3, 76, 16, 9, "Customers\n(Eid sale traffic)", GREY, "#F2F3F3", bold=True)

# VPC
box(24, 4, 100, 87, "", GREEN, "#F7FBF5", lw=2)
ax.text(26, 88, "VPC  10.0.0.0/16", fontsize=10, fontweight="bold", color=GREEN)

# Public tier
box(27, 66, 94, 18, "", BLUE, "#F0F7FB", ls="--")
tier_title(119, 81, "Public subnets  10.0.1.0/24 (1a) | 10.0.2.0/24 (1b)", ha="right")
box(34, 68, 48, 9, "Application Load Balancer  bazarbd-alb\nHTTP :80  ->  Target Group bazarbd-backend-tg  (/api/health)", ORANGE, "#FFF6E5", bold=True, fs=8)
box(88, 68, 14, 9, "NAT Gateway\n+ Elastic IP", ORANGE, "#FFF6E5", fs=7.5)
box(105, 68, 13, 9, "Internet\nGateway", ORANGE, "#FFF6E5", fs=7.5)

# App tier
box(27, 33, 94, 30, "", BLUE, "#F0F7FB", ls="--")
tier_title(119, 60, "Private app subnets  10.0.11.0/24 (1a) | 10.0.12.0/24 (1b)", ha="right")
box(30, 35, 62, 24, "", ORANGE, "#FFFDF8")
ax.text(32, 56, "Auto Scaling Group  BazarBD-Backend-ASG  (min 2 / desired 2 / max 6)", fontsize=7.5, fontweight="bold", color=NAVY)
box(34, 38, 25, 13, "Backend EC2  (AZ 1a)\nNode.js 24  :3000\nCodeDeploy agent", ORANGE, "white", fs=7.5)
box(63, 38, 25, 13, "Backend EC2  (AZ 1b)\nNode.js 24  :3000\nCodeDeploy agent", ORANGE, "white", fs=7.5)
box(95, 38, 23, 18, "Launch Template\n+ Golden AMI v1\n(no secrets baked)\n\nTarget tracking\nCPU 50%", PURPLE, "#F7F2FF", fs=7.5)

# DB tier
box(27, 7, 94, 23, "", BLUE, "#F0F7FB", ls="--")
tier_title(119, 27, "Private DB subnets  10.0.21.0/24 (1a) | 10.0.22.0/24 (1b)", ha="right")
box(34, 10, 38, 13, "Database EC2  (AZ 1a)\nMySQL 8.4 LTS  :3306\nSG: only from Backend SG", ORANGE, "white", fs=7.5)
ax.text(96, 16, "DB subnet 1b reserved\n(no instance)", fontsize=7.5, color=GREY, ha="center", style="italic")

# Right column: CI/CD and regional services
box(128, 78, 28, 9, "GitHub\nBazarBD-Module9 (main)", GREY, "#F2F3F3", bold=True)
box(128, 64, 28, 9, "CodePipeline (planned)\nSource -> Deploy", PURPLE, "#F7F2FF", ls="--", bold=True)
box(128, 49, 28, 10, "CodeDeploy (planned)\nApp + Deployment Group\n(Backend ASG, rolling)", PURPLE, "#F7F2FF", ls="--", fs=7.5)
box(128, 35, 28, 9, "S3  bazarbd-deployment-...\nartifacts / releases", GREEN, "#F4FAF1", fs=7.5)
box(128, 21, 28, 9, "SSM Parameter Store\n/bazarbd/prod/db_password", PINK, "#FFF0F6", fs=7.5)
box(128, 6, 28, 10, "CloudWatch\nASG metrics + CPU alarms", PINK, "#FFF0F6", fs=7.5)

# Flows
arrow(19, 80, 34, 74, "HTTP", lx=-2, ly=2.5)
arrow(46, 68, 46, 59)
arrow(72, 68, 72, 59)
ax.text(59, 62, ":3000", fontsize=7.5, color=NAVY, ha="center")
arrow(46, 38, 46, 23, "MySQL :3306", lx=8, ly=2)
arrow(75, 38, 60, 23)
arrow(95, 36, 128, 26, "read password at boot", color=PINK, ls=":", lx=-2, ly=-2.2)
arrow(142, 78, 142, 73, "source", lx=6, ly=-0.5, color=PURPLE, ls="--")
arrow(142, 64, 142, 59, "deploy stage", lx=8, ly=-0.5, color=PURPLE, ls="--")
arrow(128, 54, 118, 48, "deploy to ASG", lx=-1, ly=3.2, color=PURPLE, ls="--")
arrow(142, 49, 142, 44, "fetch revision", lx=8, ly=-0.5, color=PURPLE, ls="--")
arrow(128, 11, 124, 11, color=PINK)

ax.text(3, -3, "Solid = deployed   |   Dashed purple = CI/CD path, PLANNED (Terraform ready, not applied: CodeDeploy not activated on the account)   |   Dotted pink = DB password read via instance IAM role",
        fontsize=8, color=NAVY)

plt.savefig(OUT, bbox_inches="tight", facecolor="white")
print("wrote", OUT)

