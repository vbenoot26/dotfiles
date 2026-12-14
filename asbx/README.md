# copilot-sbx

AI coding agents in Docker Sandboxes, one sandbox per repo and harness
(`copilot` and `pi`).

Each sandbox (`<harness>-<repo>`) works on a private clone of its repo and has
read-only access to all other repos. GitHub is read-only for it: it can
clone and fetch (e.g. private Go modules), but it can't push or write through
the GitHub API.

## Layout

- `../repos.yaml` (dotty root, shared with wezterm): the list of repos (`url`, optional `path`, default `<root>/<name>`).
  Missing ones are cloned by `./asbx sync`.
- `shared/`: used by every harness, mounted read-only into every sandbox.
  - `base.sbxenv.yaml`: memory, `github` secret, kits, lockdown, git hook setup.
  - `kits/go/`: installs `gopls`, `golangci-lint` and `just`, sets up private
    module access and native-arch testcontainers (Go itself is in the image).
  - `scripts/notify.sh`: agent hook that shows a macOS notification via OSC 9
    on the attached terminal (WezTerm needs notification permission in macOS).
  - `scripts/prepare-repo.sh`: runs once per new sandbox; builds the repo's
    custom linter (`preparelint`) and mocks (`mocks`) if it has those recipes.
  - `lsp.yaml`: language servers; rendered per harness.
  - `skills/<name>/SKILL.md`: agent skills, shared by all harnesses. Files are
    Go templates filled from `repos.yaml` (e.g. `{{range .Repos}}`). The
    global `sbx skills` store is turned off for these sandboxes.
  - `workflow.md`: the agent's rules (branch workflow, sandbox limits).
    Edit this one; it's rendered per harness.
  - `hooks/pre-commit`: only allows commits on `agent/*` branches.
  - `hooks/commit-msg`: strips `Co-authored-by:` trailers.
- `harnesses/<name>/`: agent-specific bits.
  - `sbxenv.yaml`: agent, secrets, how it finds the instructions.
  - `harness.yaml`: how `workflow.md`, `lsp.yaml`, `skills/` and `hooks/` are
    rendered for this agent and where the agent reads them.
  - `hooks/`: agent hook configs (templates, `{{.Shared}}` = `shared/`). For
    copilot: notify on questions, permission prompts, errors and end of turn.
    For pi: a single `asbx-notify.ts` extension, notify at end of turn only
    (see "The `pi` harness" below).
- `scripts/lockdown.sh`: network deny rules (push, SSH, API writes), run once
  per new sandbox.
- `projects/`, `generated/`: written by `./asbx sync`, gitignored.

## One-time host setup

Needs `sbx` (`brew install docker/tap/sbx`, then `sbx login`), `gh` logged in
(`gh auth login`, used for the sandbox tokens), `go` and `just`.

    sbx settings set ssh.agentForwardingEnabled false   # don't forward SSH keys (global)
    sbx settings set env.rememberHostCommands true      # approve the plan once, not every run
    sbx daemon restart                                  # stops all running sandboxes

Done automatically per sandbox, no action needed:

- secrets (`github`, plus e.g. `copilot`) from `gh auth token`, scoped to the sandbox
- deny rules from `scripts/lockdown.sh`, scoped to the sandbox (`sbx policy ls <harness>-<repo>`)
- a `sandbox-<harness>-<repo>` git remote in the host repo, removed by `./asbx rm`

## Usage

- `just build`: builds the `./asbx` tool (rerun after editing `main.go`).
- `./asbx sync`: clones missing repos, generates `generated/` and
  `projects/` for all harnesses, and (for harnesses that declare `image:`,
  currently `pi`) rebuilds and `sbx template load`s their custom image.
  Nothing else writes these files.
- `./asbx run <repo> [--harness NAME]`: create if needed, then attach
  (`create`, `plan`, `rm` also work). Default harness is `copilot`.
  `run`, `create` and `plan` refuse to start if `repos.yaml`, `shared/` or
  `harnesses/` changed since the last sync. `rm` always works.
  `./asbx` with no arguments lists the repos and harnesses and whether a sync
  is needed.

After editing:

| You edit | Then |
|---|---|
| `workflow.md`, `lsp.yaml`, skills, git hooks, agent hook files | `./asbx sync`; applies to the next agent session |
| `env` in a sbxenv file | `./asbx sync`; applies on the next `./asbx run` |
| `../repos.yaml`, kits, other sbxenv settings, adding `hooks:` to a harness | `./asbx sync`, then recreate (`./asbx rm <repo>`, `./asbx run <repo>`) |
| `sbx/Dockerfile` (pi's image) | `./asbx sync` rebuilds and loads it; recreate (`./asbx rm <repo>`, `./asbx run <repo>`) to pick it up in a running sandbox |
| `main.go` | `just build` |

## The `pi` harness

`pi` runs the [pi coding agent](https://github.com/earendil-works/pi) via
sbx's built-in `shell` agent on a custom image (`sbx-shell-pi:local`, built
from `../sbx/Dockerfile`, which bakes in your real `~/.pi/agent` config -
skills, extensions, prompts, `AGENTS.md`, `settings.json`). It differs from
`copilot` in a few ways:

- **Additive config, not a dedicated store.** Copilot's `skills:`/`hooks:`
  symlink a whole directory that's otherwise empty
  (`~/.agents/skills`, `~/.copilot/hooks`). pi's `~/.pi/agent/skills` and
  `~/.pi/agent/extensions` already hold your real personal content, so this
  harness links each generated entry in individually (`skills: { merge:
  true }`, `hooks: { merge: true }` in `harnesses/pi/harness.yaml`) and never
  deletes or replaces those directories.
- **No LSP config.** pi has no native per-sandbox LSP config format, so
  `harnesses/pi/harness.yaml` has no `lsp:` section.
- **Instructions via `APPEND_SYSTEM.md`.** `shared/workflow.md` is rendered
  to `~/.pi/agent/APPEND_SYSTEM.md`, which pi *adds* to its system prompt
  (it doesn't replace pi's own prompt).
- **Notifications via a tiny extension**, not a hooks config file:
  `harnesses/pi/hooks/asbx-notify.ts` calls `shared/scripts/notify.sh` on
  pi's `agent_settled` event (end of turn, idle). pi has no documented
  extension-level error event, so unlike copilot there's no error
  notification for this harness.
- **Image rebuilt on every `./asbx sync`.** Unlike `sbx/build.sh` (which you
  run manually for the standalone `shell` sandbox), `./asbx sync` always
  rebuilds `sbx-shell-pi:local` from `sbx/Dockerfile` and `sbx template
  load`s it, so the image is never stale. Both use the exact same Dockerfile
  and tag.
- **Auth is still manual OAuth.** `sbx/build.sh`'s auth note applies here
  unchanged: Copilot-model credentials are OAuth-based and `auth.json` is
  excluded from the image on purpose, so run `/login` inside the sandbox
  once per sandbox instance; reattaching to the same sandbox later keeps the
  credential. This is not automated by asbx.

## Branch workflow

- "Implement X": the agent fetches your `main` (or a branch you name, or
  "my current branch") as `host/<branch>`, creates `agent/<description>` from
  it and commits there.
- "Look at my current branch" / "review nova-1092": the agent fetches it as
  `host/<branch>` and reviews it against `host/main` without committing.
  Commit your work first; uncommitted changes aren't visible to it.

Review the agent's branches (from the repo's host checkout):

    git fetch sandbox-copilot-<repo>
    git diff main..sandbox-copilot-<repo>/agent/<description>

Removing a sandbox keeps its branches on the host under
`refs/sandboxes/<sandbox>/`. Don't `git fetch --prune` the sandbox remote:
it also prunes those saved refs.
