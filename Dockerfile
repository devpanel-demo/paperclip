ARG BASE_IMAGE=devpanel/nodejs:26-base
FROM ${BASE_IMAGE}

# Pin the main app and primary CLI packages so each SemVer release is reproducible.
ARG PAPERCLIP_VERSION=2026.1221.0
ARG OPENCODE_VERSION=1.19.6
ARG CLAUDE_CODE_VERSION=2.1.358
ARG CODEX_VERSION=0.180.0
ARG GEMINI_CLI_VERSION=0.74.1
ARG GROK_CLI_VERSION=1.0.116

# Debian Bookworm, Node 26.15.1, user www (UID/GID 1000) with passwordless sudo,
# code-server on 8080, and default PORT=3000 come from the base image.
# Tailscale is intentionally not installed in this image.

# AI API keys — pass at runtime, never bake values into the image
ENV ANTHROPIC_API_KEY=""
ENV OPENAI_API_KEY=""
ENV GEMINI_API_KEY=""
ENV XAI_API_KEY=""
ENV LANGCHAIN_API_KEY=""

USER root

# Install AI SDKs globally
RUN npm install -g \
    @anthropic-ai/sdk \
    openai \
    @openai/codex@${CODEX_VERSION} \
    @google/genai \
    @ai-sdk/xai \
    ai \
    langchain

# OpenCode CLI (binary: opencode)
RUN npm install -g --allow-scripts=opencode-ai opencode-ai@${OPENCODE_VERSION} \
    && opencode --version

# AI coding CLIs: Gemini CLI, Claude Code, Grok CLI
RUN npm install -g \
      @google/gemini-cli@${GEMINI_CLI_VERSION} \
      @anthropic-ai/claude-code@${CLAUDE_CODE_VERSION} \
      @xai-official/grok@${GROK_CLI_VERSION} \
      --allow-scripts=@anthropic-ai/claude-code,@xai-official/grok \
    && gemini --version && claude --version && grok --version \
    && rm -rf /root/.grok

# Paperclip's ACP engine should use the newer system Claude Code
# instead of its older bundled binary.
ENV CLAUDE_CODE_EXECUTABLE=/usr/local/bin/claude

# Paperclip (agent orchestration web app) — requires Node >= 24.11
# NOTE: install project-locally. `npm install -g paperclipai` leaves dependencies empty and the server fails to start.
RUN mkdir -p /opt/paperclip && cd /opt/paperclip && npm init -y >/dev/null \
    && echo 'allow-scripts=@embedded-postgres/linux-x64,opencode-ai,ssh2,protobufjs,cpu-features,@paperclipai/server' > .npmrc \
    && npm install paperclipai@${PAPERCLIP_VERSION} \
    && chmod -R a+rX /opt/paperclip \
    && ln -sf /opt/paperclip/node_modules/.bin/paperclipai /usr/local/bin/paperclipai \
    && ln -sf /opt/paperclip/node_modules/.bin/pc /usr/local/bin/pc \
    && paperclipai --version \
    && npm cache clean --force

# Paperclip runtime defaults. The entrypoint starts Paperclip as the
# foreground main process on PORT (runtime value, defaulting to 3000 if unset).
# PAPERCLIP_HOME is left unset so it resolves at runtime from APP_ROOT/WEB_ROOT.
# Do not hard-code EXPOSE; the listening port stays dynamic via PORT.
ENV PAPERCLIP_NO_BROWSER=1
ENV PAPERCLIP_DEPLOYMENT_MODE=authenticated
ENV PAPERCLIP_BIND=lan

# Dedicated PVC mount point, in case a user mounts Paperclip state at /paperclip
RUN mkdir -p /paperclip && chown www:www /paperclip

COPY scripts /scripts
RUN chmod +x /scripts/docker-entrypoint.sh

USER www

#=== Start
CMD ["/bin/bash", "-c", "/scripts/docker-entrypoint.sh"]
