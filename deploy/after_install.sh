#!/bin/bash
# AfterInstall: install production dependencies for the new revision.
set -euo pipefail
export PATH="/usr/local/bin:/usr/bin:$PATH"
cd /opt/bazarbd/backend
npm ci --omit=dev
chown -R bazarbd:bazarbd /opt/bazarbd
