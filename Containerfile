FROM quay.io/podman/stable:latest

LABEL org.opencontainers.image.source="https://github.com/bruglet/t3code-cloud" \
      org.opencontainers.image.description="Headless T3 Code server with T3 Connect, isolated rootless Podman-in-Podman, Git, Codex, Claude Code, Antigravity CLI, and OpenCode" \
      org.opencontainers.image.licenses="MIT"

USER root

# Core CLI, git, GitHub CLI, Node.js, Python, Rust, Go, build toolchains, headless Chromium (system libs for
# browser tests), database clients, sandbox helpers, and container compose tooling
RUN dnf5 -y install --setopt=install_weak_deps=False \
        bind-utils \
        bubblewrap \
        ca-certificates \
        cargo \
        chromium \
        clippy \
        cmake \
        curl \
        diffutils \
        fd-find \
        file \
        findutils \
        gcc \
        gcc-c++ \
        gh \
        git \
        git-delta \
        git-lfs \
        golang \
        gzip \
        hostname \
        iproute \
        iputils \
        jq \
        just \
        less \
        libffi-devel \
        lsof \
        make \
        nano \
        nmap-ncat \
        nodejs22 \
        nodejs22-npm \
        openssh-clients \
        openssh-server \
        openssl \
        openssl-devel \
        patch \
        pkgconf-pkg-config \
        podman-compose \
        postgresql \
        procps-ng \
        python3 \
        python3-devel \
        python3-pip \
        ripgrep \
        rust \
        rustfmt \
        ShellCheck \
        socat \
        sqlite \
        sqlite-devel \
        strace \
        tar \
        tmux \
        tree \
        unzip \
        valkey \
        which \
        xz \
        zip \
        zlib-ng-compat-devel \
        zstd \
    && dnf5 clean all \
    && rm -rf /var/cache/dnf /var/cache/libdnf5

# Install uv / uvx and mise into /usr/local/bin for rootless tool/runtime management
RUN curl -LsSf https://astral.sh/uv/install.sh \
    | env UV_INSTALL_DIR=/usr/local/bin UV_NO_MODIFY_PATH=1 sh \
    && curl -fsSL https://mise.run \
    | env MISE_INSTALL_PATH=/usr/local/bin/mise MISE_INSTALL_HELP=0 sh

# Install cloudflared into /usr/local/bin so T3 Connect finds it on PATH without prompts
RUN arch="$(uname -m)" \
    && case "$arch" in \
        x86_64|amd64) cf_arch="amd64" ;; \
        aarch64|arm64) cf_arch="arm64" ;; \
        *) echo "Unsupported arch: $arch" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${cf_arch}" \
        -o /usr/local/bin/cloudflared \
    && chmod 0755 /usr/local/bin/cloudflared

# Agent CLIs and T3 Code. The *_VERSION build args pin exact releases; CI resolves the newest ones on every
# build (and nightly), so a changed version invalidates that layer's cache. Empty/"latest" installs the newest.

# Install T3 Code CLI into /opt/t3code + /usr/local/bin/t3 (runtime state stays in /home/podman/.t3)
ARG T3CODE_CHANNEL=stable
ARG T3CODE_VERSION=
RUN T3CODE_HOME=/opt/t3code T3CODE_INSTALL_BIN_DIR=/usr/local/bin T3CODE_VERSION="${T3CODE_VERSION}" \
    sh -c 'curl -fsSL https://t3.codes/install.sh | sh' \
    && chmod -R a+rX /opt/t3code

# Install OpenAI Codex CLI, OpenCode, and Corepack globally. Corepack provides pnpm/yarn shims that honour each
# project's "packageManager" field (Fedora's nodejs22 does not ship Corepack).
ARG CODEX_VERSION=latest
ARG OPENCODE_VERSION=latest
RUN npm install -g "@openai/codex@${CODEX_VERSION}" "@opencode/cli@${OPENCODE_VERSION}" corepack \
    && corepack enable --install-directory /usr/local/bin pnpm yarn \
    && npm cache clean --force

# Install Claude Code standalone binary into /usr/local/bin/claude
ARG CLAUDE_VERSION=latest
RUN mkdir -p /opt/claude-home \
    && HOME=/opt/claude-home bash -c 'curl -fsSL https://claude.ai/install.sh | bash -s -- "$CLAUDE_VERSION"' \
    && install -m 0755 "$(readlink -f /opt/claude-home/.local/bin/claude)" /usr/local/bin/claude \
    && rm -rf /opt/claude-home

# Install Google Antigravity CLI (agy) into /usr/local/bin/agy. Its installer always takes the newest release;
# AGY_VERSION only marks which release that is, so the layer rebuilds when it changes.
ARG AGY_VERSION=latest
RUN echo "Antigravity CLI ${AGY_VERSION}" \
    && curl -fsSL https://antigravity.google/cli/install.sh \
    | bash -s -- --dir /usr/local/bin \
    && chmod 0755 /usr/local/bin/agy

# On-demand OS packages: the container is rootless (container root == the host user), so passwordless sudo
# grants nothing beyond what the podman user already has on the host. t3-pkg records installs on the
# persistent home volume and the entrypoint replays them, because Quadlet recreates the container on start.
RUN printf 'podman ALL=(ALL) NOPASSWD: ALL\n' > /etc/sudoers.d/podman \
    && chmod 0440 /etc/sudoers.d/podman \
    && visudo -cf /etc/sudoers.d/podman

COPY entrypoint.sh /usr/local/bin/t3code-entrypoint
COPY t3-pkg /usr/local/bin/t3-pkg
COPY t3-skills /usr/local/bin/t3-skills
COPY agent-environment.md /etc/t3code-cloud/agent-environment.md
COPY sshd_config /etc/t3code-cloud/sshd_config
RUN chmod 0755 /usr/local/bin/t3code-entrypoint /usr/local/bin/t3-pkg /usr/local/bin/t3-skills \
    && chmod 0644 /etc/t3code-cloud/agent-environment.md /etc/t3code-cloud/sshd_config \
    && mkdir -p /etc/claude-code \
    && ln -sf /etc/t3code-cloud/agent-environment.md /etc/claude-code/CLAUDE.md

RUN mkdir -p /workspace /home/podman/.t3 /home/podman/.local/share/containers \
    && chown -R podman:podman /workspace /home/podman

USER podman
WORKDIR /workspace

ENV HOME=/home/podman \
    T3CODE_HOME=/home/podman/.t3 \
    T3CODE_PORT=3773 \
    T3CODE_HOST=0.0.0.0 \
    T3CODE_LAN=true \
    T3CODE_WORKSPACE=/workspace \
    NPM_CONFIG_PREFIX=/home/podman/.npm-global \
    PNPM_HOME=/home/podman/.local/share/pnpm \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0 \
    PATH=/home/podman/.local/share/mise/shims:/home/podman/.local/bin:/usr/local/bin:/home/podman/.npm-global/bin:/home/podman/.local/share/pnpm/bin:/home/podman/.local/share/pnpm:/home/podman/go/bin:/home/podman/.cargo/bin:/usr/bin:/bin

# Verify all core binaries run cleanly as the unprivileged podman user
RUN t3 --version \
    && git --version \
    && gh --version \
    && node --version \
    && npm --version \
    && pnpm --version \
    && yarn --version \
    && python3 --version \
    && rustc --version \
    && cargo --version \
    && go version \
    && hostname \
    && chromium-browser --version \
    && psql --version \
    && valkey-cli --version \
    && shellcheck --version \
    && just --version \
    && delta --version \
    && sudo -n true \
    && t3-pkg list \
    && t3-skills --help \
    && uv --version \
    && mise --version \
    && gcc --version \
    && g++ --version \
    && cmake --version \
    && pkg-config --version \
    && sqlite3 --version \
    && openssl version \
    && bwrap --version \
    && socat -V \
    && podman --version \
    && cloudflared --version \
    && codex --version \
    && claude --version \
    && agy --version \
    && opencode --version \
    && /usr/sbin/sshd -V \
    && ssh-keygen -q -t ed25519 -N '' -f /tmp/sshd-check-key \
    && /usr/sbin/sshd -t -f /etc/t3code-cloud/sshd_config -o HostKey=/tmp/sshd-check-key -o PidFile=/tmp/sshd-check.pid \
    && rm -f /tmp/sshd-check-key /tmp/sshd-check-key.pub

# Resolved versions (and base image digest) this image was built from; CI compares it to skip no-op nightlies.
ARG TOOL_VERSIONS=
LABEL t3code-cloud.tool-versions="${TOOL_VERSIONS}"

EXPOSE 22 3773

ENTRYPOINT ["/usr/local/bin/t3code-entrypoint"]
