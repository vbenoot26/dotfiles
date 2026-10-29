# sbx/Dockerfile
#
# Custom sbx image: pi coding agent + personal .pi config (skills, extensions,
# prompts, settings) baked in. Build context must be the dotfiles repo root
# so COPY can reach ./.pi — see .dockerignore (repo root) for what's excluded
# and why.
#
# Build:
#   docker build -f sbx/Dockerfile -t sbx-shell-pi:local .
#
# Run:
#   sbx run -t sbx-shell-pi:local shell [PROJECT_DIR]
#
# Or just use sbx/build.sh from the repo root.

FROM docker/sandbox-templates:shell

# Non-secret Jira config consumed by sbx/acli-autologin.sh. Not a credential -
# just which site/account acli should log into once the real token is
# injected via `sbx secret set-custom` (see sbx/build.sh). The autologin
# script unsets these after use so they don't linger in the agent's env.
ENV ATLASSIAN_SITE=itsme-id.atlassian.net
ENV ATLASSIAN_EMAIL=vincent.benoot@itsme-id.com

USER root

# Node.js 24 from NodeSource
RUN apt-get update \
    && apt-get install -y curl ca-certificates gnupg fd-find \
    && mkdir -p /etc/apt/keyrings \
    && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
        | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_24.x nodistro main" \
        > /etc/apt/sources.list.d/nodesource.list \
    && apt-get update \
    && apt-get install -y nodejs \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    # Debian ships `fdfind`, pi's config/extensions expect `fd` on PATH
    && ln -s "$(command -v fdfind)" /usr/local/bin/fd

# Atlassian CLI (acli) - Jira access for clankers. Auth is handled at
# container startup by sbx/acli-autologin.sh, fed by a masked secret
# (see sbx/build.sh for the sbx secret set-custom setup).
ARG ACLI_VERSION=1.3.39-stable
RUN set -eux; \
    arch="$(dpkg --print-architecture)"; \
    case "$arch" in \
      amd64) acli_arch=amd64; acli_sha256=7e0fb4dbedb1bb9100f8dc854d31d43c4b7c2c740e4cfd83b750760f4957b5a5 ;; \
      arm64) acli_arch=arm64; acli_sha256=afb3865b4ddf27e4a8e89eae59849632e4bec1754344b10d74eef4332456fa5a ;; \
      *) echo "unsupported architecture for acli: $arch" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://acli.atlassian.com/linux/${ACLI_VERSION}/acli_${ACLI_VERSION}_linux_${acli_arch}.tar.gz" -o /tmp/acli.tar.gz; \
    echo "${acli_sha256}  /tmp/acli.tar.gz" | sha256sum -c -; \
    mkdir -p /tmp/acli-extract; \
    tar -xzf /tmp/acli.tar.gz -C /tmp/acli-extract --strip-components=1; \
    install -m 0755 /tmp/acli-extract/acli /usr/local/bin/acli; \
    rm -rf /tmp/acli.tar.gz /tmp/acli-extract

# GitHub CLI (gh) - repo/PR/issue access for clankers. No login step needed:
# gh reads auth from the GH_TOKEN env var automatically on every invocation.
# GH_TOKEN is populated at sandbox-run time by Docker Sandbox's `github`
# service secret (a masked placeholder - the real token never enters the
# container), registered on the host via `sbx secret set github --command
# 'gh auth token'` (see sbx/build.sh).
ARG GH_VERSION=2.103.3
RUN set -eux; \
    arch="$(dpkg --print-architecture)"; \
    case "$arch" in \
      amd64) gh_arch=amd64; gh_sha256=4c806978ffce1cec70853302a56d70ac6da4f19bae7adca4e1a8ab00633dd91d ;; \
      arm64) gh_arch=arm64; gh_sha256=ee32df2323c8847f5fac6cb6b4b69ca75828e9329a8f22f677021f7b3306ce63 ;; \
      *) echo "unsupported architecture for gh: $arch" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${gh_arch}.tar.gz" -o /tmp/gh.tar.gz; \
    echo "${gh_sha256}  /tmp/gh.tar.gz" | sha256sum -c -; \
    mkdir -p /tmp/gh-extract; \
    tar -xzf /tmp/gh.tar.gz -C /tmp/gh-extract --strip-components=1; \
    install -m 0755 /tmp/gh-extract/bin/gh /usr/local/bin/gh; \
    rm -rf /tmp/gh.tar.gz /tmp/gh-extract

USER agent

# agent-local npm "global" installs
RUN mkdir -p "$HOME/.npm-global" \
  && npm config set prefix "$HOME/.npm-global" \
  && printf '\n# npm user-global prefix\nexport PATH="$HOME/.npm-global/bin:$PATH"\n' >> ~/.bashrc \
  && npm install -g --ignore-scripts @earendil-works/pi-coding-agent@latest

# Personal pi config: skills, extensions, prompts, settings.
# Excludes node_modules/auth.json/trust.json/bin/sessions - see .dockerignore.
COPY --chown=agent:agent .pi/ /home/agent/.pi/

# Reinstall npm-based extensions/skills for this platform (Linux)
RUN cd /home/agent/.pi/agent/npm \
  && npm ci --ignore-scripts || npm install --ignore-scripts

# acli auto-login (sourced before the pi auto-launch, so login happens first)
COPY --chown=agent:agent sbx/acli-autologin.sh /home/agent/.acli-autologin.sh
RUN chmod +x ~/.acli-autologin.sh \
  && printf '\n# Auto-login to Jira via acli (masked secret, see sbx/acli-autologin.sh)\nsource ~/.acli-autologin.sh\n' >> ~/.bashrc

RUN printf '\n# Auto-launch pi coding agent in interactive shells\nif [[ $- == *i* ]] && command -v pi &> /dev/null; then\n    exec pi\nfi\n' >> ~/.bashrc
