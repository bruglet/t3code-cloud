# t3code-cloud

A headless [T3 Code](https://github.com/pingdotgg/t3code) container designed for always-on home servers (such as Fedora IoT with rootless Podman Quadlets), giving you a self-hosted **Codex Cloud-style** environment accessible anytime from T3 Code mobile via **T3 Connect**.

## Architecture & Host Isolation

Instead of mounting the host Podman socket (`/run/user/1000/podman/podman.sock`), this container runs **isolated rootless Podman-in-Podman** on top of `quay.io/podman/stable` with `/dev/fuse` and `fuse-overlayfs`:

- **Zero host container pollution:** `podman build`, `podman run`, images, and volumes created by coding agents stay inside the container's own `t3code-home` volume (`/home/podman/.local/share/containers`).
- **No host control:** Agents cannot inspect, stop, or alter host services (`cloudflared`, `vaultwarden`, MCP servers, etc.).
- **Scoped workspaces:** Only the dedicated workspace directory (`~/t3code/workspaces` -> `/workspace`) is bind-mounted into the container.
- **Upgradable toolchain:** All bundled CLIs (`t3`, `codex`, `claude`, `agy`, `opencode`, `git`, `gh`, `node`, `python3`, `uv`, `mise`, `cloudflared`, ...) live in `/usr/bin`, `/usr/local/bin`, or `/opt/t3code` inside the image, while persistent auth and threads live in `/home/podman`. Rebuilding or running `podman auto-update` upgrades tools cleanly without leaving stale binaries in volumes.

## Included Tools

- **Orchestrator:** `t3` (T3 Code headless server + T3 Connect relay via `cloudflared`)
- **Coding Agents & Sandboxing:** `codex` (`@openai/codex`), `claude` (Claude Code), `agy` (Antigravity CLI), `opencode` (`@opencode/cli`, OpenCode 2), `bubblewrap` (`bwrap`), `socat`
- **Containers:** `podman`, `podman-compose`, `fuse-overlayfs`, `pasta`, `crun`
- **Languages:** `nodejs22` + `npm` + Corepack (`pnpm` / `yarn` per project `packageManager`), `python3` + `pip` + `python3-devel`, `uv` / `uvx`, `rust` + `cargo` + `clippy` + `rustfmt`, `golang`, `mise` for any other runtime/version
- **Build & Test:** `gcc`, `gcc-c++`, `cmake`, `make`, `pkg-config`, `openssl` (+ `-devel`), `sqlite` (+ `-devel`), `libffi-devel`, `zlib-ng-compat-devel`, `chromium` (system libraries for Playwright/Puppeteer), `psql`, `valkey-cli`, `just`, `shellcheck`
- **CLI Utilities:** `git`, `git-lfs`, `gh`, `git-delta`, `ripgrep`, `fd-find`, `jq`, `tmux`, `nano`, `openssh-clients`, `openssh-server` (`sshd`), `patch`, `file`, `zip`, `unzip`, `xz`, `less`, `tree`, `lsof`, `hostname`, `nmap-ncat`, `iproute`, `iputils`, `bind-utils`, `strace`

## Staying Up to Date

The agent CLIs (`codex`, `claude`, `agy`, `opencode`) and T3 Code (`t3`) are installed when the image is built, so they only change when a new image is published:

- **Every build installs the newest releases.** The workflow looks up the latest T3 Code, Codex, Claude Code, OpenCode, and Antigravity versions first and passes them to the build as exact versions. A new release rebuilds only the layers from that tool onward; unchanged tools come from the build cache.
- **Nightly build at 3am Pacific** (11:00 UTC, 4am during daylight saving time). It is skipped when nothing changed since the published image (same tool versions and same `quay.io/podman/stable` base digest), so `podman auto-update` only restarts the container when there is something new. Nightly images are also tagged `nightly-YYYYMMDD` for rollback.
- **Manual build:** run the workflow from the GitHub Actions tab ("Run workflow").
- **See what an image contains:** the `t3code-cloud.tool-versions` label lists the versions, for example `podman image inspect ghcr.io/bruglet/t3code-cloud:latest --format '{{index .Labels "t3code-cloud.tool-versions"}}'`.

Updating a tool from inside the container (`npm install -g`, a self-update, or T3 Code's provider update) does not stick: the image's copies in `/usr/local/bin` come first on `PATH`. Let the next image update them instead.

## Installing Additional Packages On Demand

Only `/home/podman` (the `t3code-home` volume) persists; Quadlet recreates the container on every start, so anything written to `/usr` is lost. Each install route below survives restarts and image updates:

- **Runtimes & CLIs (`mise`):** `mise use -g node@24`, `mise use -g python@3.12`, `mise use -g bun`, etc. (installed under `~/.local/share/mise`, shims first on `PATH`).
- **Python (`uv`):** `uv tool install <pkg>`, `uv python install 3.13`.
- **Node CLIs:** `npm install -g <pkg>` (prefix `~/.npm-global`) or `pnpm add -g <pkg>` (`$PNPM_HOME/bin`). Image-provided CLIs (`/usr/local/bin`) take precedence over same-named user installs, so a self-updated `codex` or `opencode` cannot shadow newer image versions.
- **Rust/Go CLIs:** `cargo install <crate>`, `go install <module>@latest`.
- **OS packages (`t3-pkg`):** `t3-pkg install <fedora-package>` runs `sudo dnf5 install` and records the package in `~/.config/t3code-cloud/packages.txt`; the entrypoint reinstalls the list in the background on every start (log: `~/.cache/t3code-cloud/pkg-restore.log`). `t3-pkg list|remove|forget|search` manage it.
- **Services:** run databases etc. as inner containers with `podman run` / `podman-compose`.

The `podman` user has passwordless `sudo` inside the container. This is only safe because the container runs **rootless** (container root maps to your host user, with no extra host privileges) — do not run this image with rootful Podman.

Agent sandboxes (Claude Code's bubblewrap sandbox, Codex `workspace-write`) restrict writes to the project directory and set `no_new_privs`, so installs from a sandboxed command fail; agents must request to run the install outside the sandbox.

### Agent instructions

The image ships an environment guide at `/etc/t3code-cloud/agent-environment.md` telling agents what is installed and how to add more. Claude Code reads it as managed memory (`/etc/claude-code/CLAUDE.md`); the entrypoint keeps a managed block at the top of `~/.codex/AGENTS.md`, `~/.gemini/GEMINI.md`, and `~/.config/opencode/AGENTS.md`, preserving anything you write outside that block.

The guide also asks every agent to end each commit with a trailer in the same format, `Co-authored-by: <model name> <email>` (for example `Co-authored-by: GPT-6.2 Sol <…>`), for each model that wrote changes in the commit, including subagents and delegates, so `git log` shows which models made each change. Each email appears at most once: if Claude Opus and Claude Sonnet both contributed, the commit gets one Anthropic trailer; if GPT and Claude both contributed, it gets two. Agents already know their model from the harness or from T3 Code. The email belongs to a GitHub account of the model maker (OpenAI's Codex connector bot, Google's Gemini Code Assist bot, or `noreply@anthropic.com`), or to OpenCode's bot for other makers, so GitHub shows an avatar. To stop this, remove the "Commit attribution" section from `agent-environment.md`.

### Shared skills and MCP servers

Switching between Codex, Claude Code, Antigravity, and OpenCode keeps the same skills and MCP servers:

- **Skills:** keep them in `~/.agents/skills/<name>/SKILL.md`. Codex and OpenCode read that directory natively (OpenCode also reads `~/.claude/skills`, so a shared skill linked there shows up once under its name). `t3-skills sync` (also run by the entrypoint at startup) links it for the others:
  - Claude Code only reads `~/.claude/skills`, so each shared skill is symlinked there. Only its own links are created and removed, never real directories such as claude.ai's `~/.claude/skills/synced/`; a name already taken in `~/.claude/skills` is skipped with a warning.
  - Antigravity reads `~/.agents/skills` when run as `agy`, but T3 Code runs it as `agy acp` with a private `GEMINI_HOME`, where it doesn't. T3 Code links that profile's skills to `~/.gemini/config/skills` when it exists, so `sync` makes `~/.gemini/config/skills` a symlink to `~/.agents/skills`.
  - `t3-skills list` shows what each harness sees. In a repo, keep skills in `.agents/skills/` and run `t3-skills project` once to add a `.claude/skills -> ../.agents/skills` link.
- **MCP servers:** add them to T3 Code's environment MCP list (per environment or per project, set from T3 Code or by asking an agent to use its `t3_mcp_server_update` tool) instead of each harness's own config. T3 Code passes that list to every Codex, Claude Code, Antigravity, and OpenCode session it starts. Connectors tied to a claude.ai account only reach Claude Code; add the service's own MCP server to share it.

## Deploying with Rootless Podman Quadlet

1. Create the workspace directory and copy the Quadlet files:

   ```bash
   mkdir -p ~/t3code/workspaces
   cp quadlet/t3code.container ~/quadlet/t3code.container
   cp quadlet/t3code-seccomp.json ~/quadlet/t3code-seccomp.json
   cp quadlet/t3code.env.example ~/quadlet/t3code.env
   chmod 0600 ~/quadlet/t3code.env
   ```

   When updating an existing deployment, re-copy `t3code.container` and `t3code-seccomp.json` as well (they carry runtime options such as `Unmask=ALL`, the seccomp profile, `PublishPort=2222:22`, and `Sysctl=net.ipv4.ip_unprivileged_port_start=22` that the image cannot set).

   `t3code-seccomp.json` is Podman's default seccomp profile with one change: `sethostname`/`setdomainname` are allowed without `CAP_SYS_ADMIN`, so agent sandboxes that create their own UTS namespace (Antigravity's `sbox`) can name it. These calls only affect namespaces the caller owns. To regenerate it from the host's current default profile:

   ```bash
   jq '.syscalls |= (map(if ((.includes.caps // []) == ["CAP_SYS_ADMIN"]) or ((.excludes.caps // []) == ["CAP_SYS_ADMIN"])
         then .names -= ["sethostname","setdomainname"] else . end)
       + [{"names":["sethostname","setdomainname"],"action":"SCMP_ACT_ALLOW","args":[],"includes":{},"excludes":{}}])' \
     /usr/share/containers/seccomp.json > ~/quadlet/t3code-seccomp.json
   ```

2. Reload and start the user service:

   ```bash
   systemctl --user daemon-reload
   systemctl --user start t3code.service
   ```

3. Link **T3 Connect** (one-time headless device login):

   ```bash
   podman exec -it t3code t3 connect link --headless
   podman exec -it t3code t3 connect publish
   systemctl --user restart t3code.service
   ```

   Open the URL printed in your terminal, enter the code to authorize `mercury`, and your server will appear in the T3 Code mobile app and at `app.t3.codes`.

4. Sign in to the agents and GitHub CLI inside the container (persisted in `t3code-home`):

   ```bash
   podman exec -it t3code gh auth login
   podman exec -it t3code codex login --device-auth
   podman exec -it t3code claude auth login
   podman exec -it t3code agy auth login
   podman exec -it t3code opencode auth login
   ```

## SSH Access (T3 desktop failover & Open in VS Code)

The container runs an unprivileged `sshd` as `podman` on container port `22` (enabled via `Sysctl=net.ipv4.ip_unprivileged_port_start=22` inside the container network namespace) and Quadlet publishes it on host port `2222` so it does not conflict with the host's own SSH server. This enables:

1. **T3 Connect failover:** adding an SSH environment in the T3 Code desktop app connects over SSH, discovers the running `t3` server, and port-forwards to it directly.
2. **Open in VS Code:** `t3` only advertises the remote VS Code link (`vscode://vscode-remote/ssh-remote+podman@<hostname>.local/<path>`) when something listens on port `22` inside the container.

Authentication is public-key only (passwords and root login are disabled). Host keys are generated once in `~/.config/t3code-cloud/ssh/`, so the host-key fingerprint persists across container restarts and image updates.

1. Add your SSH public key(s), either in `~/quadlet/t3code.env` (newline-separated keys; appended on startup without removing existing keys):

   ```bash
   SSH_AUTHORIZED_KEYS="ssh-ed25519 AAAA... you@laptop"
   ```

   or directly into the running container:

   ```bash
   podman exec -i t3code sh -c 'cat >> ~/.ssh/authorized_keys' < ~/.ssh/id_ed25519.pub
   ```

2. Open port `2222/tcp` on the host firewall if needed:

   ```bash
   sudo firewall-cmd --permanent --add-port=2222/tcp && sudo firewall-cmd --reload
   ```

3. On your client machine, configure `~/.ssh/config`. For T3 desktop's **Add SSH environment** (failover to T3 Connect):

   ```sshconfig
   Host t3code
     HostName mercury        # or tailnet name/IP
     Port 2222
     User podman
   ```

   For T3 Code's **Open in VS Code** button, whose link targets `podman@<hostname>.local:22` (which would otherwise hit the host's `sshd`; `Match user` matches the remote user):

   ```sshconfig
   Match host mercury.local user podman
     Port 2222
     # HostName mercury       # uncomment (tailnet name/IP also works) if mercury.local doesn't resolve via mDNS
   ```

To disable the container SSH server, set `T3CODE_SSH=false` (or `0`) in `~/quadlet/t3code.env` and restart the service. Server logs are written to `~/.cache/t3code-cloud/sshd.log`.
