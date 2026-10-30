---
name: init-project
description: Onboard a project only for authorized implementation or context preparation when core context is missing; create only missing evidence-based context. Never trigger for clone-only or read-only requests. Also use when the user explicitly invokes $init-project.
---

# First-project onboarding

Run on authorized implementation or context preparation when core context is missing. Do not run for read-only inspection/audit, when context exists, or for a simple one-step request. An explicit user restriction on writes always wins.

Clone-only means source acquisition: verify the requested destination, origin and revision, then stop. It does not authorize onboarding, installation, update, profile ZIP download, restore, bootstrap or hook registration. For clone plus implementation, continue the requested implementation scope; do not infer profile installation.

Use relevant already installed and available Skills/plugins directly. Downloads, installs, reinstalls and updates require an explicit request covering those actions. If a needed tool is missing, use an available suitable tool or report the missing capability; never install a replacement silently.

Before work, define observable acceptance criteria from the request: expected missing files, evidence for their contents and preservation of existing files.

1. Resolve the intended project root. Read its applicable `AGENTS.md`, existing context, README, manifests, and source structure. Use `references/START_PROJECT.md` as guidance, not as an executable script.
2. Determine which core context files are absent. Include `DESIGN.md` only for a project with user-facing interface/design work. Never replace, rewrite, or normalize an existing file during onboarding.
3. Inspect repository evidence before drafting. Record only verified project facts; use `UNKNOWN` for missing evidence. Do not infer facts from a project name or another project.
4. Prepare complete content for only the missing files in a unique directory under `$env:LOCALAPPDATA\CodexKit\staging`, outside the project. Locate the trusted Codex Kit clone from its install manifest or supplied path; verify its Git origin. Run that clone's `scripts/init-project.ps1` without `-Apply`, then apply its create-only operation with `-PreparedContentDirectory`. Do not assume the script is on PATH or beside the installed Skill; if the clone cannot be located, report MISSING.
5. If an existing target appears before creation, leave it untouched and report `EXISTS-SKIP`. If prepared content is incomplete, the script detects a conflict, or safe paths cannot be verified, stop without overwriting and report the issue.
6. Do not run project installs, builds, tests, servers, or deployment during onboarding unless the user's task requires them.
7. Reread created files and check preserved files against their original state. Verify contents and links against repository evidence; a plan, exit code or agent report alone is not completion proof. Correct failures within scope and rerun affected checks.
8. Clean up only the temporary draft directory created for this run, then confirm its absence. For any authorized move, inspect both source and destination and affected consumers/links.
9. Report observed created/preserved files, evidence for each requested outcome, `UNKNOWN`/`NOT TESTED`, and the next task step. If a required criterion remains unverified, report `PARTIAL` or `BLOCKED`, not overall `PASS` or done.
