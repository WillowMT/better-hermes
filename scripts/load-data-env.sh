# Load Hermes/user env vars from the mounted data volume.
if [ -f /opt/data/.env ]; then
  set -a
  # shellcheck disable=SC1091
  . /opt/data/.env
  set +a
fi

# gh CLI reads GH_TOKEN; mirror when only GITHUB_TOKEN is set in .env
if [ -z "${GH_TOKEN:-}" ] && [ -n "${GITHUB_TOKEN:-}" ]; then
  export GH_TOKEN="$GITHUB_TOKEN"
fi

_hermes_data="${HERMES_REAL_HOME:-${HERMES_HOME:-/opt/data}}"
_sandbox_home="$_hermes_data/home"

# Make per-user CLI install locations resolvable by short name in every shell.
# Covers npm/pnpm global installs, pip/uv/pipx tools, bun, deno, and cargo.
_add_path() {
  case ":${PATH:-}:" in
    *":$1:"*) ;;
    *) PATH="$1:${PATH:-}" ;;
  esac
}
_add_path "$_sandbox_home/.npm-global/bin"
_add_path "$_sandbox_home/.local/bin"
_add_path "$_sandbox_home/.bun/bin"
_add_path "$_sandbox_home/.deno/bin"
_add_path "$_sandbox_home/.cargo/bin"
export PATH

# wrangler — OAuth/config under ~/.wrangler; persist on the Hermes data volume
_wrangler_dir="$_hermes_data/.wrangler"
mkdir -p "$_wrangler_dir" 2>/dev/null || true
if [ -n "${HOME:-}" ] && [ "$HOME" = "$_sandbox_home" ] && [ ! -e "$HOME/.wrangler" ]; then
  ln -sf "$_wrangler_dir" "$HOME/.wrangler" 2>/dev/null || true
fi


# bws — Bitwarden Secrets Manager state/config on the Hermes data volume
_bws_config="$_hermes_data/.config/bws"
_bws_dot="$_hermes_data/.bws"
mkdir -p "$_bws_config" "$_bws_dot" 2>/dev/null || true
_sandbox_bws_config="$_hermes_data/home/.config/bws"
_sandbox_bws_dot="$_hermes_data/home/.bws"
if [ -n "${HOME:-}" ] && [ "$HOME" = "$_sandbox_home" ]; then
  mkdir -p "$_hermes_data/home/.config" 2>/dev/null || true
  if [ ! -e "$_sandbox_bws_config" ]; then
    ln -sf "$_bws_config" "$_sandbox_bws_config" 2>/dev/null || true
  fi
  if [ ! -e "$_sandbox_bws_dot" ]; then
    ln -sf "$_bws_dot" "$_sandbox_bws_dot" 2>/dev/null || true
  fi
fi

# 21st CLI — login/config under ~/.config/21st, persisted on the Hermes data volume
_21st_config="$_hermes_data/.config/21st"
mkdir -p "$_21st_config" 2>/dev/null || true
if [ -n "${HOME:-}" ] && [ "$HOME" = "$_sandbox_home" ]; then
  mkdir -p "$_hermes_data/home/.config" 2>/dev/null || true
  if [ ! -e "$_hermes_data/home/.config/21st" ]; then
    ln -sf "$_21st_config" "$_hermes_data/home/.config/21st" 2>/dev/null || true
  fi
fi
