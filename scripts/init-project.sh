#!/usr/bin/env bash
#
# init-project.sh - generate a fresh product repo from the kit scaffold.
#
# Usage:
#   scripts/init-project.sh [--with-cross-runtime-skills] <target-dir>
#
# What it does today:
#   - Copies scaffold/software-product/ into <target-dir>.
#   - Recreates the AGENTS.md -> CLAUDE.md symlink in the target (so Codex /
#     Cursor and Claude Code read the same instruction file). We recreate it
#     explicitly rather than trusting cp to preserve the link across platforms.
#
# Optional (--with-cross-runtime-skills):
#   - Installs the portable research-codebase skill into ~/.agents/skills/ so
#     Codex and Gemini CLI can discover it (those runtimes only read user-level
#     skill dirs, never a repo's .claude/skills/). Off by default to avoid
#     surprise writes to $HOME. Claude Code does not need this.
#
# TODO (planned, not yet built - see HANDOFF / README "templates" stage):
#   - Fill templates/docs/*.template.md into the target's docs/ with placeholders
#     resolved. Until that lands, the scaffold ships as-is.

set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCAFFOLD="$KIT_ROOT/scaffold/software-product"

WITH_CROSS_RUNTIME_SKILLS=0
TARGET=""
for arg in "$@"; do
  case "$arg" in
    --with-cross-runtime-skills) WITH_CROSS_RUNTIME_SKILLS=1 ;;
    -*) echo "error: unknown flag '$arg'" >&2; exit 1 ;;
    *)
      if [[ -n "$TARGET" ]]; then
        echo "error: multiple target dirs given ('$TARGET', '$arg')" >&2
        exit 1
      fi
      TARGET="$arg"
      ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  echo "usage: $0 [--with-cross-runtime-skills] <target-dir>" >&2
  exit 1
fi
if [[ -e "$TARGET" ]]; then
  echo "error: target '$TARGET' already exists" >&2
  exit 1
fi

# Copy the scaffold. -R preserves symlinks; we re-create the key one below anyway.
cp -R "$SCAFFOLD" "$TARGET"

# Ensure AGENTS.md is a relative symlink to CLAUDE.md (one source of truth).
( cd "$TARGET" && rm -f AGENTS.md && ln -s CLAUDE.md AGENTS.md )

echo "Initialized product repo at: $TARGET"
echo "  AGENTS.md -> CLAUDE.md symlink created."

# Optional: make the portable research-codebase skill discoverable by Codex / Gemini.
if [[ "$WITH_CROSS_RUNTIME_SKILLS" -eq 1 ]]; then
  SKILL_SRC="$KIT_ROOT/.claude/skills/research-codebase"
  CROSS_RUNTIME_DIR="${HOME}/.agents/skills"
  if [[ ! -d "$SKILL_SRC" ]]; then
    echo "warning: $SKILL_SRC not found; skipping cross-runtime skill install" >&2
  else
    mkdir -p "$CROSS_RUNTIME_DIR"
    rm -rf "$CROSS_RUNTIME_DIR/research-codebase"
    cp -R "$SKILL_SRC" "$CROSS_RUNTIME_DIR/"
    echo "  research-codebase installed to $CROSS_RUNTIME_DIR/ (read by Codex + Gemini)."
    echo "  Codex: set [features] multi_agent = true in ~/.codex/config.toml to enable parallel sub-agents."
  fi
fi
