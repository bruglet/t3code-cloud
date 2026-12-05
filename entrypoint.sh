#!/usr/bin/env bash
set -euo pipefail

export HOME="${HOME:-/home/podman}"
export T3CODE_HOME="${T3CODE_HOME:-$HOME/.t3}"
T3CODE_PORT="${T3CODE_PORT:-3773}"
T3CODE_WORKSPACE="${T3CODE_WORKSPACE:-/workspace}"
T3CODE_LAN="${T3CODE_LAN:-true}"

# Ensure persistent user state and inner Podman directories exist
mkdir -p \
  "$T3CODE_HOME" \
  "$HOME/.local/bin" \
  "$HOME/.local/share/containers" \
  "$HOME/.config/containers" \
  "$HOME/.config/gh" \
  "$HOME/.codex" \
  "$HOME/.claude" \
  "$HOME/.gemini" \
  "$HOME/.ssh" \
  "$T3CODE_WORKSPACE"

chmod 0700 "$HOME/.ssh" "$T3CODE_HOME" 2>/dev/null || true

# Seed git defaults once if requested via environment variables
if [[ -n "${GIT_USER_NAME:-}" ]] && ! git config --global user.name >/dev/null 2>&1; then
  git config --global user.name "$GIT_USER_NAME"
fi
if [[ -n "${GIT_USER_EMAIL:-}" ]] && ! git config --global user.email >/dev/null 2>&1; then
  git config --global user.email "$GIT_USER_EMAIL"
fi
if ! git config --global init.defaultBranch >/dev/null 2>&1; then
  git config --global init.defaultBranch main
fi

args=(
  serve
  --base-dir "$T3CODE_HOME"
  --port "$T3CODE_PORT"
)

if [[ "$T3CODE_LAN" == "true" || "$T3CODE_LAN" == "1" ]]; then
  args+=(--host "${T3CODE_HOST:-0.0.0.0}" --lan)
else
  args+=(--host "${T3CODE_HOST:-127.0.0.1}")
fi

args+=("$T3CODE_WORKSPACE")

exec t3 "${args[@]}"
