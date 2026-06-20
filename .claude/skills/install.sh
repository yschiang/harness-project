#!/usr/bin/env bash
#
# One-stop installer for this project's Claude Code skills.
#
# Re-runnable and idempotent: it (re-)downloads every skill from its upstream
# source into this directory (.claude/skills/). Safe to run after a fresh clone.
#
# Usage:
#   bash .claude/skills/install.sh
#
set -euo pipefail

# Resolve the directory this script lives in, so it works from any CWD.
SKILLS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTS_DIR="$(cd "$SKILLS_DIR/.." && pwd)/agents"   # .claude/agents
cd "$SKILLS_DIR"

MATT="https://raw.githubusercontent.com/mattpocock/skills/main"
HUMANLAYER="https://raw.githubusercontent.com/humanlayer/humanlayer/main"
SUPERPOWERS_TAG="v6.0.3"   # obra/superpowers release to vendor

fetch() {
  # fetch <url> <dest-relative-path>
  local url="$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  local code
  code="$(curl -fsSL -w '%{http_code}' "$url" -o "$dest.tmp")" || {
    echo "  ✗ FAILED  $dest  (curl error)"; rm -f "$dest.tmp"; return 1
  }
  if [ "$code" != "200" ]; then
    echo "  ✗ FAILED  $dest  (HTTP $code)"; rm -f "$dest.tmp"; return 1
  fi
  mv "$dest.tmp" "$dest"
  printf '  ✓ %-42s %s bytes\n' "$dest" "$(wc -c <"$dest" | tr -d ' ')"
}

echo "Installing skills into: $SKILLS_DIR"
echo

# --- mattpocock/skills -------------------------------------------------------
echo "mattpocock/skills:"
fetch "$MATT/skills/productivity/handoff/SKILL.md"            "handoff/SKILL.md"
fetch "$MATT/skills/productivity/grill-me/SKILL.md"           "grill-me/SKILL.md"
fetch "$MATT/skills/productivity/grilling/SKILL.md"           "grilling/SKILL.md"        # dependency of grill-me / grill-with-docs
fetch "$MATT/skills/engineering/grill-with-docs/SKILL.md"     "grill-with-docs/SKILL.md"
fetch "$MATT/skills/engineering/domain-modeling/SKILL.md"     "domain-modeling/SKILL.md"
fetch "$MATT/skills/engineering/domain-modeling/ADR-FORMAT.md"     "domain-modeling/ADR-FORMAT.md"
fetch "$MATT/skills/engineering/domain-modeling/CONTEXT-FORMAT.md" "domain-modeling/CONTEXT-FORMAT.md"
fetch "$MATT/skills/engineering/to-issues/SKILL.md"           "to-issues/SKILL.md"

# --- humanlayer/humanlayer (research-codebase) -------------------------------
# Source is a slash-command file; we strip its frontmatter and prepend
# Claude Code skill frontmatter (name + description) so it loads as a skill.
echo
echo "humanlayer/humanlayer:"
mkdir -p research-codebase
if curl -fsSL "$HUMANLAYER/.claude/commands/research_codebase.md" -o research-codebase/_src.tmp; then
  {
    cat <<'FRONTMATTER'
---
name: research-codebase
description: Document a codebase as-it-exists by spawning parallel sub-agents to locate and analyze code, then synthesizing a cited research report (with optional thoughts/ historical context). Use when asked to "research the codebase", "document how X works", "map this system", or "feed research codebase". Documents only — never critiques, recommends, or proposes changes unless explicitly asked.
---

FRONTMATTER
    # Drop the upstream YAML frontmatter (first --- ... --- block), keep the body.
    awk 'NR==1 && $0=="---"{f=1; next} f && $0=="---"{f=0; next} !f' research-codebase/_src.tmp
  } > research-codebase/SKILL.md
  rm -f research-codebase/_src.tmp
  printf '  ✓ %-42s %s bytes\n' "research-codebase/SKILL.md" "$(wc -c <research-codebase/SKILL.md | tr -d ' ')"
else
  echo "  ✗ FAILED  research-codebase/SKILL.md  (curl error)"; rm -f research-codebase/_src.tmp
fi

# research-codebase spawns these named sub-agents; without them the skill loads
# but cannot run its parallel research. Install them into .claude/agents/.
echo
echo "humanlayer/humanlayer (research-codebase sub-agents → $AGENTS_DIR):"
mkdir -p "$AGENTS_DIR"
for a in codebase-locator codebase-analyzer codebase-pattern-finder \
         thoughts-locator thoughts-analyzer web-search-researcher; do
  fetch "$HUMANLAYER/.claude/agents/$a.md" "$AGENTS_DIR/$a.md"
done

# --- obra/superpowers (vendored skills) --------------------------------------
# Pinned to a release tag; extracts just the skills/ tree from the tarball.
echo
echo "obra/superpowers @ $SUPERPOWERS_TAG:"
SP_TMP="$(mktemp -d)"
if curl -fsSL "https://codeload.github.com/obra/superpowers/tar.gz/refs/tags/$SUPERPOWERS_TAG" -o "$SP_TMP/sp.tgz"; then
  # Tarball root is superpowers-<version>/ ; strip it so we get skills/... locally.
  tar -xzf "$SP_TMP/sp.tgz" -C "$SP_TMP" --strip-components=1 "superpowers-${SUPERPOWERS_TAG#v}/skills"
  cp -R "$SP_TMP/skills/." "$SKILLS_DIR/"
  count=$(find "$SP_TMP/skills" -name SKILL.md | wc -l | tr -d ' ')
  echo "  ✓ vendored $count superpowers skills"
else
  echo "  ✗ FAILED  superpowers tarball  (curl error)"
fi
rm -rf "$SP_TMP"

echo
echo "Done. Restart Claude Code (or /reload) to pick up changes."
