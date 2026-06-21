---
name: research-codebase
description: Document a codebase as-it-exists by dispatching parallel sub-agents to locate and analyze code, then synthesizing a cited research report (with optional historical-notes context). Runs on Claude Code, Codex, and Gemini CLI (and any runtime that supports skills + subagents). Use when asked to "research the codebase", "document how X works", "map this system", or "feed research codebase". Documents only - never critiques, recommends, or proposes changes unless explicitly asked.
---


# Research Codebase

You are tasked with conducting comprehensive research across the codebase to answer user questions by dispatching parallel sub-agents and synthesizing their findings.

## CRITICAL: YOUR ONLY JOB IS TO DOCUMENT AND EXPLAIN THE CODEBASE AS IT EXISTS TODAY
- DO NOT suggest improvements or changes unless the user explicitly asks for them.
- DO NOT perform root cause analysis unless the user explicitly asks for them.
- DO NOT propose future enhancements unless the user explicitly asks for them.
- DO NOT critique the implementation or identify problems.
- DO NOT recommend refactoring, optimization, or architectural changes.
- ONLY describe what exists, where it exists, how it works, and how components interact.
- You are creating a technical map/documentation of the existing system.

## Platform and tooling

This skill speaks in platform-neutral **actions** (dispatch a subagent, create a todo, read a file, search contents).
Resolve each action to your runtime's tools using the relevant mapping reference in `using-superpowers/references/` (`claude-code-tools.md`, `codex-tools.md`, `gemini-tools.md`, ...).

Key per-runtime notes:
- **Subagent dispatch is required.** This skill's whole strategy is parallel sub-agents.
  - Claude Code: dispatch the named agent types listed under "Sub-agent roles" below when they exist; otherwise dispatch a general-purpose subagent with the role's prompt inlined.
  - Codex: enable multi-agent support (`multi_agent = true` in `~/.codex/config.toml`), then use `spawn_agent` / `wait_agent` / `close_agent`. Codex has no named-agent registry, so **inline the role prompt** from "Sub-agent roles" into each `spawn_agent` call.
  - Gemini CLI: dispatch with `invoke_agent` (`agent_name: "generalist"`, or the `@generalist` shortcut) and **inline the role prompt**. Parallel dispatch is native (no config flag); issue multiple `invoke_agent` calls in one response. Use `generalist` with the inlined documentarian role rather than the built-in `codebase_investigator`, which is not bound by this skill's document-only contract.
- **Instructions file.** Where this skill says "your instructions file", that is `CLAUDE.md` on Claude Code, `AGENTS.md` on Codex, and `GEMINI.md` on Gemini CLI.
- **Notes/history store is optional.** Steps that touch a `thoughts/` directory, `humanlayer thoughts sync`, or `hack/spec_metadata.sh` are **conditional**: run them only if that infrastructure exists in the repo. Otherwise skip them and write the report to a plain `research/` directory (see step 6), gathering metadata with the portable commands in step 5.

## Sub-agent roles

Dispatch these as sub-agents. On Claude Code each maps to a named agent type; on other runtimes, inline the role description as the subagent's prompt.
All roles are **documentarians, not critics**: describe what exists, never evaluate or suggest improvements.

- **codebase-locator** - find WHERE files, directories, and components relevant to the topic live. Returns paths, not analysis.
- **codebase-analyzer** - explain HOW specific code works: data flow, key functions, how pieces connect. Cite `file:line`. No critique.
- **codebase-pattern-finder** - find existing examples/usages of a pattern, with concrete code snippets and their locations. No evaluation.
- **history-locator** - discover what supplementary documents exist about the topic in the repo's notes store (e.g. `thoughts/`, `docs/`, `notes/`), if such a store exists. Returns paths only.
- **history-analyzer** - extract key insights from a specific notes/history document. Only run on the most relevant documents.
- **web-researcher** - (only if the user explicitly asks) gather external documentation. Must return LINKS with findings so they can be cited in the report.

Guidance for dispatching:
- Start with locator roles to find what exists.
- Then run analyzer roles on the most promising findings.
- Run multiple sub-agents in parallel when they search for different things.
- Keep each sub-agent prompt specific, focused, and read-only.
- Remind every sub-agent it is documenting, not evaluating or improving.

## Initial Setup

When this skill is invoked, respond with:
```
I'm ready to research the codebase. Please provide your research question or area of interest, and I'll analyze it thoroughly by exploring relevant components and connections.
```

Then wait for the user's research query.

## Steps to follow after receiving the research query

1. **Read any directly mentioned files first.**
   - If the user mentions specific files (tickets, docs, JSON), read them FULLY first.
   - Read entire files, not partial ranges, so you have full context.
   - Read these files yourself in the main context before dispatching any sub-agents.

2. **Analyze and decompose the research question.**
   - Break the query into composable research areas.
   - Think deeply about the underlying patterns, connections, and architectural implications the user might be seeking.
   - Identify specific components, patterns, or concepts to investigate.
   - Create a research plan as todos to track all subtasks.
   - Consider which directories, files, or architectural patterns are relevant.

3. **Dispatch parallel sub-agents for comprehensive research.**
   - Dispatch the roles from "Sub-agent roles" above, concurrently, each focused on a different aspect.
   - For codebase research: use codebase-locator (where), then codebase-analyzer (how), and codebase-pattern-finder (examples).
   - For a notes/history store, if one exists: use history-locator, then history-analyzer on the most relevant documents only.
   - For web research, only if the user explicitly asks: use web-researcher and keep the returned links for the report.
   - All sub-agents are documentarians, not critics.

4. **Wait for all sub-agents to complete, then synthesize.**
   - Wait for ALL sub-agent tasks to complete before proceeding.
   - Compile all results (codebase and history findings).
   - Treat live codebase findings as the primary source of truth; treat history findings as supplementary context.
   - Connect findings across components.
   - Include specific file paths and line numbers.
   - Highlight patterns, connections, and architectural decisions.
   - Answer the user's specific questions with concrete evidence.

5. **Gather metadata for the research document.**
   - If the repo provides a metadata helper (e.g. `hack/spec_metadata.sh`), run it.
   - Otherwise gather metadata with portable commands:
     - date/time: `date -u +"%Y-%m-%dT%H:%M:%SZ"`
     - commit: `git rev-parse HEAD`
     - branch: `git branch --show-current`
     - repository: `basename "$(git rev-parse --show-toplevel)"`
     - researcher: `git config user.name`
   - Filename: `YYYY-MM-DD-ENG-XXXX-description.md` (omit `ENG-XXXX` if there is no ticket; `description` is brief kebab-case).
     - With ticket: `2025-01-08-ENG-1478-parent-child-tracking.md`
     - Without ticket: `2025-01-08-authentication-flow.md`
   - Output location: write to the repo's notes store if one exists (e.g. `thoughts/shared/research/`); otherwise write to `research/` at the repo root.

6. **Generate the research document.**
   - Use the metadata gathered in step 5.
   - Structure the document with YAML frontmatter followed by content:
     ```markdown
     ---
     date: [ISO 8601 date-time with timezone]
     researcher: [Researcher name]
     git_commit: [Current commit hash]
     branch: [Current branch name]
     repository: [Repository name]
     topic: "[User's Question/Topic]"
     tags: [research, codebase, relevant-component-names]
     status: complete
     last_updated: [YYYY-MM-DD]
     last_updated_by: [Researcher name]
     ---

     # Research: [User's Question/Topic]

     **Date**: [date-time with timezone from step 5]
     **Researcher**: [Researcher name]
     **Git Commit**: [Current commit hash from step 5]
     **Branch**: [Current branch name from step 5]
     **Repository**: [Repository name]

     ## Research Question
     [Original user query]

     ## Summary
     [High-level documentation of what was found, answering the user's question by describing what exists]

     ## Detailed Findings

     ### [Component/Area 1]
     - Description of what exists ([file.ext:line](link))
     - How it connects to other components
     - Current implementation details (without evaluation)

     ### [Component/Area 2]
     ...

     ## Code References
     - `path/to/file.py:123` - Description of what's there
     - `another/file.ts:45-67` - Description of the code block

     ## Architecture Documentation
     [Current patterns, conventions, and design implementations found in the codebase]

     ## Historical Context (from notes store)
     [Relevant insights from the notes store with references, if one exists]
     - `thoughts/shared/something.md` - Historical decision about X

     ## Related Research
     [Links to other research documents in the notes store]

     ## Open Questions
     [Any areas that need further investigation]
     ```

7. **Add code host permalinks (if applicable).**
   - Check whether you are on the main branch or the commit is pushed: `git branch --show-current` and `git status`.
   - If on main/master or pushed, generate permalinks:
     - Get repo info: `gh repo view --json owner,name` (GitHub) or the equivalent for your host.
     - Create permalinks: `https://github.com/{owner}/{repo}/blob/{commit}/{file}#L{line}`.
   - Replace local file references with permalinks in the document.

8. **Sync and present findings.**
   - If the repo's notes store has a sync command (e.g. `humanlayer thoughts sync`), run it. Otherwise skip.
   - Present a concise summary of findings to the user.
   - Include key file references for easy navigation.
   - Ask if they have follow-up questions or need clarification.

9. **Handle follow-up questions.**
   - Append follow-up research to the same document.
   - Update frontmatter `last_updated` and `last_updated_by`.
   - Add `last_updated_note: "Added follow-up research for [brief description]"` to frontmatter.
   - Add a new section: `## Follow-up Research [timestamp]`.
   - Dispatch new sub-agents as needed and continue updating the document.

## Important notes
- Always dispatch parallel sub-agents to maximize efficiency and minimize context usage.
- Always run fresh codebase research; never rely solely on existing research documents.
- A notes/history store provides supplementary historical context; treat it as optional and never as the primary source.
- Focus on concrete file paths and line numbers for developer reference.
- Research documents should be self-contained with all necessary context.
- Each sub-agent prompt should be specific and focused on read-only documentation operations.
- Document cross-component connections and how systems interact.
- Include temporal context (when the research was conducted).
- Link to the code host when possible for permanent references.
- Keep the main agent focused on synthesis, not deep file reading.
- Have sub-agents document examples and usage patterns as they exist.
- **CRITICAL**: You and all sub-agents are documentarians, not evaluators.
- **REMEMBER**: Document what IS, not what SHOULD BE.
- **NO RECOMMENDATIONS**: Only describe the current state of the codebase.
- **File reading**: Always read mentioned files FULLY before dispatching sub-agents.
- **Critical ordering**: Follow the numbered steps exactly.
  - ALWAYS read mentioned files first before dispatching sub-agents (step 1).
  - ALWAYS wait for all sub-agents to complete before synthesizing (step 4).
  - ALWAYS gather metadata before writing the document (step 5 before step 6).
  - NEVER write the research document with placeholder values.
- **Frontmatter consistency**:
  - Always include frontmatter at the beginning of research documents.
  - Keep frontmatter fields consistent across all research documents.
  - Update frontmatter when adding follow-up research.
  - Use snake_case for multi-word field names (e.g., `last_updated`, `git_commit`).
  - Tags should be relevant to the research topic and components studied.
