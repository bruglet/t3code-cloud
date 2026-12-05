FROM quay.io/podman/stable:latest

LABEL org.opencontainers.image.source="https://github.com/bruglet/t3code-cloud" \
      org.opencontainers.image.description="Headless T3 Code server with T3 Connect, isolated rootless Podman-in-Podman, Git, Codex, Claude Code, and Antigravity CLI" \
      org.opencontainers.image.licenses="MIT"

USER root

# Core CLI, git, GitHub CLI, Node.js, Python, and container compose tooling
RUN dnf5 -y install --setopt=install_weak_deps=False \
        ca-certificates \
        curl \
        fd-find \
        findutils \
        gcc \
        gh \
        git \
        git-lfs \
        gzip \
        jq \
        make \
        nodejs22 \
        nodejs22-npm \
        openssh-clients \
        podman-compose \
        procps-ng \
        python3 \
        python3-pip \
        ripgrep \
        tar \
        tmux \
        unzip \
        which \
        zstd \
    && dnf5 clean all \
    && rm -rf /var/cache/dnf /var/cache/libdnf5

# Install uv / uvx into /usr/local/bin
RUN curl -LsSf https://astral.sh/uv/install.sh \
    | env UV_INSTALL_DIR=/usr/local/bin UV_NO_MODIFY_PATH=1 sh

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

# Install T3 Code CLI into /opt/t3code + /usr/local/bin/t3 (runtime state stays in /home/podman/.t3)
ARG T3CODE_CHANNEL=stable
RUN T3CODE_HOME=/opt/t3code T3CODE_INSTALL_BIN_DIR=/usr/local/bin \
    sh -c 'curl -fsSL https://t3.codes/install.sh | sh' \
    && chmod -R a+rX /opt/t3code

# Install OpenAI Codex CLI globally
RUN npm install -g @openai/codex && npm cache clean --force

# Install Claude Code standalone binary into /usr/local/bin/claude
RUN mkdir -p /opt/claude-home \
    && HOME=/opt/claude-home bash -c 'curl -fsSL https://claude.ai/install.sh | bash' \
    && install -m 0755 "$(readlink -f /opt/claude-home/.local/bin/claude)" /usr/local/bin/claude \
    && rm -rf /opt/claude-home

# Install Google Antigravity CLI (agy) into /usr/local/bin/agy
RUN curl -fsSL https://antigravity.google/cli/install.sh \
    | bash -s -- --dir /usr/local/bin \
    && chmod 0755 /usr/local/bin/agy

COPY entrypoint.sh /usr/local/bin/t3code-entrypoint
RUN chmod 0755 /usr/local/bin/t3code-entrypoint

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
    PATH=/home/podman/.local/bin:/usr/local/bin:/usr/bin:/bin

# Verify all core binaries run cleanly as the unprivileged podman user
RUN t3 --version \
    && git --version \
    && gh --version \
    && node --version \
    && python3 --version \
    && uv --version \
    && podman --version \
    && cloudflared --version \
    && codex --version \
    && claude --version \
    && agy --version

EXPOSE 3773

ENTRYPOINT ["/usr/local/bin/t3code-entrypoint"]
