# DevPanel Paperclip

Standalone DevPanel Docker template for [Paperclip](https://paperclip.ing), the AI agent orchestration web app. The image is published to Docker Hub as [`devpanel/paperclip`](https://hub.docker.com/r/devpanel/paperclip).

It extends `devpanel/nodejs:26-base` (Debian Bookworm, Node 26, user `www`, code-server on port 8080) and adds AI SDKs, coding CLIs, and a project-local Paperclip install. Tailscale is not included.

Paperclip starts automatically as the container's main process on `PORT`. If `PORT` is unset, the entrypoint defaults it to `3000`. The Dockerfile does not hard-code `EXPOSE`, so the listening port stays dynamic. You do not need to set `DP_APP_CMD`.

## Image tags

| Branch | Base image | Tags |
| --- | --- | --- |
| `main` | `devpanel/nodejs:26-base` | `devpanel/paperclip:latest`, `devpanel/paperclip:vX.Y.Z` |
| `develop` | `devpanel/nodejs:26-base-rc` | `devpanel/paperclip:rc`, `devpanel/paperclip:vX.Y.Z-rc.<run>` |

Release tags are immutable. If `devpanel/paperclip:vX.Y.Z` already exists, the `main` publish job fails until `VERSION` is bumped.

## Deploy on DevPanel

1. Create an application from this repository, or point DevPanel at the published image `devpanel/paperclip:latest`.
2. Route the application to `$PORT`. Paperclip listens on `PORT` when it is set, and on `3000` when `PORT` is unset.
3. Persist Paperclip state (see [Persistence](#persistence)).
4. Leave `DP_APP_CMD` empty so the entrypoint starts Paperclip. Set `DP_APP_CMD` only when you want to replace that default process.
5. After the first start, claim the instance with the bootstrap CEO invite URL (see [First login](#first-login)).

When `DP_HOSTNAME` is set, the entrypoint fills in:

- `PAPERCLIP_ALLOWED_HOSTNAMES=$DP_HOSTNAME` if that variable is empty
- `PAPERCLIP_PUBLIC_URL=https://$DP_HOSTNAME` if that variable is empty

It then runs:

```bash
paperclipai onboard --yes --no-install-service --bind lan
```

`onboard --yes` writes config on first boot and keeps the server in the foreground. Later restarts reuse the existing config.

### Optional `DP_APP_CMD` override

If `DP_APP_CMD` is set, the entrypoint changes to `$WEB_ROOT` and runs that command instead of Paperclip:

```bash
cd "$WEB_ROOT"
eval "$DP_APP_CMD"
```

Use this only when you need a custom foreground process.

### External PostgreSQL

Leave `DATABASE_URL` unset to use Paperclip's embedded PostgreSQL under `PAPERCLIP_HOME`. For a DevPanel PostgreSQL service, set `DATABASE_URL` from the standard connection variables:

```bash
DATABASE_URL="postgresql://${PGUSER}:${PGPASSWORD}@${PGHOST}:${PGPORT}/${PGDATABASE}"
```

If the password contains reserved URL characters, percent-encode it before interpolating.

## Environment variables

| Variable | Default | Description |
| --- | --- | --- |
| `PORT` | `3000` if unset | Port Paperclip listens on. Set this at runtime; the image does not hard-code `EXPOSE`. |
| `PAPERCLIP_HOME` | `${APP_ROOT:-${WEB_ROOT}}/.paperclip` | Paperclip data directory (config, secrets, embedded DB, workspaces). Resolves at runtime from `$APP_ROOT`, then `$WEB_ROOT`. Falls back to `/var/www/html/.paperclip` only if neither variable is set. |
| `PAPERCLIP_NO_BROWSER` | `1` | Prevents onboarding from trying to open a browser. |
| `PAPERCLIP_DEPLOYMENT_MODE` | `authenticated` | Requires login. First access uses a bootstrap CEO invite. |
| `PAPERCLIP_BIND` | `lan` | Bind Paperclip on all interfaces so DevPanel can route to `$PORT`. |
| `PAPERCLIP_PUBLIC_URL` | `https://$DP_HOSTNAME` when unset | Public URL used for invites and redirects. |
| `PAPERCLIP_ALLOWED_HOSTNAMES` | `$DP_HOSTNAME` when unset | Hostnames Paperclip accepts. |
| `PAPERCLIP_AUTH_PUBLIC_BASE_URL` | unset | Optional auth origin. Set this to the same value as `PAPERCLIP_PUBLIC_URL` if you need a fixed Better Auth base URL. |
| `DATABASE_URL` | unset | External PostgreSQL URL. Unset uses embedded PostgreSQL. |
| `CLAUDE_CODE_EXECUTABLE` | `/usr/local/bin/claude` | Makes Paperclip's ACP engine use the system Claude Code CLI. |
| `ANTHROPIC_API_KEY` | empty | Anthropic API key. |
| `OPENAI_API_KEY` | empty | OpenAI API key. |
| `GEMINI_API_KEY` | empty | Google Gemini API key. |
| `XAI_API_KEY` | empty | xAI API key. |
| `LANGCHAIN_API_KEY` | empty | LangChain API key. |
| `CODES_ENABLE` | `yes` | Start code-server. |
| `CODES_AUTH` | unset | Set `yes` to require code-server authentication. |
| `CODES_PORT` | `8080` | code-server port. |
| `DP_APP_CMD` | unset | Optional override. When set, this command replaces the default Paperclip process. |
| `DP_HOSTNAME` | set by DevPanel | Public hostname for the application. |

Pass API keys at runtime. They are empty placeholders in the image.

## Persistence

Paperclip stores instance config, secrets, workspaces, and the embedded database under `PAPERCLIP_HOME`.

| Path | When to use |
| --- | --- |
| `${APP_ROOT:-${WEB_ROOT}}/.paperclip` | Default. Resolves from `$APP_ROOT`, then `$WEB_ROOT`. Falls back to `/var/www/html/.paperclip` only if neither variable is set. |
| `/paperclip` | Pre-created and owned by `www:www`. Mount a dedicated PVC here and set `PAPERCLIP_HOME=/paperclip`. |

If you use external PostgreSQL, still persist `PAPERCLIP_HOME` so config, secrets, and workspaces survive restarts.

## First login

This image runs Paperclip in `authenticated` mode. The first CEO account is created from a one-time invite URL, not from an open sign-up page.

1. Start the application and wait until Paperclip is listening on `$PORT` (or `3000` if `PORT` is unset).
2. Open a DevPanel terminal in the running container.
3. Generate the invite:

```bash
paperclipai auth bootstrap-ceo --base-url "https://${DP_HOSTNAME}"
```

4. Copy the printed `Invite URL` (`https://<host>/invite/<token>`).
5. Open that URL, create the CEO account, and finish onboarding.

The invite expires after 72 hours. If it is lost or expired, run the same command with `--force` to issue a new one.

Container logs also show Paperclip startup output, including onboarding messages.

## What's installed

- AI SDKs: `@anthropic-ai/sdk`, `openai`, `@google/genai`, `@ai-sdk/xai`, `ai`, `langchain`
- Paperclip: project-local install in `/opt/paperclip`, with `paperclipai` and `pc` on `PATH`

Paperclip is installed in `/opt/paperclip` because a global `npm install -g paperclipai` leaves dependency folders empty and the server fails to start.

### Pinned versions

The main app and primary CLI packages are pinned to exact versions through Dockerfile `ARG`s. Do not use floating `@latest` tags. Bump these pins together with `VERSION` for each new release.

| ARG | Default | Package |
| --- | --- | --- |
| `PAPERCLIP_VERSION` | `2026.1221.0` | `paperclipai` |
| `OPENCODE_VERSION` | `1.19.6` | `opencode-ai` (`opencode`) |
| `CLAUDE_CODE_VERSION` | `2.1.358` | `@anthropic-ai/claude-code` (`claude`) |
| `CODEX_VERSION` | `0.180.0` | `@openai/codex` (`codex`) |
| `GEMINI_CLI_VERSION` | `0.74.1` | `@google/gemini-cli` (`gemini`) |
| `GROK_CLI_VERSION` | `1.0.116` | `@xai-official/grok` (`grok`) |

## Release workflow

Image versions come from the [`VERSION`](VERSION) file and must be SemVer `X.Y.Z`.

1. Land changes on `develop`. CI publishes `devpanel/paperclip:rc` and `devpanel/paperclip:vX.Y.Z-rc.<run>`.
2. Bump `VERSION` when you are ready for a production release (`1.0.0` → `1.0.1`, `1.1.0`, or `2.0.0`). Also bump the pinned package `ARG`s in the Dockerfile when those tools change.
3. Merge to `main`. CI publishes `devpanel/paperclip:latest` and `devpanel/paperclip:vX.Y.Z`.
4. If `vX.Y.Z` already exists on Docker Hub, the publish job fails. Bump `VERSION` and publish again.

GitHub Actions needs `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN`.

## CI automation

Required repository secrets:

| Secret | Purpose |
| --- | --- |
| `DOCKERHUB_USERNAME` | Docker Hub login for image publish and README sync |
| `DOCKERHUB_TOKEN` | Docker Hub token for image publish and README sync |
| `ANTHROPIC_API_KEY` | Claude Code Actions for implement, review, and fix jobs |
| `PAT_TOKEN` | Personal access token with `repo` and `workflow` scopes so automation can push branches, open PRs, and update workflow files |

The automated pipeline uses the `develop` branch plus these labels: `ai-task`, `ai-review-round-0` through `ai-review-round-5`, `needs-human-review`, and `release`. Create the `develop` branch and those labels before enabling the AI workflows.

## Local build

```bash
docker build -t devpanel/paperclip:local .
docker run --rm -it \
  -e PORT=3000 \
  -e PAPERCLIP_PUBLIC_URL=http://localhost:3000 \
  -p 3000:3000 -p 8080:8080 \
  -e APP_ROOT=/data \
  -v "$PWD/.paperclip:/data/.paperclip" \
  devpanel/paperclip:local
```
