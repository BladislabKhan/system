---
name: init-project
description: Prepare a new or uninitialized project with Codex context templates. Use only when the user explicitly requests project initialization or invokes $init-project.
---

# Initialize a project

Use this workflow only for first-time setup or an explicit request. Do not rerun it for ordinary project work.

1. Resolve the intended project root and inspect existing files before writing. Read `references/START_PROJECT.md` as guidance; it is a checklist, not an executable script.
2. Identify whether the project has an interface. Include `DESIGN.md` only when requested or clearly relevant.
3. Run `& "$env:USERPROFILE\codex-kit\scripts\init-project.ps1" -ProjectPath <path>` without `-Apply` first and show its preview. Add `-IncludeDesign` when appropriate.
4. Apply only after the user's initialization request authorizes creating missing files. The script must leave existing files untouched and report conflicts.
5. Inspect the new project and fill context only from the user's requirements and verified repository evidence. Do not invent project facts or run install, build, tests, servers, or deployment unless requested.
6. Report created files, preserved conflicts, checks, `UNKNOWN`/`NOT TESTED`, and the next step.
