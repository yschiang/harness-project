# Project Skills

Claude Code skills installed for this project. Each skill is a folder containing a
`SKILL.md` (with `name` + `description` frontmatter) plus any supporting files.
Claude auto-discovers them; you can also invoke one explicitly with `/<skill-name>`.

## One-stop install

Re-download every skill from its upstream source (idempotent, safe after a fresh clone):

```bash
bash .claude/skills/install.sh
```

Then restart Claude Code (or `/reload`) to pick up changes.

## Skills

| Skill | Invoke | What it does |
|-------|--------|--------------|
| **research-codebase** | `/research-codebase` | Documents a codebase *as it exists* — fans out parallel sub-agents to locate and analyze code, then synthesizes a cited research report. Document-only: never critiques or recommends changes unless asked. |
| **handoff** | `/handoff` | Compacts the current conversation into a handoff doc (saved to your OS temp dir) so a fresh agent can continue. Includes a "suggested skills" section; redacts secrets. |
| **grilling** | `/grilling` | A relentless one-question-at-a-time interview that stress-tests a plan or design before you build. The shared engine behind the two `grill-*` skills below. |
| **grill-me** | `/grill-me` | Shortcut that runs a `/grilling` session. |
| **grill-with-docs** | `/grill-with-docs` | Runs `/grilling` **and** captures decisions as you go via `/domain-modeling` (ADRs + glossary). |
| **domain-modeling** | `/domain-modeling` | Actively builds/sharpens the project's domain model — challenges terms, writes `CONTEXT.md` glossary entries and `docs/adr/` ADRs as decisions crystallize. |
| **to-issues** | `/to-issues` | Breaks a plan/spec/PRD into independently-grabbable issues as **tracer-bullet vertical slices**, then publishes them to the issue tracker in dependency order. |
| **superpowers** (14 skills) | `/<name>` | Vendored from obra/superpowers: `brainstorming`, `writing-plans`, `executing-plans`, `subagent-driven-development`, `dispatching-parallel-agents`, `test-driven-development`, `systematic-debugging`, `requesting-code-review`, `receiving-code-review`, `verification-before-completion`, `finishing-a-development-branch`, `using-git-worktrees`, `writing-skills`, `using-superpowers`. Each has supporting reference files alongside its `SKILL.md`. |

## Companion agents (`.claude/agents/`)

`research-codebase` is **not self-contained** — it spawns named sub-agents. The installer
also drops these into `.claude/agents/` so the skill actually runs:
`codebase-locator`, `codebase-analyzer`, `codebase-pattern-finder`, `thoughts-locator`,
`thoughts-analyzer`, `web-search-researcher`. (The skill also mentions `linear-*` agents;
those are Linear-specific and not shipped upstream — skip unless you use Linear.)

## Cross-runtime use (Codex / Gemini)

`research-codebase` is now **portable** — its `SKILL.md` speaks in platform-neutral actions and inlines its sub-agent roles, so it runs on Claude Code, Codex, and Gemini CLI from a single file.

Claude Code auto-discovers it here in `.claude/skills/`. Codex and Gemini only read **user-level** skill directories, so install it there:

```bash
# Shared cross-runtime dir (read by both Codex and Gemini)
mkdir -p ~/.agents/skills
cp -R .claude/skills/research-codebase ~/.agents/skills/
```

Per-runtime notes:
- **Codex**: enable multi-agent support in `~/.codex/config.toml` (`[features]\nmulti_agent = true`) so the skill can dispatch parallel sub-agents.
- **Gemini CLI**: parallel dispatch works out of the box; no flag needed.
- The skill's `thoughts/` and `humanlayer thoughts sync` steps are optional and no-op when that infrastructure is absent (it falls back to a plain `research/` directory).

`init-project.sh --with-cross-runtime-skills` automates this copy for a freshly generated repo.

## Sources

- `research-codebase` + its agents — [humanlayer/humanlayer](https://github.com/humanlayer/humanlayer)
  (the skill was originally a slash command; the installer converts its frontmatter to skill frontmatter).
- `handoff` / `grill-*` / `grilling` / `domain-modeling` / `to-issues` — [mattpocock/skills](https://github.com/mattpocock/skills).
- `superpowers` skills — [obra/superpowers](https://github.com/obra/superpowers), pinned to `v6.0.3`.

## Relationships & dependencies

- `grill-me` → invokes `/grilling`.
- `grill-with-docs` → invokes `/grilling` + `/domain-modeling`.
- `domain-modeling` → reads its local `ADR-FORMAT.md` and `CONTEXT-FORMAT.md`, and writes
  `CONTEXT.md` (glossary) + `docs/adr/` (decisions) at the repo root.

## Caveats (upstream assumptions not bundled here)

- **`to-issues`** expects an issue-tracker + triage-label vocabulary set up by a
  `/setup-matt-pocock-skills` command from mattpocock's full plugin, which is **not** part
  of this bundle. Without it, you'll need to tell the skill which tracker/labels to use.
- **`research-codebase`** — the sub-agents it needs are now installed (see *Companion
  agents* above), so it runs. But its `thoughts/` directory steps and `humanlayer thoughts
  sync` command are humanlayer-specific and will simply find nothing / no-op here. The
  `thoughts-locator` / `thoughts-analyzer` agents are harmless in that case.
- **superpowers duplication** — these same skills are *also* available globally as
  `superpowers:*` because the `superpowers@claude-plugins-official` plugin is installed via
  `/plugin`. Vendoring them here gives unprefixed local copies pinned to `v6.0.3`. If the
  duplicate listings bother you, either uninstall the global plugin or delete the vendored
  copies — they're functionally the same skills.
