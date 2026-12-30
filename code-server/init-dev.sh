#!/bin/sh
set -eu

# Ensure persistent dev directories exist with safe permissions
mkdir -p \
  "${HOME}/.ssh" \
  "${HOME}/.config/code-server" \
  "${HOME}/.config/git" \
  "${HOME}/.config/gh" \
  "${HOME}/.local/share/code-server/User"

chmod 700 "${HOME}/.ssh" 2>/dev/null || true
chmod 600 "${HOME}/.ssh/id_"* 2>/dev/null || true
chmod 644 "${HOME}/.ssh/"*.pub 2>/dev/null || true

# Seed persistent Git config once (never overwrites user changes)
GIT_CONFIG_FILE="${HOME}/.config/git/config"
if [ ! -f "${GIT_CONFIG_FILE}" ]; then
  if [ ! -w "${HOME}/.config/git" ]; then
    echo "ERROR: ${HOME}/.config/git is not writable by UID $(id -u). Fix host/volume ownership." >&2
    exit 1
  fi
  {
    printf '[init]\n\tdefaultBranch = main\n'
    printf '[pull]\n\trebase = false\n'
    if [ -n "${GIT_USER_NAME:-}" ] || [ -n "${GIT_USER_EMAIL:-}" ]; then
      printf '[user]\n'
      if [ -n "${GIT_USER_NAME:-}" ]; then
        printf '\tname = %s\n' "${GIT_USER_NAME}"
      fi
      if [ -n "${GIT_USER_EMAIL:-}" ]; then
        printf '\temail = %s\n' "${GIT_USER_EMAIL}"
      fi
    fi
  } > "${GIT_CONFIG_FILE}"
fi

# Seed Pi-friendly code-server settings once (keeps watchers/CPU under control)
SETTINGS_FILE="${HOME}/.local/share/code-server/User/settings.json"
if [ ! -f "${SETTINGS_FILE}" ]; then
  cat <<'EOF' > "${SETTINGS_FILE}"
{
  "telemetry.telemetryLevel": "off",
  "files.watcherExclude": {
    "**/.git/objects/**": true,
    "**/.git/subtree-cache/**": true,
    "**/node_modules/**": true,
    "**/.terraform/**": true,
    "**/dist/**": true,
    "**/__pycache__/**": true
  },
  "search.exclude": {
    "**/node_modules": true,
    "**/.terraform": true,
    "**/dist": true,
    "**/__pycache__": true
  }
}
EOF
fi

exec /usr/bin/entrypoint.sh "$@"
