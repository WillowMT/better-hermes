# Extend the official Hermes image with tools baked in at build time.
# Runtime installs into /opt/hermes are disabled in published images.
# Override via docker-compose build arg / .env HERMES_VERSION (default: v2026.7.20).
ARG HERMES_VERSION=v2026.7.20
FROM nousresearch/hermes-agent:${HERMES_VERSION}

# Fail fast if the base image is missing Telegram deps (common cause of silent gateway failures).
RUN /opt/hermes/.venv/bin/python -c "import telegram; print('python-telegram-bot', telegram.__version__)"

USER root

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        nano \
        curl \
        ca-certificates \
        gnupg \
        zip \
        unzip \
        postgresql-client \
    && rm -rf /var/lib/apt/lists/* \
    && pg_dumpall --version

# GitHub CLI — `gh` for repos, PRs, issues, and Actions
RUN mkdir -p -m 755 /etc/apt/keyrings \
    && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
    && chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends gh \
    && rm -rf /var/lib/apt/lists/*

# Bitwarden Secrets Manager CLI — `bws` (auth via BWS_ACCESS_TOKEN at runtime)
# Official installer may land in ~/.local/bin when sudo is unavailable; normalize to PATH.
RUN curl -fsSL https://bws.bitwarden.com/install | sh \
    && if [ ! -x /usr/local/bin/bws ] && [ -x "${HOME}/.local/bin/bws" ]; then \
         install -m 755 "${HOME}/.local/bin/bws" /usr/local/bin/bws; \
       fi \
    && command -v bws >/dev/null \
    && bws --version

# Notion CLI — manage Notion from the terminal (`ntn`)
RUN curl -fsSL https://ntn.dev | bash \
    && command -v ntn >/dev/null \
    && ntn --version

# 21st CLI — components, themes, and design tooling (`21st`)
# Installed under /usr/local so it is on PATH for every user and shell.
ARG TWENTYFIRST_CLI_VERSION=2.0.8
RUN npm install -g --prefix /usr/local --cache /tmp/npm-cache \
        "@21st-dev/cli@${TWENTYFIRST_CLI_VERSION}" \
    && command -v 21st >/dev/null \
    && 21st --version \
    && rm -rf /tmp/npm-cache

# Shared CLIs: install pinned versions into the root-owned image prefix.
ARG TERMIX_CLI_VERSION=1.4.0
ARG DOKPLOY_CLI_VERSION=0.30.7
RUN npm install -g --prefix /usr/local --cache /tmp/npm-cache \
        "@termix-ssh/cli@${TERMIX_CLI_VERSION}" \
        "@dokploy/cli@${DOKPLOY_CLI_VERSION}" \
    && /usr/local/bin/termix --version \
    && /usr/local/bin/dokploy --help >/dev/null \
    && rm -rf /tmp/npm-cache

# Wrangler is used via `npx wrangler` (not installed globally); npm 12 caches
# it under HOME on the persisted data volume.

# Speech-to-text for voice memo transcription; Exa SDK for web search.
# The base image no longer exposes the pm-managed uv on PATH.
RUN ln -sf /opt/hermes/tools/uv-*/uv /usr/local/bin/uv \
    && uv pip install --python /opt/hermes/.venv/bin/python \
        faster-whisper \
        exa-py

# Auto-load /opt/data/.env in shells (gh, turso, wrangler, bws, etc.)
COPY scripts/load-data-env.sh /etc/hermes/load-data-env.sh
RUN chmod 644 /etc/hermes/load-data-env.sh \
    && ln -sf /etc/hermes/load-data-env.sh /etc/profile.d/hermes-data-env.sh \
    && HERMES_HOME_DIR="$(getent passwd hermes | cut -d: -f6)" \
    && printf '\n# Load Hermes/user env vars\n. /etc/hermes/load-data-env.sh\n' >> "${HERMES_HOME_DIR}/.bashrc"

# Non-interactive bash (Hermes tool subprocesses) also sources this
ENV BASH_ENV=/etc/hermes/load-data-env.sh

# Keep PID 1 as root so upstream s6 init can repair persistent-volume
# ownership. Its supervised services drop privileges to the hermes user.
USER root
