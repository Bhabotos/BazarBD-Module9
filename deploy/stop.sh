#!/bin/bash
# ApplicationStop: runs the PREVIOUS revision's copy of this script.
# The instance is already deregistered from the ALB target group at this point.
set -u
if systemctl list-unit-files bazarbd-backend.service >/dev/null 2>&1; then
    systemctl stop bazarbd-backend || true
fi
exit 0
