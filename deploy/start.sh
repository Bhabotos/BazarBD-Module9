#!/bin/bash
# ApplicationStart: start the service once the boot script has written the env file.
# A brand-new ASG instance runs this hook while its user-data (SSM password fetch)
# may still be in progress, so wait for the env file first.
set -euo pipefail

for i in $(seq 1 60); do
    [[ -s /etc/bazarbd/backend.env ]] && break
    echo "Waiting for /etc/bazarbd/backend.env ($i/60)"
    sleep 3
done
[[ -s /etc/bazarbd/backend.env ]] || { echo "ERROR: env file never appeared"; exit 1; }

systemctl daemon-reload
systemctl restart bazarbd-backend
