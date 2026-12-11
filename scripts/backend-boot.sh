
# ==================================================
# BazarBD Backend Boot Script (launch template user-data tail)
# Golden AMI already contains Node.js, AWS CLI, CodeDeploy agent and app.
# DB_HOST, AWS_REGION and SSM_PARAMETER are exported by the caller.
# ==================================================
set -Eeuo pipefail
export PATH="/usr/local/bin:$PATH"

LOG_FILE="/var/log/bazarbd-boot.log"
exec > >(tee -a "$LOG_FILE") 2>&1

DB_HOST="${DB_HOST:?Database host missing}"

# IMDS / SSM can lag slightly right after boot
DB_PASSWORD=""
for attempt in $(seq 1 12); do
    DB_PASSWORD="$(aws ssm get-parameter --name "$SSM_PARAMETER" --with-decryption \
        --query 'Parameter.Value' --output text --region "$AWS_REGION" 2>/dev/null || true)"
    [[ -n "$DB_PASSWORD" && "$DB_PASSWORD" != "None" ]] && break
    echo "SSM not ready (attempt ${attempt}/12)"; sleep 5
done
[[ "$DB_PASSWORD" =~ ^[a-fA-F0-9]{64}$ ]] || { echo "ERROR: invalid DB password from SSM"; exit 1; }

install -d -o root -g bazarbd -m 0750 /etc/bazarbd
umask 027
cat > /etc/bazarbd/backend.env <<EOF
PORT=3000
HOST=0.0.0.0
DB_HOST=${DB_HOST}
DB_PORT=3306
DB_USER=todo_user
DB_PASSWORD=${DB_PASSWORD}
DB_NAME=todo_app
SERVE_FRONTEND=false
EOF
chown root:bazarbd /etc/bazarbd/backend.env
chmod 0640 /etc/bazarbd/backend.env
unset DB_PASSWORD

systemctl restart bazarbd-backend
systemctl enable --now codedeploy-agent || true

for attempt in $(seq 1 30); do
    curl -fsS --max-time 5 http://127.0.0.1:3000/api/health && { echo; echo "BOOT COMPLETE"; exit 0; }
    sleep 5
done
echo "ERROR: backend health check failed"
journalctl -u bazarbd-backend -n 30 --no-pager || true
exit 1
