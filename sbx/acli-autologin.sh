#!/usr/bin/env bash
# Sourced from ~/.bashrc inside the sandbox.
#
# Attempts a non-interactive `acli jira auth login` using a token that's
# been injected via Docker Sandbox's masked-secret mechanism
# (see sbx/build.sh / sbx secret set-custom). The env var below never holds
# the real token inside the sandbox - only a generated placeholder. acli
# sends that placeholder to Jira; the host-side proxy swaps in the real
# value on the way out, so the real secret never actually enters this
# container.
#
# Required env vars (set via `sbx run -e ...` or a persistent env file):
#   ATLASSIAN_SITE          e.g. yourcompany.atlassian.net
#   ATLASSIAN_EMAIL         the Atlassian account email tied to the token
#   ATLASSIAN_API_TOKEN     the masked placeholder (NOT a real secret)
#
# Only runs for interactive shells, only if acli is present, and only if
# there isn't already an authenticated session (e.g. after reattaching to
# a sandbox that logged in earlier).
if [[ $- == *i* ]] && command -v acli &> /dev/null; then
  if ! acli jira auth status &> /dev/null; then
    if [[ -n "${ATLASSIAN_SITE:-}" && -n "${ATLASSIAN_EMAIL:-}" && -n "${ATLASSIAN_API_TOKEN:-}" ]]; then
      if printf '%s' "${ATLASSIAN_API_TOKEN}" | acli jira auth login --site "${ATLASSIAN_SITE}" --email "${ATLASSIAN_EMAIL}" --token &> /dev/null; then
        echo "acli: authenticated Jira session established"
      else
        echo "acli: automatic Jira login failed - check ATLASSIAN_SITE / ATLASSIAN_EMAIL / ATLASSIAN_API_TOKEN"
      fi
    fi
  fi
fi

# Scrub these from the shell's environment once consumed, so nothing started
# afterward (including an agent process that `exec`s into this shell) can
# read them via env/printenv. acli itself keeps whatever it needs in its own
# credential store, independent of these vars.
unset ATLASSIAN_SITE ATLASSIAN_EMAIL ATLASSIAN_API_TOKEN
