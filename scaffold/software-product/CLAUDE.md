# CLAUDE.md - AI agent entry point

> Cursor / Claude Code: read this file first when entering this repo.
> It is the index, pointing to "current state, rules, commands, boundaries".

## What this project is
<One line. See docs/product/prd.md for details.>

## Current state (read first every session)
→ `docs/progress.md` - which stage we are in, what we are doing, what is blocked.

## Invariants (never break)
→ The invariants section of `docs/architecture/overview.md` + `.claude/rules/architecture.md`.
Example: the domain layer does not depend on outer layers; <your project-critical constraint>.

## Commands (do not invent your own)
→ `Taskfile.yml` (or Makefile). Run tests with `task test`, do not stitch your own commands.

## Workflow (how this repo came to be)
→ Root `WORKFLOW.md` (if present) or the kit's WORKFLOW.md.
- Stages 0-3 (Init/PRD/ARCH/Breakdown) = **self-built**, guarding project-level concerns.
- Stages 4-6 (spec/plan/TDD/review/PR) = **on Superpowers**, see `.claude/skills/README.md`.

## Boundaries (know before changing things)
- `src/domain/` is the core; changing it requires passing CODEOWNERS.
- `db/migrations/` is append-only; do not edit old migrations.
- Feature development goes through the Superpowers chain; do not bypass TDD.

## Document map
- what/why → `docs/product/prd.md`
- how (whole) → `docs/architecture/overview.md`
- decisions → `docs/architecture/adr/`
- rules (for you) → `.claude/rules/`

## Engineering and writing rules (global behavior)

- Never use the em dash "—".
Use plain dash "-" instead.
- When writing commit messages, NEVER auto-add your agent name as co-author.
- Never manually modify CHANGELOG.md files or any files that are marked as auto-generated.
- When writing or substantially editing long Markdown files, put each full sentence on its own line.
Preserve normal Markdown structure, but avoid wrapping multiple sentences onto one physical line.
- When making technical decisions, do not give much weight to development cost.
Instead, prefer quality, simplicity, robustness, scalability, and long term maintainability.
- When doing bug fixes, always start with reproducing the bug in an E2E setting as closely aligned with how an end user would actually use the product as possible.
This makes sure you find the real problem so your fix will actually solve it.
- When end-to-end testing a product, be picky about the UI you see and be obsessed with pixel perfection.
If something clearly looks off, even if it is not directly related to what you are doing, try to get it fixed along the way.
- Apply that same high standard to engineering excellence: lint, test failures, and test flakiness.
If you see one, even if it is not caused by what you are working on right now, still get it fixed.
