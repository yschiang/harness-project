#!/usr/bin/env bash
#
# install-understand-anything.sh - install the Understand-Anything skills into
# Claude Code from the upstream ZIP, without using `/plugin install`.
#
# Why this exists:
#   Upstream ships a Claude Code plugin plus an install.sh for ~14 other
#   runtimes. That install.sh does NOT list Claude Code as a platform and it
#   re-clones from GitHub regardless. This script instead grabs (or reuses) the
#   release ZIP and symlinks the skills straight into Claude's skills dir, then
#   runs the one-time pnpm build the skills depend on.
#
# Usage:
#   scripts/skills/install-understand-anything.sh                 # download main, user-level (~/.claude/skills)
#   scripts/skills/install-understand-anything.sh --ref v2.8.1    # pin to a release tag
#   scripts/skills/install-understand-anything.sh --src DIR       # use an already-extracted repo (skip download)
#   scripts/skills/install-understand-anything.sh --project DIR   # project-level (DIR/.claude/skills)
#   scripts/skills/install-understand-anything.sh --dest DIR      # custom skills directory
#   scripts/skills/install-understand-anything.sh --no-build      # skip pnpm install/build
#   scripts/skills/install-understand-anything.sh --uninstall     # remove the symlinks (keeps the copied repo)
#
# Requirements (skills need these at runtime, not just install time):
#   node >= 22, pnpm, python3, plus curl + unzip when downloading.
#
set -euo pipefail

REPO="Egonex-AI/Understand-Anything"
PLUGIN_SUBPATH="understand-anything-plugin"

MODE="install"
REF="main"
SRC_ROOT=""                          # if empty in install mode, download the ZIP
SKILLS_DEST="$HOME/.claude/skills"
DO_BUILD=1
# Stable landing spot: a fresh copy lives here so deleting the ZIP/temp dir is safe.
UA_DIR="${UA_DIR:-$HOME/.understand-anything/repo}"

while [ $# -gt 0 ]; do
  case "$1" in
    --uninstall) MODE="uninstall" ;;
    --ref)       shift; REF="${1:?--ref needs a value}" ;;
    --src)       shift; SRC_ROOT="$(cd "${1:?--src needs a path}" && pwd -P)" ;;
    --project)   shift; SKILLS_DEST="${1:?--project needs a path}/.claude/skills" ;;
    --dest)      shift; SKILLS_DEST="${1:?--dest needs a path}" ;;
    --no-build)  DO_BUILD=0 ;;
    -h|--help)   awk 'NR==1 && /^#!/ {next} /^#/ {sub(/^# ?/,""); print; next} {exit}' "$0"; exit 0 ;;
    *) echo "error: unknown arg '$1'" >&2; exit 1 ;;
  esac
  shift
done

DEST_PLUGIN="$UA_DIR/$PLUGIN_SUBPATH"
DEST_SKILLS="$DEST_PLUGIN/skills"

# ---- uninstall: just remove our symlinks, leave the copied repo in place ----
if [ "$MODE" = "uninstall" ]; then
  src="$DEST_SKILLS"
  [ -d "$src" ] || { echo "nothing to uninstall: $src not found"; exit 0; }
  for s in "$src"/*/; do
    link="$SKILLS_DEST/$(basename "$s")"
    if [ -L "$link" ]; then rm -f "$link"; echo "removed  $link"; fi
  done
  echo "Done. The copied repo is kept at $UA_DIR (rm -rf it manually to fully remove)."
  exit 0
fi

# ---- prerequisite checks ----
if ! command -v node >/dev/null 2>&1; then
  echo "error: node not found. Skills need Node.js (>= 22) at runtime." >&2; exit 1
fi
NODE_MAJOR="$(node -v | sed 's/^v//; s/\..*//')"
[ "$NODE_MAJOR" -ge 22 ] 2>/dev/null || echo "warning: Node $(node -v) detected, >= 22 recommended."
command -v pnpm    >/dev/null 2>&1 || echo "warning: pnpm not found; build will fail (use --no-build to skip, but some skills need the built core)."
command -v python3 >/dev/null 2>&1 || echo "warning: python3 not found; merge-batch-graphs steps will fail."

# ---- obtain the source tree (download ZIP, or reuse --src) ----
CLEANUP_TMP=""
if [ -z "$SRC_ROOT" ]; then
  command -v curl  >/dev/null 2>&1 || { echo "error: curl needed to download (or pass --src)." >&2; exit 1; }
  command -v unzip >/dev/null 2>&1 || { echo "error: unzip needed to extract (or pass --src)." >&2; exit 1; }
  TMP="$(mktemp -d)"; CLEANUP_TMP="$TMP"
  # GitHub's /archive/<ref>.zip resolves branches, tags, and SHAs alike.
  echo ">> downloading $REPO @ $REF"
  curl -fsSL "https://github.com/$REPO/archive/$REF.zip" -o "$TMP/ua.zip"
  unzip -q "$TMP/ua.zip" -d "$TMP"
  SRC_ROOT="$(find "$TMP" -maxdepth 1 -type d -name 'Understand-Anything-*' | head -1)"
  [ -n "$SRC_ROOT" ] || { echo "error: could not find extracted repo under $TMP" >&2; exit 1; }
fi

[ -d "$SRC_ROOT/$PLUGIN_SUBPATH/skills" ] || {
  echo "error: $PLUGIN_SUBPATH/skills not found under $SRC_ROOT" >&2
  [ -n "$CLEANUP_TMP" ] && rm -rf "$CLEANUP_TMP"
  exit 1
}

# ---- 1. copy to the stable landing spot (excluding .git / node_modules) ----
if [ "$SRC_ROOT" != "$UA_DIR" ]; then
  echo ">> copying source to $UA_DIR"
  mkdir -p "$UA_DIR"
  if command -v rsync >/dev/null 2>&1; then
    rsync -a --delete --exclude .git --exclude node_modules "$SRC_ROOT"/ "$UA_DIR"/
  else
    rm -rf "$UA_DIR"; mkdir -p "$UA_DIR"; cp -R "$SRC_ROOT"/. "$UA_DIR"/
  fi
fi
[ -n "$CLEANUP_TMP" ] && rm -rf "$CLEANUP_TMP"

# ---- 2. symlink each skill into Claude's skills directory ----
echo ">> linking skills into $SKILLS_DEST"
mkdir -p "$SKILLS_DEST"
for s in "$DEST_SKILLS"/*/; do
  link="$SKILLS_DEST/$(basename "$s")"
  if [ -e "$link" ] && [ ! -L "$link" ]; then
    echo "SKIP $link exists and is not a symlink (refusing to overwrite)"; continue
  fi
  ln -sfn "$(cd "$s" && pwd -P)" "$link"; echo "linked   $link"
done

# ---- 3. one-time install + build of the core package the skills call ----
if [ "$DO_BUILD" -eq 1 ]; then
  echo ">> pnpm install + build"
  ( cd "$DEST_PLUGIN" && pnpm install && pnpm --filter @understand-anything/core build )
else
  echo ">> skipped build (--no-build)"
fi

echo
echo "Done. Restart Claude Code and run /understand to verify."
echo "  skills source: $DEST_SKILLS"
echo "  link location: $SKILLS_DEST"
