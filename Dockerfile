# Render-ready SearXNG service for the Oracl project.
#
# Builds on the official SearXNG Docker image. The image's default
# entrypoint is kept intact (it starts the SearXNG web server on
# 0.0.0.0:8080), so we do NOT override ENTRYPOINT or CMD.

FROM searxng/searxng:latest

# Production settings (secrets are injected via env vars at runtime).
COPY settings.yml /etc/searxng/settings.yml

# Botdetection/trusted-proxy configuration for Render's reverse proxy.
COPY limiter.toml /etc/searxng/limiter.toml

# SearXNG listens on port 8080 inside the container.
EXPOSE 8080

# Default entrypoint/cmd from the official image runs the server.
# No override: the container starts SearXNG on 0.0.0.0:8080.
