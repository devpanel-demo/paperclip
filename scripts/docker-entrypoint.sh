#!/bin/bash
# Turn on bash's job control
set -m

DATA_ROOT="${APP_ROOT:-${WEB_ROOT:-/var/www/html}}"
export DATA_ROOT
export APP_ROOT="${APP_ROOT:-$DATA_ROOT}"
export WEB_ROOT="${WEB_ROOT:-$DATA_ROOT}"

# --- LiteLLM default with BYOK precedence ---
# DevPanel injects DP_AI_VIRTUAL_KEY and DP_AI_BASE_URL when isUsingAIKey is enabled.
# Mapping runs only when DP_AI_USE_LITELLM is not disabled and both values are set.
# User-provided provider keys always win. This block only exports process env and
# never writes to PAPERCLIP_HOME, so persisted Paperclip keys and settings stay intact.
dp_ai_use_litellm="${DP_AI_USE_LITELLM:-true}"
dp_ai_use_litellm_lc="$(printf '%s' "$dp_ai_use_litellm" | tr '[:upper:]' '[:lower:]')"
if [[ "$dp_ai_use_litellm_lc" != "false" && "$dp_ai_use_litellm_lc" != "0" && "$dp_ai_use_litellm_lc" != "no" ]] \
  && [[ -n "${DP_AI_VIRTUAL_KEY:-}" && -n "${DP_AI_BASE_URL:-}" ]]; then
  LITELLM_BASE="${DP_AI_BASE_URL}"
  while [[ "$LITELLM_BASE" == */ ]]; do
    LITELLM_BASE="${LITELLM_BASE%/}"
  done

  # Anthropic / Claude Code: never set ANTHROPIC_API_KEY from the virtual key.
  # Setting ANTHROPIC_API_KEY overrides/breaks Paperclip and Claude Code auth.
  if [[ -z "${ANTHROPIC_API_KEY:-}" && -z "${ANTHROPIC_AUTH_TOKEN:-}" && -z "${ANTHROPIC_BASE_URL:-}" ]]; then
    export ANTHROPIC_AUTH_TOKEN="$DP_AI_VIRTUAL_KEY"
    export ANTHROPIC_BASE_URL="$LITELLM_BASE"
  fi

  # OpenAI / Codex (OpenAI-compatible)
  if [[ -z "${OPENAI_API_KEY:-}" && -z "${OPENAI_BASE_URL:-}" ]]; then
    export OPENAI_API_KEY="$DP_AI_VIRTUAL_KEY"
    export OPENAI_BASE_URL="${LITELLM_BASE}/v1"
  fi
fi
unset LITELLM_BASE dp_ai_use_litellm dp_ai_use_litellm_lc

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
