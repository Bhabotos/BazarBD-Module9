#!/bin/bash
# ValidateService: fail the deployment unless the new revision is healthy.
# CodeDeploy only re-registers the instance with the ALB after this passes.
set -euo pipefail

for i in $(seq 1 30); do
    if curl -fsS --max-time 5 http://127.0.0.1:3000/api/health | grep -q '"database":"connected"'; then
        echo "Health OK: $(curl -fsS --max-time 5 http://127.0.0.1:3000/api/version)"
        exit 0
    fi
    echo "Not healthy yet ($i/30)"
    sleep 3
done
echo "ERROR: ValidateService failed"
journalctl -u bazarbd-backend -n 30 --no-pager || true
exit 1
