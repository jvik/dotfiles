# Dotfiles

Personal, reproducible Linux (and macOS-friendly) workstation setup powered by:

* [chezmoi](https://www.chezmoi.io/) for dotfile management & templating
* [Ansible](https://www.ansible.com/) for bootstrapping packages & system state
* Modern tooling: Homebrew (Linuxbrew), LazyVim, WezTerm, sway/Wayland environment

> Goal: One command to bring a fresh machine to a comfortable, fully-configured environment.

---

## Quick Start

```bash
export GITHUB_USERNAME=jvik       # replace with your GitHub username (fork first!)
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply "$GITHUB_USERNAME"
```

That chezmoi command will:
1. Clone the dotfiles repo.
2. Apply tracked files into your home directory.
3. Run any `run_once_*` and `run_onchange_*` scripts (installs Ansible if missing).

Then run the bootstrap playbook (if not already done):

```bash
~/.local/share/chezmoi/run_install_02.sh   # executes ansible-playbook with privilege escalation prompt
```

The install script defaults to `ANSIBLE_VERBOSITY=1` for extra task output. For deeper troubleshooting, increase it temporarily:

```bash
ANSIBLE_VERBOSITY=2 ~/.local/share/chezmoi/run_install_02.sh
ANSIBLE_VERBOSITY=3 ~/.local/share/chezmoi/run_install_02.sh
```

You can re-run safely; tasks are idempotent.

`chezmoi apply` only re-runs the playbook when something in `dot_bootstrap/` changed, and then only
the roles whose files changed (each role is tagged with its own name in `setup.yml`). Per-role hashes
from the last successful run are kept in `~/.local/state/bootstrap/hashes`. A change to `setup.yml` or
`vars.yml` or `collections/requirements.yml`, a missing state file, or `BOOTSTRAP_ALL=1` runs every role. The `bootstrap` abbr always
runs the full playbook.

---

## Requirements

Minimal before first run:

* curl & git (for initial chezmoi installer)
* A POSIX shell (bash)
* sudo access (for package installs)

Automatically handled / installed:

* Ansible (via `run_once_01_install_ansible.sh` for Fedora. Other distros are not tested, but Ubuntu/Debian will likely work.)
* Homebrew (Linuxbrew) if not present (installed by Ansible playbook)

---

## Ansible Bootstrapping

Playbook: `dot_bootstrap/setup.yml`

Automatically executed by chezmoi.

The install script installs the pinned `community.general` and `ansible.posix` collections
from `dot_bootstrap/collections/requirements.yml` before parsing the playbook. It excludes
Python virtual environments from its PATH so it uses the provisioned Ansible rather than
the repository's lint-only `.venv`; installed collections are reused. For a manual
playbook run, install them first with
`ansible-galaxy collection install -r ~/.bootstrap/collections/requirements.yml`.

Key tasks:
* Install base packages (fd-find, tree, flatpak, ansible-lint, htop, blueman, wezterm etc.)
* Sway stack install (sway, waybar, fuzzel, SwayNotificationCenter, wdisplays, lxpolkit)
* Flatpak application installation
* Set login shell to fish for user
* Install Homebrew (if missing) and package set.
* Install fonts via Homebrew casks

Template vars file created at `~/.bootstrap/vars.yml` from `vars.yml.tmpl`.

Dry run / lint (optional):

```bash
just setup
just lint
ansible-playbook -i localhost, -c local --check ~/.bootstrap/setup.yml
```

---

## Neovim (LazyVim)

Neovim loads via `private_dot_config/nvim/init.lua` which bootstraps LazyVim with plugins in `lua/plugins/` (examples: colorscheme, hop, tmux navigator). Customize by adding plugin specification files under `lua/plugins/` or editing `lua/config/` (options, keymaps, autocmds).

Update plugins:

```bash
nvim +Lazy sync +qall
```

Style formatting controlled via `stylua.toml`.

---

## Wayland / WM Stack

Sway is the window manager. Configuration lives under:
* `private_dot_config/sway/config` — main sway config and color schemes
* `private_dot_config/waybar/` — status bar config & style
* `private_dot_config/swaync/` — notifications
* `private_dot_config/fuzzel/` — launcher

Lock script: `private_dot_config/sway/lockman.sh`.

Keyboard shortcut overlay: `$mod+?` opens a searchable fuzzel palette of every keybinding, built by `scripts/sway-shortcuts.sh` parsing the live sway config (including `include`d files) at invocation time — there is no cheatsheet file to keep in sync. Bindings are grouped by the `##` section headers already in the config, mode bindings are shown prefixed with the key that enters the mode (`$mod+p → r`), and selecting an entry runs it via `swaymsg`. Descriptions are derived from the sway command; to override one, put a `#: some description` comment on the line directly above the `bindsym` (sway ignores it). Run `scripts/sway-shortcuts.sh --dump` to inspect the parsed rows without opening the overlay.

Network management: clicking the wlan tile in waybar (or the network icon in the swaync quick actions) opens [`networkmanager_dmenu`](https://github.com/firecat53/networkmanager-dmenu) via fuzzel — lists APs with signal strength, connects/forgets networks, and includes a "Rescan WiFi Networks" action (unlike `nmtui`). Installed by the `extras` Ansible role; configured at `private_dot_config/networkmanager-dmenu/config.ini`.

Screenshots: `$mod+p` / `Print` freezes the screen with [`wayfreeze`](https://github.com/Jappie3/wayfreeze) and opens a sway mode to pick region/full/window capture (`r`/`f`/`w`) — see `scripts/satty-screenshot.sh`. The frozen overlay ensures the capture matches what was on screen when the shortcut was pressed, not whatever's on screen once you finish selecting. Since satty is a plain xdg-toplevel and sway renders it behind a fullscreen window, the script drops fullscreen on the focused workspace once the capture is on disk and restores it when satty exits. Installed by the `extras` Ansible role.

---

## Device-Specific Configuration

Some files contain hardware identifiers or device settings tied to specific machines. Review and update these when setting up on new hardware:

- **`private_dot_config/kanshi/config`** — Display profiles. Per-family glob profiles (`"Samsung Electric Company LS49C95xU *"`) cover most desks and a final `fallback-docked` catch-all handles anything unrecognised, so a new monitor usually needs no profile at all. Add one only when a desk needs different geometry, with `scripts/kanshi-append-config.sh` (which inserts before the catch-all) or by editing directly. kanshi takes the first matching profile, so `fallback-docked` must stay last.
- **`private_dot_config/sway/config`** — Touchpad input device IDs (e.g. `input "1739:52839:SYNA8018:00_06CB:CE67_Touchpad"`). The wallpaper is no longer device-specific: `set-wallpaper.sh` picks per output by aspect ratio at runtime, so new displays need no config change.
- **`dot_var/app/hu.irl.cameractrls/`** — Camera control settings with PCI/USB device identifiers encoded in the filenames.
- **`private_dot_config/ollama/compose.yaml`** — Docker Compose setup for [Ollama](https://ollama.com) using the `ollama/ollama:rocm` image for the AMD Radeon RX 9070 (gfx1201). Passes through `/dev/kfd` and `/dev/dri` and adds the host's numeric `video`/`render` GIDs (`getent group video render`). Models live in the `ollama` Docker volume; the API is bound to `127.0.0.1:11434` and the context window is raised to 16k via `OLLAMA_CONTEXT_LENGTH` (the default 4k is too small for coding agents). VS Code's Copilot Chat connects to it through *Manage Models → Ollama* (default endpoint `http://localhost:11434`). [Open WebUI](https://github.com/open-webui/open-webui) is included as the GUI at <http://localhost:3000> (data in the `open-webui` volume; the first account created becomes admin). Start with `docker compose -f ~/.config/ollama/compose.yaml up -d`, then e.g. `docker exec -it ollama ollama run llama3.2`. Requires the native `ollama.service` to be disabled (same port). For NVIDIA/Intel/CPU-only hardware, change the image and device settings.

---

## Updating & Maintaining

Common chezmoi commands:

```bash
chezmoi diff              # See pending changes
chezmoi edit <file>       # Edit a managed file in $EDITOR
chezmoi apply             # Apply all changes
chezmoi update            # Pull latest from origin (dotfiles repo)
```

Regenerate templates after editing vars:

```bash
chezmoi apply ~/.bootstrap/vars.yml.tmpl
```

Re-run provisioning:

```bash
~/.local/share/chezmoi/run_install_02.sh
```

Update packages (dnf/apt, Homebrew formulae, Flatpak) via
[topgrade](https://github.com/topgrade-rs/topgrade), installed by the Homebrew role
and configured at `private_dot_config/topgrade.toml` (→ `~/.config/topgrade.toml`):

```bash
sysup          # topgrade
sysup-check    # topgrade --dry-run
```

The Signal Desktop AppImage (GPG-verified download, outside topgrade's scope) has
its own playbook:

```bash
sysup-signal   # ansible-playbook ~/.bootstrap/update-signal.yml
```

Scan everything installed for known vulnerabilities with
[syft](https://github.com/anchore/syft) + [grype](https://github.com/anchore/grype)
(both installed by the packages role via Homebrew). `scripts/vuln-scan.sh` builds one
SBOM per install root — the OS package DB under `/` (dnf/apt), the Homebrew prefix
(formulae and global npm), `~/.local/share/uv`, mise installs, `~/.cargo/bin`,
`~/go/bin`, `~/.local/bin` — and matches them against a single grype DB update.
Flatpaks are not covered.

The output is an action list with one row per package that *shipped* vulnerable code
(`rpm:darkman`, `brew:ctop`, `npm:@google/gemini-cli`, `snap:core24`, `mise:kubectl@1.36.5`,
...), worst first, with the command that fixes it. For rpm and brew it checks whether an
update is actually available, so "no distro update yet" means there is nothing to do but
wait. `NEW` counts findings that weren't in the previous run; that column is what to look
at on a routine run.

```bash
just vuln-scan                  # scan everything, print the action list
just vuln-scan --only-fixed     # only vulnerabilities with a released fix
just vuln-scan --fail-on high   # non-zero exit if anything High or worse is found
just vuln-report                # re-print the latest action list without scanning
```

Routine: `sysup` first, then `just vuln-scan`. Work through the rows whose action is a
command (or remove the package if unused), and either wait on "no ... update yet" rows or
accept them with an ignore rule (with a `reason`) in
`private_dot_config/vuln-scan/grype.yaml` (→ `~/.config/vuln-scan/grype.yaml`, used only
by this script). The last 4 runs are kept under `~/.local/state/vuln-scan/<timestamp>/`
(`latest` symlink); `findings.tsv` there has one line per finding for drilling into an
owner: `grep -F 'brew:ctop' ~/.local/state/vuln-scan/latest/findings.tsv`.

---

## Customization Tips

* Add new packages: edit `dot_bootstrap/setup.yml` (group by function; keep idempotent).
* Add secrets: use chezmoi encryption (`age` or `gpg`) and keep them out of public repo. Prefer `.tmpl` with environment lookups instead of committing raw secrets.
* Extend fish: add functions under `private_dot_config/fish/functions/`.
* Override local-only settings: create `private_dot_config/fish/local.fish` (see `local.fish.example`). chezmoi can ignore or manage with encryption.

### Wallpaper

Wallpapers are chosen **per output, by aspect ratio**, and follow darkman. A single image cannot
serve this hardware — the office desks are 32:9 (5120x1440, 3840x1080), home is 21:9 (3840x1600)
and the laptop panel is 16:10 (1920x1200) — because sway's `fill` covers the output and crops the
rest, so a 16:9 source loses the vertical middle 50% on an ultrawide.

Images live outside the repo at:

```
~/Pictures/wallpapers/<dark|light>/<standard|wide|ultrawide>/
```

Buckets are by aspect ratio: `>= 3.0` → `ultrawide`, `>= 2.0` → `wide`, else `standard`.

Populate them with:

```bash
~/scripts/generate-wallpapers.sh      # FORCE=1 to regenerate
```

Everything is **generated, not downloaded** — 27 files, ~3.6MB, a couple of seconds. Each preset is
rendered once per bucket at that bucket's native resolution, so every output gets an exact fit and
nothing is ever cropped. There is no source repo to curate and no photography: stock wallpapers
either fought the theme or turned out to be novelty images wearing a gruvbox palette.

The presets deliberately **complement gruvbox rather than reproduce it.** Filling the desktop with
the same warm ochres as the chrome makes the whole screen one muddy yellow-brown; these sit on the
cool side so the warm `#ebdbb2` text and `#fabd2f` accents read as accents against them:

| Mode | Presets |
|---|---|
| dark | `abyss` teal→indigo, `nocturne` plum→navy, `tide` teal→blue, `ultra` indigo→teal, `moss` green→teal |
| light | `haze`, `mist`, `glacier`, `bloom` — pale blue/lilac, cool against the `#fbf1c7` chrome |

Each is a four-corner bilinear mesh rather than a two-stop ramp, so the colour travels across the
frame instead of banding in one direction — which is what stops a 5120px-wide background reading as
a flat field. Faint Gaussian noise dithers it: these ramps span only ~20 8-bit levels, so over 1440
rows they band visibly without it. Output is JPEG q92 — at 5120x1440 that is ~200KB and 0.3s, versus
6.2MB and 12s as 8-bit PNG (32MB at PNG's default 16-bit depth), and noise does not compress
losslessly.

Add your own images to any bucket and they join the rotation; the picker does not care where a file
came from, only which directory it is in. It never falls back to a *different* bucket — an empty
bucket yields a solid gruvbox colour instead, because borrowing a 16:10 image for a 32:9 output
would crop away more than half of it, which is the failure this whole arrangement exists to avoid.

`private_dot_config/sway/scripts/set-wallpaper.sh` does the picking and applying. It runs at sway
startup, from `on-output-change.sh` on every hotplug, and from the darkman `40-wallpaper` hook on
theme changes. `--print` emits `<output>\t<path>` without applying, which is how `lockman.sh` gives
swaylock one `-i <output>:<path>` per head. Selection is deterministic (hash of the output name), so
a hotplug or DPMS wake never reshuffles the desktop, and two heads never land on the same image.


---

## Shell

The interactive shell is fish (`private_dot_config/fish/`, documented in its own
[README](private_dot_config/fish/README.md)).

Shortcut picker: `ab` fuzzy-finds every abbreviation, alias and custom function and puts the
chosen **name** on the command line, so `<space>` expands it and you learn the shortcut rather
than just running the command — the terminal counterpart to `$mod+?` in sway. The list is built
from `abbr --show`, `alias` and `functions` at invocation time, so there is no cheatsheet file to
keep in sync; of the ~229 entries only ~65 come from `abbr.fish`, the rest from the
`lewisacidic/fish-git-abbr` plugin. fzf matches against the expansion as well as the name, so
`ab commit` finds `gcm`. Run `ab --dump` to inspect the parsed rows without opening the picker.

### Personal agent skills

Reusable personal skills live in `dot_agents/skills/` and deploy to `~/.agents/skills/`
for Codex discovery across repositories. `git-worktrees` covers isolated checkout setup,
working with shared Git metadata, validation, and cleanup that preserves unfinished work.
Invoke it with `$git-worktrees`, or let Codex select it for a matching request.

Edit skills in this repository and apply a scoped target, for example
`chezmoi apply ~/.agents/skills/git-worktrees`. The directory is non-exact so separately
installed skills can coexist. With `agent-sandbox`, expose it using
`--ro ~/.agents/skills`; other agents may also need configuration for skill discovery.

### Claude Code settings

Shared defaults live in `.chezmoitemplates/claude-settings.json`.
`dot_claude/modify_settings.json` uses chezmoi's modify-template support to fill
missing settings in `~/.claude/settings.json`, preserving changes made in Claude.
Existing local values win recursively, including `false`, `null`, and empty values;
arrays are replaced as a whole rather than combined. If nothing is missing, the
file is left byte-for-byte unchanged.

On a new machine, chezmoi installs all defaults. On an existing machine, changing
or removing a default in Git does not change an existing local value. To adopt a
changed default, remove that key from `~/.claude/settings.json` and run
`chezmoi apply ~/.claude/settings.json`. A deleted key that still has a repo default
will be restored on apply; use an explicit empty value where Claude supports it.
Do not `chezmoi re-add` this file: edit the defaults file directly to share a setting.

Claude's native `.claude/settings.local.json` is for overrides within one project;
it is not a global companion to `~/.claude/settings.json`.

### VS Code Insiders runtime arguments

`dot_vscode-insiders/modify_argv.json` manages only `password-store` in
`~/.vscode-insiders/argv.json`. It preserves settings written by VS Code, including
the machine's crash-reporter ID. When the password store is already correct, it
also preserves the original JSONC formatting and comments.

### Agent sandbox

`agent-sandbox` (`dot_local/bin/executable_agent-sandbox`) runs a coding agent inside
[bubblewrap](https://github.com/containers/bubblewrap), so `--dangerously-skip-permissions` /
`--allow-all-tools` can only damage the current project:

```fish
agent-sandbox claude --dangerously-skip-permissions
agent-sandbox copilot --allow-all-tools
agent-sandbox codex
```

The fish abbreviations `asclaude`, `ascopilot`, and `ascodex` expand to
`agent-sandbox claude`, `agent-sandbox copilot`, and `agent-sandbox codex`.
`asc` and `asco` remain shorter alternatives for Claude and Copilot. These shortcuts
sandbox those launches; invoking an agent directly still bypasses `agent-sandbox`.

- **Read-write:** the git toplevel (or `$PWD`), the main `.git` of a linked worktree, and the
  agent's own state (`~/.claude-sandbox`, `~/.copilot`, `~/.codex` or `$CODEX_HOME`).
- **Read-only:** `/usr`, `/etc`, `/opt`, `/nix`, linuxbrew, mise/cargo/go/bun toolchains, uv's
  Pythons and tools (project venvs link into them), `~/.ansible/collections`, git config,
  and the repo's `.git/config` and `.git/hooks`. Git runs hooks and config-defined commands
  (`core.fsmonitor`, filter drivers) on the host too, and neither shows in `git diff`, so the agent
  must not be able to plant them. Git commands that write repo config (`git config`, `git remote
  add`, setting an upstream) fail inside; run them outside.
- **Claude's state is separate from yours:** sandboxed Claude uses `CLAUDE_CONFIG_DIR=~/.claude-sandbox`,
  never `~/.claude` or `~/.claude.json`, because hooks, MCP servers and skills written there would
  load in unsandboxed sessions. It has its own login (`/login` once inside), history and memory.
  Copy things from `~/.claude` into it if you want them, never the other way.
- **Claude's fixed config is managed by chezmoi** in `~/.config/agent-sandbox/`
  (`private_dot_config/agent-sandbox/`), mounted read-only and passed as `--settings` and
  `--mcp-config`. Command-line settings outrank user and project settings, so the agent cannot
  change them, and deny rules there cannot be lifted. `claude-settings.json` is the shared
  defaults (`.chezmoitemplates/claude-settings.json`) with sandbox-only settings from
  `.chezmoitemplates/claude-sandbox-settings.json` on top; permission lists are combined, other
  keys from the sandbox file win. Put sandbox-only settings there, and MCP servers in
  `claude-mcp.json`. Settings Claude writes itself (theme picks, "always allow") still land in
  `~/.claude-sandbox`.
- **Hidden:** the rest of `$HOME` (an empty tmpfs, discarded on exit) and `/run` (no Wayland,
  D-Bus, keyring, ssh-agent or docker). The environment is cleared down to an allowlist.
- **Network is filtered** (see [below](#agent-sandbox-network)); `--net open` shares the host's
  network instead. Commits are made unsigned unless `--ssh` exposes ssh-agent; `--gh` passes
  `gh auth token` as `GH_TOKEN`. Copilot gets `COPILOT_GITHUB_TOKEN` from `gh auth token` since
  its keyring login is unreachable. `--ro`/`--rw <path>` add extra binds.
- Claude gets these limits through `--append-system-prompt` (unsigned commits, no push without
  `--ssh` or `--gh`), so it reports them instead of stopping or working around them, and
  names the branch and its base when it has committed. Copilot and Codex have no matching
  flag and get no such note.
- After review, sign the agent's commits outside the sandbox with `sign-branch [base]`
  (fish function; base defaults to `origin/HEAD`, else `main`). It lists the commits since the
  fork point, asks for confirmation, and re-signs only those, so the branch keeps its base.
- Refuses to run with `$HOME` as the project. Claude's auto-updater is disabled inside; update
  from outside.
- Claude's own Bash sandbox is turned off inside: it is also bwrap, and AppArmor forbids nesting,
  so every command would otherwise fall back to an unsandboxed permission prompt.
- Codex runs with `--no-daemon` so it cannot reuse a host-side shared daemon. This requires
  a Codex CLI version supporting that flag. `OPENAI_API_KEY` is passed through for Codex only.
- Claude can drive a browser in every project through a user-scoped `playwright` MCP server,
  which the `dev_tools` role installs (`@playwright/mcp` in the Homebrew prefix, Chromium in
  `~/.cache/ms-playwright`) and registers. Sandboxed Claude gets the same server from
  `~/.config/agent-sandbox/claude-mcp.json` instead. Inside the sandbox the browsers are mounted read-only
  at `~/.cache/ms-playwright-host` with `PLAYWRIGHT_BROWSERS_PATH` pointing there, because
  Playwright writes a registry of running browsers to `~/.cache/ms-playwright/b`, which has to
  stay writable (it lands in the throwaway home). It runs `--headless` (no display inside) and
  `--isolated` (the profile stays in memory). It reaches dev servers started inside the sandbox
  directly, servers on the host's `localhost` with `--host-port`, and the internet through the
  proxy (`PLAYWRIGHT_MCP_PROXY_SERVER`).

#### Agent sandbox network

By default the sandbox has a network namespace of its own with nothing but loopback, so the
agent cannot reach the host's `localhost`, the LAN, or the internet directly. The only way out is
`agent-sandbox-proxy` (`dot_local/bin/executable_agent-sandbox-proxy`), which `agent-sandbox`
starts on the host for each session and stops afterwards. Inside, `HTTPS_PROXY` and friends point
at it (plus `NODE_USE_ENV_PROXY=1` for Node's fetch); DNS does not work, and does not need to.

A connection goes through when a rule allows its host. Rules come from:

| File | Written by |
|---|---|
| `~/.config/agent-sandbox/network.rules` | chezmoi (`private_dot_config/agent-sandbox/network.rules`): agent APIs, package registries, common docs sites |
| `~/.local/state/agent-sandbox/network/global.rules` | the prompt, scope "All projects" |
| `~/.local/state/agent-sandbox/network/projects/<path>.rules` | the prompt, "Always allow" or scope "This project"; keyed by the main repo, so worktrees share it |
| (memory) | `--allow <rule>`, "Allow for session" |

`example.com` allows that host on ports 80 and 443, `*.example.com` its subdomains, `host:8443`
another port, and `!example.com` denies without asking; deny wins. Files are re-read when they
change, so edits apply to running sessions without a restart.

For a host no rule covers, the proxy shows a notification (swaync, critical so it stays) and
holds the request for 30 s:

- **Allow for session** / **Always allow** (this project) / **Deny** (this session).
- **Modify…** opens a fuzzel menu: allow once (only the waiting requests), the exact host or a
  wildcard on a parent domain (never on `co.uk`-style suffixes), the same as deny rules, or a
  typed rule; then the scope (session, project, all projects). Use it for a host you are unsure
  about: exact host, or just once.
- No answer: the request fails with 403 and the host is refused quietly for 60 s; the
  notification stays and still applies when answered. At most three questions are open at once.

**Unattended runs:** `agent-sandbox --unattended claude …` asks nothing. Hosts that are not
allowed are refused at once, and the agent is told to carry on without them and name them in its
summary. Hosts refused without a decision (unattended, or not answered in a normal session) are
kept per project in `~/.local/state/agent-sandbox/network/refused/`. When the session ends, one
notification lists them: **Allow all** (this project), **Review…** (the Modify menu for each), or
**Dismiss**. Closing it keeps them for later: `agent-sandbox-proxy refused` lists them, and
`agent-sandbox-proxy review --project <dir>` shows the notification again.

Hosts that resolve to loopback or link-local addresses are refused even when allowed, so a rule
cannot become a way into services on the machine; `--host-port <port>` is the way to reach
one (a database in Docker, a dev server you run). The agent is told how the network works
through `--append-system-prompt`. Every decision is logged to
`~/.local/state/agent-sandbox/network/proxy.log`.

Not covered: anything the agent sends to an allowed host. The allowlist narrows where data can
go, it does not inspect it. A dev server the agent starts inside the sandbox is not reachable
from the host's browser; use `--net open` for that session.

VS Code's agent terminal sandbox (required by org policy) needs unprivileged user and network
namespaces, which Ubuntu's AppArmor blocks by default; without them agent terminal commands refuse
to run. The `system` role
(`roles/system/tasks/apparmor-userns.yml`) installs an unconfined AppArmor profile with `userns`
for `/usr/bin/unshare` only (bwrap is already covered by Ubuntu's `bwrap-userns-restrict`), rather than clearing
`kernel.apparmor_restrict_unprivileged_userns` system-wide; the `packages` role adds
`slirp4netns`, `iptables` and `uidmap`, and unlinks Homebrew's `util-linux` (a glib dependency)
so its `unshare` does not shadow `/usr/bin/unshare` on PATH.

### herdr

[herdr](https://herdr.dev) (`private_dot_config/herdr/config.toml`) is the agent multiplexer. Prefix
is `ctrl+a` as in tmux; `prefix+a` / `prefix+shift+a` open sandboxed Claude / Copilot in a new
pane, `prefix+alt+g` opens lazygit. Start it with `hr` instead of `herdr`: herdr keeps a background
server, so plain `herdr` only reattaches to old workspaces (often `~`, where the sandbox refuses to
run); `hr` first adds a workspace for the current directory. herdr detects agents through `agent-sandbox` without hints,
and the sandbox hides its socket so an agent cannot drive other panes. Session restore is off and
`herdr integration install` should not be run: both would relaunch agents outside the sandbox.

`new-worktree <branch>` (`prefix+w` inside herdr) creates a git worktree as its own workspace
(`herdr worktree create`, new branches based on a fetched `origin/main`, or `--from <ref>`) and runs
`agent-sandbox claude` in it (`--agent copilot` for Copilot). It must run from a normal herdr pane,
not from inside the sandbox, which hides the herdr socket and cannot write outside the project.

### Thunderbolt dock reset

`reset-thunderbolt` (`dot_local/bin/executable_reset-thunderbolt`, re-runs itself with sudo)
recovers a dock that stops working after suspend without a reboot. Symptoms: the dock charges
the laptop but no monitors or USB devices appear, `boltctl list` shows it disconnected, and
`dmesg` has `xhci_hcd 0000:00:0d.0: xHC error in resume` followed by
`usb usb3-port6: unable to enumerate USB device`. The fault is on the laptop side, so re-plugging
or power-cycling the dock does not help. The script unbinds the UCSI Type-C controller, removes
the Thunderbolt NHI and its xHCI PCI functions, rescans the PCI bus and rebinds UCSI, then waits
for a Thunderbolt router to appear.

---

## Scripts

Utility scripts live in `scripts/`. Example: `present-select.sh` (likely a helper for presentation profile selection). Make scripts executable:

```bash
chmod +x scripts/*.sh
```

Add to PATH (fish):

```fish
fish_add_path $HOME/scripts
```

---

## License

This repository (dotfiles and original configuration content) is released under the Apache License 2.0. See `private_dot_config/nvim/LICENSE` for the license text. Third-party tools, plugins, and fonts retain their respective licenses.
