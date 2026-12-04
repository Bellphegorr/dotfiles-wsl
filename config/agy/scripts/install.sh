#!/usr/bin/env bash
# Installs the shared Builder agent, global Builder instructions (AGENTS.md)
# and shared skills into Antigravity (agy) config directories as symlinks to
# this dotfiles checkout. Safe to rerun: correct links are kept, local edits
# abort the run and --force backs them up before replacing.
#
# By default, targets ~/.gemini/config (used by agy CLI, Antigravity App and
# Antigravity IDE) plus any existing T3 Code Antigravity provider instances
# under ${T3CODE_HOME:-~/.t3}/userdata/providers/antigravity/*/config.
# Set AGY_CONFIG_DIR to target a single explicit config directory instead:
#
#   AGY_CONFIG_DIR="$HOME/.gemini/config" bash config/agy/scripts/install.sh
set -euo pipefail

usage() {
  echo "Usage: bash config/agy/scripts/install.sh [--force|--verify]"
  echo "Links the Builder agent, AGENTS.md and shared skills into \${AGY_CONFIG_DIR:-~/.gemini/config}"
  echo "and existing T3 Code Antigravity provider config dirs; --force backs up and replaces local edits."
  echo "--verify only reports drift and exits 1 when anything is out of sync."
}

FORCE=0
VERIFY=0
while (($#)); do
  case "$1" in
    --force) FORCE=1 ;;
    --verify) VERIFY=1 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 1 ;;
  esac
  shift
done
((FORCE && VERIFY)) && { usage >&2; exit 1; }

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
AGY_PROFILE_DIR="$(cd "$(dirname "$SCRIPT_PATH")/.." && pwd)"
WORKFLOW_DIR="$(cd "$AGY_PROFILE_DIR/../agent-workflow" && pwd)"
REPO="$(cd "$AGY_PROFILE_DIR/../.." && pwd)"
BIN_DIR="$HOME/.local/bin"
# shellcheck source=../../../scripts/install-lib.sh
source "$REPO/scripts/install-lib.sh"

declare -a TARGET_DIRS=()
if [[ -n "${AGY_CONFIG_DIR:-}" ]]; then
  TARGET_DIRS+=("${AGY_CONFIG_DIR/#\~/$HOME}")
else
  TARGET_DIRS+=("$HOME/.gemini/config")
  T3_HOME="${T3CODE_HOME:-$HOME/.t3}"
  T3_HOME="${T3_HOME/#\~/$HOME}"
  for t3_config in "$T3_HOME"/userdata/providers/antigravity/*/config; do
    [[ -d "$t3_config" ]] || continue
    TARGET_DIRS+=("$t3_config")
  done
fi

install_begin agy "$FORCE" "$VERIFY"

for config_dir in "${TARGET_DIRS[@]}"; do
  config_dir="${config_dir%/}"
  agent_dir="$config_dir/agents"
  skill_dir="$config_dir/skills"

  install_link_path "$WORKFLOW_DIR/agents/builder.md" "$config_dir/AGENTS.md"

  for file in "$AGY_PROFILE_DIR"/agents/*.md; do
    install_link_path "$file" "$agent_dir/$(basename "$file")"
  done
  install_prune_links "$agent_dir" "$AGY_PROFILE_DIR/agents"

  for dir in "$WORKFLOW_DIR"/skills/*/; do
    dir="${dir%/}"
    install_link_path "$dir" "$skill_dir/$(basename "$dir")"
  done
  install_prune_links "$skill_dir" "$WORKFLOW_DIR/skills"
done

install_link_path "$WORKFLOW_DIR/scripts/init-agent-workflow.sh" "$BIN_DIR/agent-workflow-init"

install_run

if [[ "$VERIFY" == 0 ]]; then
  case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) echo "warning: $BIN_DIR is not in PATH" >&2 ;;
  esac

  echo
  echo "Done in:"
  for config_dir in "${TARGET_DIRS[@]}"; do
    echo "  - ${config_dir%/}"
  done
  echo "Use Builder in Antigravity CLI with: agy --agent builder (or /agents)."
  echo "Global AGENTS.md also applies Builder in plain agy and T3 Code sessions."
  echo "Run /skills reload in an active agy session or start a new session to reload."
fi
