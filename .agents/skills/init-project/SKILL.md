---
name: init-project
description: Onboard a new or uninitialized project when the user asks for substantive work and core context is missing; inspect the repository and create only missing evidence-based context. Also use when the user explicitly invokes $init-project.
---

# First-project onboarding

Run on authorized implementation or context preparation when core context is missing. Do not run for read-only inspection/audit, when context exists, or for a simple one-step request. An explicit user restriction on writes always wins.

1. Resolve the intended project root. Read its applicable `AGENTS.md`, existing context, README, manifests, and source structure. Use `references/START_PROJECT.md` as guidance, not as an executable script.
2. Determine which core context files are absent. Include `DESIGN.md` only for a project with user-facing interface/design work. Never replace, rewrite, or normalize an existing file during onboarding.
3. Inspect repository evidence before drafting. Record only verified project facts; use `UNKNOWN` for missing evidence. Do not infer facts from a project name or another project.
4. Prepare complete content for only the missing files in a unique directory under `$env:LOCALAPPDATA\CodexKit\staging`, outside the project. Locate the trusted Codex Kit clone from its install manifest or supplied path; verify its Git origin. Run that clone's `scripts/init-project.ps1` without `-Apply`, then apply its create-only operation with `-PreparedContentDirectory`. Do not assume the script is on PATH or beside the installed Skill; if the clone cannot be located, report MISSING.
5. If an existing target appears before creation, leave it untouched and report `EXISTS-SKIP`. If prepared content is incomplete, the script detects a conflict, or safe paths cannot be verified, stop without overwriting and report the issue.
6. Do not run project installs, builds, tests, servers, or deployment during onboarding unless the user's task requires them.
7. Report created files, preserved files, source evidence, `UNKNOWN`/`NOT TESTED`, and the next task step. Clean up only the temporary draft directory created for this run.
