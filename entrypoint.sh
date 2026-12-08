#!/usr/bin/env bash
set -euo pipefail

export HOME="${HOME:-/home/podman}"
export T3CODE_HOME="${T3CODE_HOME:-$HOME/.t3}"
export NPM_CONFIG_PREFIX="${NPM_CONFIG_PREFIX:-$HOME/.npm-global}"
export PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
export COREPACK_ENABLE_DOWNLOAD_PROMPT="${COREPACK_ENABLE_DOWNLOAD_PROMPT:-0}"
T3CODE_PORT="${T3CODE_PORT:-3773}"
T3CODE_WORKSPACE="${T3CODE_WORKSPACE:-/workspace}"
T3CODE_LAN="${T3CODE_LAN:-true}"

# Ensure persistent user state, user-space package dirs, and inner Podman directories exist
mkdir -p \
  "$T3CODE_HOME" \
  "$HOME/.local/bin" \
  "$HOME/.local/share/mise" \
  "$HOME/.local/share/pnpm/bin" \
  "$HOME/.config/t3code-cloud" \
  "$HOME/.npm-global/bin" \
  "$HOME/.cache" \
  "$HOME/.local/share/containers" \
  "$HOME/.config/containers" \
  "$HOME/.config/gh" \
  "$HOME/.codex" \
  "$HOME/.claude" \
  "$HOME/.gemini" \
  "$HOME/.config/opencode" \
  "$HOME/.agents/skills" \
  "$HOME/.ssh" \
  "$T3CODE_WORKSPACE"

chmod 0700 "$HOME/.ssh" "$T3CODE_HOME" 2>/dev/null || true

# Keep a managed block describing this environment at the top of each agent's global instructions,
# preserving anything the user wrote outside the block. Claude Code reads /etc/claude-code/CLAUDE.md
# directly from the image.
AGENT_ENV_DOC=/etc/t3code-cloud/agent-environment.md
sync_agent_instructions() {
  local target="$1" begin="<!-- t3code-cloud:begin (managed; edits inside are overwritten) -->"
  local end="<!-- t3code-cloud:end -->" rest write_target
  [[ -r "$AGENT_ENV_DOC" ]] || return 0
  mkdir -p "$(dirname "$target")"
  write_target="$target"
  if [[ -L "$target" ]]; then
    # Skip broken symlinks rather than replacing the link or creating its target.
    [[ -e "$target" ]] || return 0
    write_target="$(readlink -f "$target")"
    mkdir -p "$(dirname "$write_target")"
  fi
  rest=""
  if [[ -f "$write_target" ]]; then
    rest="$(awk -v b="$begin" -v e="$end" '
      {
        orig = $0
        sub(/\r$/, "", $0)
      }
      $0 == b { if (!skip) n = 0; skip = 1; next }
      $0 == e { n = 0; skip = 0; next }
      skip {
        buf[++n] = orig
        bkeep[n] = (bstarted || NF)
        if (bkeep[n]) bstarted = 1
        next
      }
      !skip && (started || NF) { started = 1; print orig }
      END {
        if (skip) {
          for (i = 1; i <= n; i++) {
            if (bkeep[i]) print buf[i]
          }
        }
      }
    ' "$write_target")"
  fi
  {
    printf '%s\n' "$begin"
    cat "$AGENT_ENV_DOC"
    printf '%s\n' "$end"
    if [[ -n "$rest" ]]; then
      printf '\n%s\n' "$rest"
    fi
  } > "$write_target.tmp.$$" || { rm -f "$write_target.tmp.$$"; return 1; }
  if [[ -f "$write_target" ]]; then
    chmod --reference="$write_target" "$write_target.tmp.$$"
  fi
  mv "$write_target.tmp.$$" "$write_target"
}
sync_agent_instructions "$HOME/.codex/AGENTS.md" || true
sync_agent_instructions "$HOME/.gemini/GEMINI.md" || true
sync_agent_instructions "$HOME/.config/opencode/AGENTS.md" || true

# Shared skills: Codex and OpenCode read ~/.agents/skills natively; link them into ~/.claude/skills
# for Claude Code and ~/.gemini/config/skills for Antigravity (only symlinks it owns are created/removed; claude.ai's synced/ is untouched).
if command -v t3-skills >/dev/null 2>&1; then
  t3-skills sync || true
fi

# Reinstall OS packages added with t3-pkg (the container's /usr is recreated on every start).
# Runs in the background so the server comes up immediately; log in ~/.cache/t3code-cloud/.
if [[ -s "$HOME/.config/t3code-cloud/packages.txt" ]] && command -v t3-pkg >/dev/null 2>&1; then
  mkdir -p "$HOME/.cache/t3code-cloud"
  (t3-pkg restore >"$HOME/.cache/t3code-cloud/pkg-restore.log" 2>&1 || true) &
fi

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
