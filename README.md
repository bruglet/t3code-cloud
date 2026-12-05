# t3code-cloud

A headless [T3 Code](https://github.com/pingdotgg/t3code) container designed for always-on home servers (such as Fedora IoT with rootless Podman Quadlets), giving you a self-hosted **Codex Cloud-style** environment accessible anytime from T3 Code mobile via **T3 Connect**.

## Architecture & Host Isolation

Instead of mounting the host Podman socket (`/run/user/1000/podman/podman.sock`), this container runs **isolated rootless Podman-in-Podman** on top of `quay.io/podman/stable` with `/dev/fuse` and `fuse-overlayfs`:

- **Zero host container pollution:** `podman build`, `podman run`, images, and volumes created by coding agents stay inside the container's own `t3code-home` volume (`/home/podman/.local/share/containers`).
- **No host control:** Agents cannot inspect, stop, or alter host services (`cloudflared`, `vaultwarden`, MCP servers, etc.).
- **Scoped workspaces:** Only the dedicated workspace directory (`~/t3code/workspaces` -> `/workspace`) is bind-mounted into the container.
- **Upgradable toolchain:** All CLIs (`t3`, `codex`, `claude`, `agy`, `git`, `gh`, `node`, `python3`, `uv`, `cloudflared`) live in `/usr/bin`, `/usr/local/bin`, or `/opt/t3code` inside the image, while persistent auth and threads live in `/home/podman`. Rebuilding or running `podman auto-update` upgrades tools cleanly without leaving stale binaries in volumes.

## Included Tools

- **Orchestrator:** `t3` (T3 Code headless server + T3 Connect relay via `cloudflared`)
- **Coding Agents:** `codex` (`@openai/codex`), `claude` (Claude Code), `agy` (Antigravity CLI)
- **Containers:** `podman`, `podman-compose`, `fuse-overlayfs`, `pasta`, `crun`
- **Dev Toolchains:** `git`, `git-lfs`, `gh`, `nodejs22` + `npm`, `python3` + `pip`, `uv` / `uvx`, `ripgrep`, `fd-find`, `jq`, `tmux`, `openssh-clients`, `make`, `gcc`

## Deploying with Rootless Podman Quadlet

1. Create the workspace directory and copy the Quadlet files:

   ```bash
   mkdir -p ~/t3code/workspaces
   cp quadlet/t3code.container ~/quadlet/t3code.container
   cp quadlet/t3code.env.example ~/quadlet/t3code.env
   chmod 0600 ~/quadlet/t3code.env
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
   ```
