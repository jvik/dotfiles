set shell := ["bash", "-euo", "pipefail", "-c"]

# chezmoi defaults to ~/.local/share/chezmoi even inside another worktree, so
# name this checkout explicitly.
chezmoi := "chezmoi --source " + quote(justfile_directory())

default:
    @just --list

# Install lint tooling into .venv
setup:
    uv sync
    uv run ansible-galaxy collection install -r dot_bootstrap/collections/requirements.yml

# Lint the Ansible bootstrap
lint:
    uv run ansible-lint dot_bootstrap/setup.yml

# YAML style check
yamllint:
    uv run yamllint dot_bootstrap

# Preview what chezmoi would change (read-only)
diff:
    {{ chezmoi }} diff

# Dry-run apply
check:
    {{ chezmoi }} apply --dry-run

# Apply one source file; avoids a bare apply, which can revert unrelated live edits
apply source:
    {{ chezmoi }} apply "$({{ chezmoi }} target-path {{ quote(source) }})"

# Deploy one source path from this worktree; undo with `just untry`
alias try := apply

# Undo `just try`: re-apply the path from chezmoi's default source (the main checkout)
untry source:
    chezmoi apply "$({{ chezmoi }} target-path {{ quote(source) }})"

# Run one bootstrap role from the applied ~/.bootstrap (first: just apply dot_bootstrap)
role name *ansible_args:
    ansible-galaxy collection install -r "$HOME/.bootstrap/collections/requirements.yml"
    ansible-playbook --ask-become-pass -i localhost, -c local --tags {{ name }} {{ ansible_args }} "$HOME/.bootstrap/setup.yml"

# Everything AGENTS.md asks for before handoff
validate: lint diff check
