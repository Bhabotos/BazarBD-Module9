#!/bin/bash
set -Eeuo pipefail

# ==================================================
# BazarBD Golden AMI Bake Script (runs on the builder instance)
# Installs : AWS CLI v2, Node.js 24, CodeDeploy agent, app v1 + deps
# Excludes : /etc/bazarbd/backend.env  (no DB host, no DB password)
# The service is enabled but NOT started; the launch template
# boot script writes the env file from SSM at instance launch.
# ==================================================

APP_DIR="/opt/bazarbd/backend"
AWS_REGION="ap-south-1"
S3_BUCKET="bazarbd-deployment-790076599312-ap-south-1"
S3_KEY="releases/backend-deployment.zip"
LOG_FILE="/var/log/bazarbd-bake.log"

exec > >(tee -a "$LOG_FILE") 2>&1
trap 'rc=$?; echo "BAKE FAILED at line ${LINENO} (exit ${rc})"; exit "$rc"' ERR

[[ "$EUID" -eq 0 ]] || { echo "Run as root"; exit 1; }

echo "== Packages"
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl unzip wget ruby-full

echo "== AWS CLI v2"
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install --update
rm -rf /tmp/aws /tmp/awscliv2.zip
export PATH="/usr/local/bin:$PATH"

echo "== Node.js 24"
curl -fsSL "https://deb.nodesource.com/setup_24.x" -o /tmp/nodesource_setup.sh
bash /tmp/nodesource_setup.sh
DEBIAN_FRONTEND=noninteractive apt-get install -y nodejs
[[ "$(node -p 'process.versions.node.split(".")[0]')" == "24" ]]
rm -f /tmp/nodesource_setup.sh

echo "== CodeDeploy agent"
wget -q "https://aws-codedeploy-${AWS_REGION}.s3.${AWS_REGION}.amazonaws.com/latest/install" -O /tmp/codedeploy-install
chmod +x /tmp/codedeploy-install
/tmp/codedeploy-install auto
rm -f /tmp/codedeploy-install
systemctl enable codedeploy-agent

echo "== Application user and v1 code"
id bazarbd >/dev/null 2>&1 || useradd --system --home /opt/bazarbd --shell /usr/sbin/nologin bazarbd
install -d -o bazarbd -g bazarbd -m 0750 /opt/bazarbd "$APP_DIR"
aws s3 cp "s3://${S3_BUCKET}/${S3_KEY}" /tmp/backend.zip --region "$AWS_REGION"
unzip -oq /tmp/backend.zip -d "$APP_DIR"
rm -f /tmp/backend.zip
cd "$APP_DIR"
npm ci --omit=dev
chown -R bazarbd:bazarbd /opt/bazarbd

echo "== systemd unit (env file is created at boot)"
install -d -o root -g bazarbd -m 0750 /etc/bazarbd
cat > /etc/systemd/system/bazarbd-backend.service <<'EOF'
[Unit]
Description=BazarBD Node.js Backend
Wants=network-online.target
After=network-online.target

[Service]
Type=simple
User=bazarbd
Group=bazarbd
WorkingDirectory=/opt/bazarbd/backend
EnvironmentFile=/etc/bazarbd/backend.env
ExecStart=/usr/bin/node /opt/bazarbd/backend/server.js
Restart=on-failure
RestartSec=5
NoNewPrivileges=true
PrivateTmp=true
UMask=0027

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable bazarbd-backend

echo "== Secret hygiene"
rm -f /etc/bazarbd/backend.env
apt-get clean
rm -rf /var/lib/apt/lists/* /root/.bash_history

node --version
aws --version
systemctl is-enabled codedeploy-agent bazarbd-backend
touch /var/lib/bazarbd-bake-complete
echo "BAKE COMPLETE"
