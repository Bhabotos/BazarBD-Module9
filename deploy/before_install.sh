#!/bin/bash
# BeforeInstall: make sure the target directory and service user exist.
set -euo pipefail
id bazarbd >/dev/null 2>&1 || useradd --system --home /opt/bazarbd --shell /usr/sbin/nologin bazarbd
install -d -o bazarbd -g bazarbd -m 0750 /opt/bazarbd /opt/bazarbd/backend
