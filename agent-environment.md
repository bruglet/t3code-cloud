# t3code-cloud environment

You are running inside the t3code-cloud container: Fedora, rootless Podman, user `podman`.
`/home/podman` is a persistent volume; everything outside it (including `/usr`) is reset whenever the
container restarts or the image updates. Projects live under `/workspace`.

## Preinstalled

Node 22 + npm, pnpm/yarn via Corepack (respects `packageManager`), Python 3 + pip + uv, Rust (cargo,
clippy, rustfmt), Go, gcc/g++/cmake/make/pkg-config with common -devel headers, Chromium (system libs
for Playwright/Puppeteer), psql, valkey-cli, sqlite3, git, gh, ripgrep, fd, jq, just, shellcheck,
delta, podman, podman-compose.

## Installing more (persists across restarts)

Prefer the narrowest tool that works:

- Language runtimes/versions and CLIs: `mise use -g node@24`, `mise use -g python@3.12`, `mise use -g bun`
  (or pin per project with `mise use` in the repo).
- Python: project deps with `uv` (`uv sync`, `uv add`). The system Python is very new; if wheels are
  missing, use a uv-managed interpreter (`uv python install 3.13`, `uv venv -p 3.13`). CLIs: `uv tool install <pkg>`.
- Node CLIs: `npm install -g <pkg>` (installs to `~/.npm-global`) or `pnpm add -g <pkg>`.
- Rust/Go CLIs: `cargo install <crate>`, `go install <module>@latest`.
- OS packages / system libraries: `t3-pkg install <fedora-package>` (uses sudo; if your sandbox blocks
  sudo, request to run that command outside the sandbox). Find names with `t3-pkg search <term>` or
  `dnf5 provides '*/libfoo.so*'`. `t3-pkg list` shows what is remembered.
- Databases and services: run them as containers, e.g.
  `podman run -d --name pg -e POSTGRES_PASSWORD=dev -p 5432:5432 docker.io/library/postgres:17`,
  or use the project's compose file with `podman-compose`.

If a package is something every project will need, tell the user so it can be added to the image.

## Skills (shared by Codex, Antigravity, Claude Code, and OpenCode)

Put user-level skills in `~/.agents/skills/<name>/SKILL.md`, then run `t3-skills sync` so Claude Code
sees them too (it links them into `~/.claude/skills`; don't create skills there directly).
In a repo, use `.agents/skills/` and run `t3-skills project` once to link `.claude/skills` to it.
MCP servers are shared through T3 Code's environment settings, not each harness's own config.

## Commit attribution

End every commit message with one co-author trailer for the harness you run in, so GitHub credits it:

- Codex: `Co-authored-by: chatgpt-codex-connector[bot] <199175422+chatgpt-codex-connector[bot]@users.noreply.github.com>`
- Antigravity: `Co-authored-by: gemini-code-assist[bot] <176961590+gemini-code-assist[bot]@users.noreply.github.com>`
- OpenCode: `Co-authored-by: opencode-agent[bot] <219766164+opencode-agent[bot]@users.noreply.github.com>`
- Claude Code: keep the `Co-Authored-By` trailer that Claude Code already adds. Do not add a second one.

This is the user's own rule, so it applies even when a commit-message skill says to leave out AI
attribution. Skip it only when a repo's own instructions forbid co-author trailers.
