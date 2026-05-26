#!/usr/bin/env bash
set -euo pipefail

: "${ANTHROPIC_API_KEY:?ANTHROPIC_API_KEY must be set}"
WORKSPACE="${WORKSPACE:-/workspace}"
mkdir -p "$WORKSPACE"

# Optional: load an SSH key so we can clone private repos.
# Provide a PEM-formatted key via the GIT_SSH_KEY env var (e.g. from a K8s secret).
if [[ -n "${GIT_SSH_KEY:-}" ]]; then
  eval "$(ssh-agent -s)" >/dev/null
  mkdir -p ~/.ssh && chmod 700 ~/.ssh
  ssh-keyscan -t rsa,ed25519 github.com bitbucket.org gitlab.com >> ~/.ssh/known_hosts 2>/dev/null || true
  printf '%s\n' "$GIT_SSH_KEY" | tr -d '\r' | ssh-add - >/dev/null
fi

# Optional: clone repos listed in GIT_REPOS (space-separated git URLs).
if [[ -n "${GIT_REPOS:-}" ]]; then
  for repo in $GIT_REPOS; do
    name=$(basename "$repo" .git)
    if [[ ! -d "$WORKSPACE/$name" ]]; then
      git clone --depth 1 "$repo" "$WORKSPACE/$name"
    fi
  done
fi

# Optional: write an MCP config so Claude picks up your MCP servers on launch.
# Provide the full JSON via the MCP_CONFIG_JSON env var.
if [[ -n "${MCP_CONFIG_JSON:-}" ]]; then
  printf '%s' "$MCP_CONFIG_JSON" > "$HOME/.claude.json"
fi

exec uvicorn app:app --host 0.0.0.0 --port "${PORT:-8080}"
