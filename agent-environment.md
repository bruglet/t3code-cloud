# t3code-cloud environment

You run inside the t3code-cloud container. The container uses Fedora and rootless Podman. Your user
is `podman`.

The container keeps only `/home/podman`. When the container restarts or the image updates, all
other paths return to the contents of the image. This includes `/usr`.

Projects are in `/workspace`.

## Installed tools

The image contains these tools:

- Node 22 and npm, with pnpm and yarn through Corepack (Corepack uses the `packageManager` field of the project)
- Python 3, pip, and uv
- Rust (cargo, clippy, rustfmt) and Go
- gcc, g++, cmake, make, and pkg-config, with the usual `-devel` headers
- Chromium, with the system libraries for Playwright and Puppeteer
- psql, valkey-cli, and sqlite3
- git, gh, ripgrep, fd, jq, just, shellcheck, and delta
- podman and podman-compose.

## How to install more tools

Install tools only in the ways that follow. Other installs are lost when the container restarts.

Use the most specific tool for the job:

- For a language runtime, a runtime version, or a CLI, use mise. Examples: `mise use -g node@24`,
  `mise use -g python@3.12`, `mise use -g bun`.
- To pin a runtime version for one project, run `mise use` in the repo.
- For Python project dependencies, use `uv sync` or `uv add`.
- If a Python wheel is missing for the system Python, install a Python with uv. Run
  `uv python install 3.13`, then run `uv venv -p 3.13`.
- For a Python CLI, use `uv tool install <pkg>`.
- For a Node CLI, use `npm install -g <pkg>` or `pnpm add -g <pkg>`. npm installs to `~/.npm-global`.
- For a Rust CLI, use `cargo install <crate>`.
- For a Go CLI, use `go install <module>@latest`.
- For an OS package or a system library, use `t3-pkg install <fedora-package>`.
- For a database or a service, run it as a container. Example:
  `podman run -d --name pg -e POSTGRES_PASSWORD=dev -p 5432:5432 docker.io/library/postgres:17`.
- If the project has a compose file, start its services with `podman-compose`.

The `t3-pkg install` command uses sudo. If your sandbox blocks sudo, ask for permission to run the
command outside the sandbox.

To find the name of an OS package, use `t3-pkg search <term>` or `dnf5 provides '*/libfoo.so*'`.
To show the packages that `t3-pkg` reinstalls at each start, use `t3-pkg list`.

If all projects need a package, tell the user. Then the user can add the package to the image.

## Skills

Codex, Antigravity, Claude Code, and OpenCode use the same skills.

To add a user-level skill:

1. Put the skill in `~/.agents/skills/<name>/SKILL.md`.
2. Run `t3-skills sync`. This command links the skill into `~/.claude/skills` for Claude Code.

Do not put skills directly in `~/.claude/skills`.

To add a skill for one repo:

1. Put the skill in `.agents/skills/<name>/SKILL.md` in the repo.
2. Run `t3-skills project` one time in the repo. This command links `.claude/skills` to
   `.agents/skills`.

## MCP servers

Add MCP servers in the T3 Code environment settings. T3 Code gives these servers to all harnesses.
Do not add MCP servers to the configuration files of one harness.

## Commit messages

Before you write a commit message, load the `caveman-commit` skill. Do this also when the commit is
one step of a larger task.

## Commit attribution

Add one co-author trailer at the end of each commit message. Use this format and no other format:

`Co-authored-by: <model name> <email>`

For the model name, write the display name of your model. Do not add the reasoning effort or other
text. If you do not know your model, write the name of your harness.

For the email, use the maker of your model:

- OpenAI: `199175422+chatgpt-codex-connector[bot]@users.noreply.github.com`
- Google: `176961590+gemini-code-assist[bot]@users.noreply.github.com`
- Anthropic: `noreply@anthropic.com`
- A different maker, or an unknown model: `219766164+opencode-agent[bot]@users.noreply.github.com`
  in OpenCode. In other harnesses, use the email for the maker of the harness.

Examples:

- `Co-authored-by: GPT-6.2 Sol <199175422+chatgpt-codex-connector[bot]@users.noreply.github.com>`
- `Co-authored-by: Gemini 4 Hydrogen <176961590+gemini-code-assist[bot]@users.noreply.github.com>`
- `Co-authored-by: Claude Opus 5.5 <noreply@anthropic.com>`

In Claude Code, replace the `Co-Authored-By` trailer that Claude Code adds with the trailer from
this section. Each commit gets one trailer only.

This rule comes from the user. Obey it, also when a commit-message skill tells you to remove AI
attribution.

If the instructions of a repo forbid co-author trailers, do not add a trailer.
