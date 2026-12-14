#!/usr/bin/env bash
# Build (and optionally run) the custom sbx-pi image with your personal
# ~/.pi config baked in.
#
# Usage:
#   sbx/build.sh                 # just build
#   sbx/build.sh run [PROJECT]   # build and launch sbx
#
# Auth note (GitHub Copilot): auth.json is excluded from the image on
# purpose (see .dockerignore). Copilot credentials are OAuth-based, so
# don't try to inject them via env var - just run `/login` inside the
# sandbox once per sandbox instance; reattaching to the same sandbox later
# (`sbx ls` / `sbx run [sandbox]`) keeps the credential.
#
# Other providers with simple static API keys can be exported before
# running and passed in via `sbx secret` or the env-var mechanism documented
# at https://docs.docker.com/ai/sandboxes/faq/#how-do-i-set-custom-environment-variables-inside-a-sandbox

set -euo pipefail

# One-time (idempotent): register GitHub auth as a dynamic secret, resolved
# from the host's already-authenticated `gh` CLI session. Sandboxes see a
# masked placeholder in $GH_TOKEN; Docker Sandbox's proxy swaps in the real
# token only for requests to GitHub's hosts - the real token never enters
# the container. Re-running this is harmless (sbx secret set overwrites).
if command -v gh &>/dev/null && gh auth token &>/dev/null; then
  sbx secret set github --command 'gh auth token' --no-verify >/dev/null \
    || echo "warning: failed to register 'github' sbx secret - gh inside sandboxes may not authenticate" >&2
fi

# asbx (../asbx) rebuilds and `sbx template load`s this exact image (same
# Dockerfile, same tag) automatically on every `./asbx sync`, for its own
# per-repo pi sandboxes - see harnesses/pi/harness.yaml's `image:` section
# and main.go's buildImage(). This script stays standalone for `sbx/build.sh
# run` (ad hoc, outside asbx); keep the two in sync if either changes.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE_TAG="sbx-shell-pi:local"

cd "$REPO_ROOT"
docker build -f sbx/Dockerfile -t "$IMAGE_TAG" .

# sbx's sandboxd runtime has its own image store, separate from the regular
# `docker images` store. A plain `sbx run -t <local-image>` tries to PULL that
# tag from a registry (and 403s, since it doesn't exist remotely) unless the
# image has been loaded into sandboxd's store first.
TAR_PATH="$(mktemp -t sbx-shell-pi-XXXXXX.tar)"
trap 'rm -f "$TAR_PATH"' EXIT
docker save "$IMAGE_TAG" -o "$TAR_PATH"
sbx template load "$TAR_PATH"

if [[ "${1:-}" == "run" ]]; then
  shift
  sbx run -t "$IMAGE_TAG" --pull never shell "$@"
fi
