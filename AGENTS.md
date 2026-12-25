# AGENTS.md

Practical guidance for AI agents and other automated contributors in this repository.

## Purpose

This repository is a **chezmoi-based dotfiles setup** with Ansible bootstrap and shell/WM configuration.
The goal is safe, minimal, and idempotent changes.

## Core principles

1. **Keep changes minimal**
   - Make small, focused patches.
   - Do not restructure files or move things unless required.
2. **Fix root causes**
   - When something is broken, correct the source of the issue instead of layering workarounds.
3. **Preserve style**
   - Follow existing patterns in YAML, shell, Lua, and config files.
   - Avoid introducing new tools/frameworks without clear need.
4. **Prioritize idempotency**
   - Ansible tasks and install scripts must remain safe to run repeatedly.
5. **Write code for humans first**
   - Prefer clear over clever: descriptive names, small single-purpose functions,
     and named constants instead of magic numbers or raw escape codes.
   - Comments explain *why* (a non-obvious constraint or workaround), not *what*
     the next line does.
   - A reader unfamiliar with the file should be able to follow it top to bottom.

## Repository-specific rules

### Chezmoi

- Edit **source files in this repo**, not generated target files in `$HOME`.
- Respect chezmoi naming conventions (`dot_`, `private_`, `executable_`, `.tmpl`).
- For templates, keep compatibility with current variables and defaults.
- `chezmoi apply`/`chezmoi diff` take the **target path** (under `$HOME`), never the
  source path in this repo — `chezmoi apply private_dot_config/fish/functions/foo.fish`
  fails with "not managed". Convert with `chezmoi target-path <source-path>`, or just
  apply the equivalent `$HOME` path directly, e.g.
  `chezmoi apply ~/.config/fish/functions/foo.fish`.
- Prefer applying a **scoped target path** over a bare `chezmoi apply` — a bare apply
  re-applies every managed file, which can revert unrelated in-progress edits elsewhere
  in `$HOME`.
- Claude's global settings use `dot_claude/modify_settings.json` to merge defaults
  from `.chezmoitemplates/claude-settings.json` into `~/.claude/settings.json`.
  Existing local values win, including arrays; do not replace this with a fully
  managed settings file or use `chezmoi re-add` on it. Change shared defaults in
  the defaults file; they only fill missing keys on existing machines.
- Coding agents run inside cplt. `cplt-claude` (`dot_local/bin/executable_cplt-claude`)
  launches Claude with its own Bash sandbox off, since bubblewrap cannot nest inside cplt.
  Launchers (herdr bindings, `new-worktree`) should go through it or `cplt --agent copilot`.
- Firefox rewrites `~/.config/mozilla/firefox/profiles.ini` at runtime, so its source is
  a modify template (`modify_profiles.ini`) that only enforces "`main` is the default
  profile and every `[Install<hash>]` section opens it", passing everything else
  through. Never hardcode an install hash: it comes from Firefox's install path and
  differs per distro. Do not `chezmoi re-add` the live file.

### Personal agent skills (`dot_agents/skills/`)

- Keep reusable personal workflows in `dot_agents/skills/<name>/SKILL.md`, deployed to
  `~/.agents/skills/`. Keep project-specific instructions in the project's `AGENTS.md`.
- Keep skill directories non-exact so independently installed skills can coexist.
- Sandbox users must expose the skill directory (and any symlink targets) read-only.

### Ansible (`dot_bootstrap/`)

- Keep tasks declarative and idempotent.
- The bootstrap script excludes Python virtual environments from PATH to use the
  provisioned Ansible; keep the repository's uv lint environment separate.
- Place new tasks in the most relevant existing role/task files.
- `run_onchange_02_install.sh.tmpl` runs only the roles whose files changed, via
  `--tags <role>`. A new role must be added to `setup.yml` with a tag matching its
  name **and** to the `roles=(...)` list in that script.
- Role `tasks/main.yml` files use `import_tasks` (static), not `include_tasks`, so
  role tags reach every task. Dynamic includes would be skipped under `--tags`.
- Keep distro-specific logic in the appropriate distro-specific files.
- Pin upstream versions in a `<name>_version` var with a
  `# renovate: datasource=<datasource> depName=<dep>` comment on the line above,
  so Renovate (`.github/renovate.json5`) can bump them.
- Package updates (dnf/apt, Homebrew formulae, Flatpak) are handled by
  `topgrade` (installed via the Homebrew role, configured at
  `private_dot_config/topgrade.toml`, scoped via its `only` list to just those
  three), not a bespoke playbook — see `sysup` in `abbr.fish`.
  `dot_bootstrap/update-signal.yml` remains a separate playbook for the Signal
  Desktop AppImage refresh, since that's bespoke GPG-verified download logic
  topgrade has no step for.

### Shell/scripts (`scripts/`, `private_dot_config/**/scripts/`)

- Match the shell style already used in each file (POSIX/Bash/Fish).
- Do not remove `executable_` prefixes or rename scripts without a clear reason.
- Avoid introducing interactive behavior in scripts used by status bars/hooks.
- **Long-running sway helpers belong in a systemd user unit**, not in
  `exec_always "pkill -f <name>; <name>"`. sway runs `exec_always` through
  `sh -c "<the whole string>"`, so that shell's own argv matches the pkill
  pattern and it kills itself before reaching the `;` — a watcher started that
  way never runs. See `private_dot_config/systemd/user/sway-output-watch.service`.
- When subscribing with `swaymsg -t subscribe`, pass `--monitor`. Without it
  swaymsg exits after the first event and the script silently dies.

### Terminal/shell environment

- The user's interactive shell is **fish**. All commands suggested or run in the terminal must be fish-compliant.
- Do not use Bash-only syntax (e.g. `[[ ]]`, `export VAR=val`, `$(...)` in assignments) when writing commands to run interactively.
- Use fish syntax: `set VAR val`, `string` builtins, `(command)` substitution, etc.

### Device-specific config

The following files embed hardware identifiers and must reflect the current machine's hardware:

- `private_dot_config/kanshi/config` — monitor identifiers in profile names and `output` directives. Most desks are covered by per-family glob profiles (`"Samsung Electric Company LS49C95xU *"`) and a final `fallback-docked` catch-all, so a new monitor usually needs no profile at all. kanshi takes the **first** matching profile, so order matters: specific desks → family globs → `fallback-docked` last.
- `private_dot_config/sway/config` — touchpad input IDs. (The wallpaper is not device-specific:
  `sway/scripts/set-wallpaper.sh` picks one per output by aspect ratio at runtime, from
  `~/Pictures/wallpapers/<mode>/<bucket>/`, so a new display needs no config change.)
- `dot_var/app/hu.irl.cameractrls/` — camera device identifiers encoded in filenames
- `private_dot_config/ollama/compose.yaml` — Ollama ROCm image and host `video`/`render` GIDs for the AMD GPU (also runs the Open WebUI frontend)

When any hardware changes (displays, input devices, peripherals, cameras), update the relevant files above and keep this list and the matching section in [readme.md](readme.md) accurate.

### Documentation (`readme.md`, `AGENTS.md`)

- Keep [readme.md](readme.md) up-to-date when making significant changes to the repository structure or configuration.
- Document new roles, major features, or configuration sections in the readme.
- Maintain accuracy of any setup or usage instructions.
- Update [AGENTS.md](AGENTS.md) when core functionality changes: new repository conventions, renamed/reorganised directories, new tooling or shells, or changes to validation steps.

### Cleanup

- Before handoff, remove task-created scratch files, experiments, generated artifacts, dependencies, or code that is no longer needed.
- Before removing an existing managed file, check its references and call sites, then choose the operation that matches the intended target state:
  - To stop managing a file but leave it in the destination, use `chezmoi forget <target-path>`.
  - To stop managing and remove it from the destination, do it **declaratively** so every machine converges on `chezmoi apply`: `git rm` the source file and add its target path (relative to `$HOME`, globs and templates allowed) to `.chezmoiremove` in the same commit. Alternatively, rename the source entry with a `remove_` prefix (e.g. `dot_config/remove_old-app`) if the installed chezmoi supports it. Avoid `chezmoi destroy` — it only removes the target on the current machine. Once all machines have applied the removal, the `.chezmoiremove` entry can be dropped.
  - Use destination paths (for example, `~/.config/app/config`), not source paths in this repository. Check `git status` and the diff afterward so the source-state change is intentional.
- `.chezmoiignore` is not a cleanup tool. Ignoring a path leaves both the source file in this repo and the target file in `$HOME` untouched; it only stops chezmoi from applying it. Use `forget` or `.chezmoiremove` for unused files instead of ignoring them.
  - Use `.chezmoiignore` only for repo-only files (`AGENTS.md`, `readme.md`, `docs/`), files generated at runtime that chezmoi must not overwrite (e.g. `.config/swaync/palette.css`), or OS/host-conditional exclusions via template.
  - Patterns are **target paths** relative to `$HOME` (`.config/foo`), not source names (`private_dot_config/foo`).
  - When removing a managed file or the thing that generated an ignored file, also drop its now-stale `.chezmoiignore` entry. Verify with `chezmoi ignored` and `chezmoi managed`.
- Preserve intentional outputs, tests, and documentation.
- Do not delete pre-existing or untracked user changes as cleanup. Limit removals to artifacts created for the current task unless explicitly asked otherwise.

## Security and secrets

- **Never** commit tokens, passwords, or API keys in plain text.
- Use `.tmpl`, environment variables, or chezmoi encryption for sensitive values.
- Do not log secrets in scripts or playbooks.

## Validation before handoff

Run relevant lightweight checks based on changed files:

```bash
chezmoi diff
chezmoi apply --dry-run
uv run ansible-lint dot_bootstrap/setup.yml
```

`just validate` runs all of the above; `just --list` shows the other recipes
(`apply <source-path>`, `role <name>`, ...). The chezmoi recipes use the checkout they
run from, except `untry`.

Lint tooling (`ansible-lint`, `yamllint`) is pinned via uv in `pyproject.toml`;
run `uv sync` once to create `.venv`. Config lives in `.ansible-lint` and `.yamllint`.

For shell changes, run `shellcheck` (and `shfmt -d`); for Python scripts, `ruff check`.

Inside cplt, most of `$HOME` is unreadable, so `chezmoi diff` and
`chezmoi apply --dry-run` cannot give meaningful results there; run the lint
steps and leave the chezmoi checks to the user.

### Testing a worktree on the live machine

`$HOME` is a single shared test slot: deploy one branch at a time, with the main
checkout (`~/.local/share/chezmoi`) as the rollback. Agents in cplt edit and lint; the
user deploys from a normal pane, in the worktree:

```fish
just diff
just try private_dot_config/waybar      # scoped apply from this worktree
systemctl --user restart waybar         # scoped applies skip the run_onchange scripts
just untry private_dot_config/waybar    # re-apply the path from the main checkout
```

- Plain `chezmoi` always reads the main checkout. Use the `just` recipes, or pass
  `--source`, to test a worktree.
- Never run a bare apply from a worktree: it can trigger the bootstrap, and it points
  the nvim lockfile symlinks at a directory that will be deleted.
- `just untry` does not remove files that exist only on the branch; delete those by hand.
- For Ansible roles, run `just try dot_bootstrap`, then `just role <name> --check --diff`
  before `just role <name>`. `just untry dot_bootstrap` restores the playbook, not the
  system changes it made.
- Test fresh installs and LUKS/TPM, udev or logind changes in a disposable VM.

## What to include in PRs or handoff notes

- What changed
- Why the change was needed
- How it was validated
- Any assumptions or limitations

## Avoid

- Adding unrequested “nice-to-have” features
- Upgrading unrelated dependencies as part of small fixes
- Touching unrelated files for formatting-only changes
