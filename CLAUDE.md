# CLAUDE.md — DevPanel Paperclip image

## Project purpose

This repo builds and publishes the standalone DevPanel Paperclip Docker image to Docker Hub as `devpanel/paperclip`.

The image extends `devpanel/nodejs:26-base` (Debian Bookworm, Node 26, user `www`, code-server on 8080, default `PORT=3000`).

## Conventions

- Base image: `ARG BASE_IMAGE=devpanel/nodejs:26-base` / `FROM ${BASE_IMAGE}`.
- Do **not** install Tailscale.
- Install OpenCode globally as `opencode-ai@${OPENCODE_VERSION}` (CLI binary `opencode`). Do **not** install OpenClaw.
- Install Paperclip project-locally in `/opt/paperclip`. Do **not** use `npm install -g paperclipai`.
- Pin the main app and primary CLI packages to exact versions via Dockerfile `ARG`s. Do **not** use floating `@latest` tags. Bump those `ARG`s alongside `VERSION` for every new release:
  - `PAPERCLIP_VERSION` → `paperclipai@${PAPERCLIP_VERSION}`
  - `OPENCODE_VERSION` → `opencode-ai@${OPENCODE_VERSION}`
  - `CLAUDE_CODE_VERSION` → `@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}`
  - `CODEX_VERSION` → `@openai/codex@${CODEX_VERSION}`
  - `GEMINI_CLI_VERSION` → `@google/gemini-cli@${GEMINI_CLI_VERSION}`
  - `GROK_CLI_VERSION` → `@xai-official/grok@${GROK_CLI_VERSION}`
- Set `ENV CLAUDE_CODE_EXECUTABLE=/usr/local/bin/claude`.
- Paperclip is the default foreground main process on `$PORT` when `DP_APP_CMD` is unset. The entrypoint uses `PORT` when provided and defaults to `3000` only if `PORT` is unset. `DP_APP_CMD` is an optional override.
- Do **not** hard-code `EXPOSE` in the Dockerfile. The listening port stays dynamic at runtime via `PORT`.
- Leave `PAPERCLIP_HOME` unset in the image. At runtime it defaults to `${APP_ROOT:-${WEB_ROOT}}/.paperclip`, falling back to `/var/www/html/.paperclip` only if neither `$APP_ROOT` nor `$WEB_ROOT` is set.
- Keep `PAPERCLIP_DEPLOYMENT_MODE=authenticated` and `PAPERCLIP_BIND=lan`.
- Do not hard-code `/var/www/html` as the application mount; DevPanel may set `$APP_ROOT` or `$WEB_ROOT` to another path.
- Preserve the DevPanel custom package installer hook and the `code-server` block in `scripts/docker-entrypoint.sh`.
- `VERSION` must be SemVer `X.Y.Z`. On `main`, `devpanel/paperclip:v${VERSION}` is immutable; bump `VERSION` before republishing.

## Image tags

- `develop` → `devpanel/paperclip:rc` and `devpanel/paperclip:v${VERSION}-rc.${GITHUB_RUN_NUMBER}` using `devpanel/nodejs:26-base-rc`
- `main` → `devpanel/paperclip:latest` and `devpanel/paperclip:v${VERSION}` using `devpanel/nodejs:26-base`

## AI agent pipeline

1. Label an issue `ai-task`, or comment `@claude` on an issue.
2. `ai-implement.yml` implements the issue on a branch from `main` and opens a PR to `develop` with labels `ai-task` and `ai-review-round-0`.
3. `ai-review.yml` reviews the PR. `REVIEW_DECISION: APPROVE` squash-merges into `develop`. `REVIEW_DECISION: REQUEST_CHANGES` starts the fix loop (max 5 rounds, then `needs-human-review`).
4. After CI passes on `develop`, `ai-promote.yml` opens a `develop` → `main` Release PR labeled `release` for manual merge.

Required secrets: `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN`, `ANTHROPIC_API_KEY`, `PAT_TOKEN`.
