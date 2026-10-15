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

RUN printf '\n# Auto-launch pi coding agent in interactive shells\nif [[ $- == *i* ]] && command -v pi &> /dev/null; then\n    exec pi\nfi\n' >> ~/.bashrc
