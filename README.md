# Oracl Search — SearXNG on Render

Standalone, Docker-based [SearXNG](https://searxng.org/) metasearch service for the
**Oracl** project. Oracl runs on Next.js/Vercel and its Growth Agent talks to this
service over HTTPS through the `SEARXNG_BASE_URL` environment variable.

This directory is a self-contained deployment. **Do not** modify the existing Oracl
application or its Growth Agent — this service is separate.

## What it provides

- `GET /search?q=QUERY&format=json` — JSON search responses for Oracl's Growth Agent
- `GET /search?q=QUERY&format=html` — HTML search UI
- Official `searxng/searxng` Docker image (no custom entrypoint/command override)
- Environment-based secret configuration (no secrets in GitHub)

## Files

| File | Purpose |
|------|---------|
| `Dockerfile` | Builds on `searxng/searxng:latest`, copies `settings.yml` and `limiter.toml`, exposes port 8080 |
| `settings.yml` | Partial SearXNG config merged with defaults (`use_default_settings: true`): instance name, secret from env, bind 0.0.0.0:8080, html+json formats, DOI resolvers |
| `limiter.toml` | Botdetection trusted-proxy configuration for Render's reverse proxy (limiter itself remains disabled; no Valkey required) |
| `.env.example` | Required environment variables (placeholders, no real secrets) |
| `.gitignore` | Excludes secrets, env files, caches, and generated data |
| `docker-compose.yml` | Optional local testing stack |
| `README.md` | This file |

## 1. Local Docker setup

### Prerequisites
- [Docker](https://docs.docker.com/desktop/) installed and running
- Git

### Steps

1. Clone/copy this folder into a new directory (outside your Oracl repo):
   ```bash
   mkdir oracl-searxng && cd oracl-searxng
   # (place the files from this repository here)
   ```

2. Create a local environment file from the example:
   ```bash
   cp .env.example .env
   ```

3. Generate a secure secret and put it in `.env` (see section 2 below), then set it
   either in `.env` or export it before running:
   ```bash
   export SEARXNG_SECRET="$(openssl rand -hex 32)"
   ```

4. Build and run with Compose (recommended for local testing):
   ```bash
   docker compose up --build
   ```
   SearXNG will be available at `http://localhost:8888`.

   Or with plain Docker:
   ```bash
   docker build -t oracl-searxng .
   docker run --rm -p 8888:8080 -e SEARXNG_SECRET="$SEARXNG_SECRET" oracl-searxng
   ```

5. Stop the service:
   ```bash
   docker compose down
   # or Ctrl+C if running with docker run
   ```

### docker-compose.yml (optional local stack)

```yaml
services:
  searxng:
    build: .
    ports:
      - "8888:8080"
    environment:
      - SEARXNG_SECRET=${SEARXNG_SECRET}
    restart: unless-stopped
```

> Compose maps host port `8888` to container port `8080`. Render will use its own
> port configuration (see the Render section below).

## 2. Generate a secure secret

SearXNG requires a strong `SEARXNG_SECRET` for CSRF tokens and session signing.
Generate one with OpenSSL:

```bash
openssl rand -hex 32
```

Example output (do **not** use this value):

```
a1b2c3d4e5f6... (64 hex characters)
```

Paste the output into `.env` as `SEARXNG_SECRET`, and set the same value as the
`SEARXNG_SECRET` environment variable in your Render service.

## 3. Test JSON search responses locally

With the container running (Compose on `localhost:8888`):

```bash
# JSON response (used by Oracl's Growth Agent)
curl -s "http://localhost:8888/search?q=hello+world&format=json" | head -c 2000; echo

# HTML response (browser UI)
curl -s "http://localhost:8888/search?q=hello+world&format=html" | head -c 500; echo
```

A successful JSON response returns an object whose top-level key is `results`
(a list of search results). HTML returns a full page.

## 4. Initialize and push to GitHub

Run these exact commands from inside `oracl-searxng`:

```bash
# 1. Initialize a new Git repository
git init

# 2. Stage the deployment files (secrets and caches are excluded by .gitignore)
git add Dockerfile settings.yml limiter.toml .env.example .gitignore README.md docker-compose.yml

# 3. Commit
git commit -m "Add Render-ready SearXNG deployment for Oracl Search

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"

# 4. Create the repository on GitHub (web UI), then add it as a remote
#    Replace <user> and <repo> with your values.
git remote add origin https://github.com/<user>/oracl-searxng.git

# 5. Push to GitHub
git branch -M master
git push -u origin master
```

> Create the empty repository on GitHub first (do not initialize it with a README,
> since this folder already contains one).

## 5. Render configuration (Docker Web Service)

Create a new **Web Service** on Render and connect the `oracl-searxng` GitHub
repository. Use these values:

| Setting | Value |
|---------|-------|
| Runtime | Docker |
| Region | Choose the region closest to your users |
| Branch | `master` |
| Dockerfile path | `Dockerfile` (root of repo) |
| Port | `8080` (container port Render routes traffic to) |

Render builds the image from the `Dockerfile` and runs the official image's
default entrypoint, which starts SearXNG on `0.0.0.0:8080`. Render forwards
external traffic to that port.

## 6. Environment variables in Render

In the Render dashboard, add these environment variables to the web service:

| Variable | Value | Notes |
|----------|-------|-------|
| `SEARXNG_SECRET` | A 64-hex-character random string | **Required.** Generate with `openssl rand -hex 32`. Overrides the placeholder `server.secret_key` in `settings.yml`. Never hard-code. |
| `SEARXNG_PORT` | `8080` | Optional; container port (also set for the Render service Port setting) |
| `SEARXNG_BIND_ADDRESS` | `0.0.0.0` | Optional; already set in `settings.yml` |
| `SEARXNG_BASE_URL` | `https://oracl-searxng.onrender.com` | Optional; public HTTPS URL for correct outbound links |

> `SEARXNG_INSTANCE_NAME` is **not** read by SearXNG. The display name is set in
> `settings.yml` (`general.instance_name`).

> The `SEARXNG_SECRET` value must match the one you generated locally if you want
> consistency, but Render only needs its own strong value.

## 7. Test the deployed endpoint

Once Render deploys, you get an HTTPS URL such as
`https://oracl-searxng.onrender.com`.

```bash
# JSON response (used by Oracl's Growth Agent)
curl -s "https://oracl-searxng.onrender.com/search?q=hello+world&format=json" | head -c 2000; echo

# HTML response
curl -s "https://oracl-searxng.onrender.com/search?q=hello+world&format=html" | head -c 500; echo
```

A `200 OK` with a JSON body containing `results` confirms the service is reachable
from the public internet (important: `localhost` will **not** work from Vercel,
which is why the Render HTTPS URL is used).

## 8. Configure `SEARXNG_BASE_URL` in your Vercel Oracl project

In the [Vercel dashboard](https://vercel.com/dashboard), go to your Oracl project:

1. **Settings → Environment Variables**
2. Add a new variable:
   - **Name:** `SEARXNG_BASE_URL`
   - **Value:** `https://oracl-searxng.onrender.com` (your actual Render URL, no trailing slash)
   - **Environments:** Production, Preview, Development (as needed)
3. **Redeploy** the Oracl project for the variable to take effect.

Your Growth Agent can then call:
```
GET {SEARXNG_BASE_URL}/search?q=QUERY&format=json
```
which resolves to `https://oracl-searxng.onrender.com/search?q=QUERY&format=json`.

## Security notes

- `SEARXNG_SECRET` is **never** written to `settings.yml`, `.env.example`, or Git.
  It is supplied through the environment at runtime (Render dashboard / `.env` locally).
- The secret is only present in your local `.env` (gitignored) and in Render's
  encrypted environment-variable store.
- HTML and JSON search are both enabled. If you only need JSON for the Growth Agent,
  you may remove `html` from `search.formats` in `settings.yml` to reduce the attack
  surface — but the HTML UI is handy for manual testing.
- SearXNG's CSRF protection remains enabled (driven by `SEARXNG_SECRET`). Do not
  disable it.
- `limiter.toml` trusts loopback, Render's private network ranges, and Cloudflare's
  published edge ranges (Render fronts inbound traffic with Cloudflare) so
  `X-Forwarded-For` is parsed only from trusted proxies. The rate limiter itself
  remains disabled because it requires a Valkey database.

## Sources

- Official SearXNG Docker installation: https://docs.searxng.org/admin/installation-docker.html
- Official image: https://hub.docker.com/r/searxng/searxng/
- SearXNG settings reference: https://docs.searxng.org/admin/settings/settings.html
