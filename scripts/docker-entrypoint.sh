#!/bin/bash
# Turn on bash's job control
set -m

DATA_ROOT="${APP_ROOT:-${WEB_ROOT:-/var/www/html}}"
export DATA_ROOT
export APP_ROOT="${APP_ROOT:-$DATA_ROOT}"
export WEB_ROOT="${WEB_ROOT:-$DATA_ROOT}"

# --- Custom packages ---
[ -f "${APP_ROOT}/.devpanel/custom_package_installer.sh" ] && /bin/bash "${APP_ROOT}/.devpanel/custom_package_installer.sh" >> /tmp/custom_package_installer.log

# --- code-server ---
if [[ "$CODES_ENABLE" == "yes" ]]; then
if [[ "$CODES_AUTH" == "yes" ]]; then
sudo -u www -E -- code-server --port $CODES_PORT --host 0.0.0.0 $CODES_WORKING_DIR --user-data-dir=$CODES_USER_DATA_DIR &
else
sudo -u www -E -- code-server --auth none --port $CODES_PORT --host 0.0.0.0 $CODES_WORKING_DIR --user-data-dir=$CODES_USER_DATA_DIR &
fi
fi

# --- Optional DP_APP_CMD override ---
if [ -n "$DP_APP_CMD" ]; then
  echo "🚀 Running: $DP_APP_CMD"
  cd "$WEB_ROOT"
  eval "$DP_APP_CMD"
  exit $?
fi

# --- Default: Paperclip as the foreground main process ---
export PAPERCLIP_HOME="${PAPERCLIP_HOME:-$DATA_ROOT/.paperclip}"
mkdir -p "$PAPERCLIP_HOME"

if [[ -z "${PAPERCLIP_ALLOWED_HOSTNAMES:-}" && -n "${DP_HOSTNAME:-}" ]]; then
  export PAPERCLIP_ALLOWED_HOSTNAMES="$DP_HOSTNAME"
fi

if [[ -z "${PAPERCLIP_PUBLIC_URL:-}" && -n "${DP_HOSTNAME:-}" ]]; then
  export PAPERCLIP_PUBLIC_URL="https://${DP_HOSTNAME}"
fi

export PAPERCLIP_NO_BROWSER=1
export PORT="${PORT:-3000}"

echo "🚀 Starting Paperclip on port ${PORT}"
exec paperclipai onboard --yes --no-install-service --bind "${PAPERCLIP_BIND:-lan}"
