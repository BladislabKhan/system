# Codex Kit repository guidance

## Three independent scopes

Distinguish the canonical Codex Kit source, the user's global Codex environment, and the target project. Authorization for one scope does not authorize changes to the other two. When using Kit to configure a project, treat the canonical source as read-only. Clone/download/project-setup requests do not authorize Kit edits, commits, pushes, releases, tags, branches or repository settings. Report Kit defects separately. Explicit maintenance authorization applies only to its current task and must not become standing permission.

For instructions-only requests transfer only the necessary project AGENTS.md and context documents (PROJECT, ARCHITECTURE, DECISIONS, TASKS, optionally DESIGN). Prefer selective retrieval; do not download the environment ZIP or copy Skills, plugins, installers or global settings into a project. Preserve existing decisions, add only missing facts and merge compatible instructions with evidence; never import another project's facts.

For project setup with an installed environment, use available components directly. Reuse a machine/profile-bound environment check; do not inventory everything or ask about known installations in every task. Refresh after OS reinstall, machine/profile/CODEX_HOME change, relevant component changes, availability failure or an explicit request. Check only the affected component first for a local failure. Cache data belongs outside project repositories and is not proof of a completed restore.

An explicit request to restore the environment after reinstalling Windows authorizes the Kit components in that restoration: portable rules, roles, Skills and installable plugins. Inspect the target automatically, preview conflicts/dependencies and verify actual results. Do not reinstall bundled/account components blindly; report required login. Additional runtimes/programs require separate authorization. A statement that Windows was reinstalled invalidates prior environment knowledge but is not, by itself, permission to install.

During an explicitly authorized initial environment setup, run the trusted Kit's `scripts/check-environment.ps1 -Refresh -Save` after verifying results. Store readiness only outside repositories; ordinary clone-only/instructions-only requests do not authorize this write. In later tasks use the saved check and current tool catalogue; refresh only as described above.

After substantive authorized changes, briefly record verified decisions, checks and unresolved next steps in existing project context. File presence does not prove freshness. QS reviews the assigned task; never claim persistent supervision between tasks.

## Clone mode and verified completion

Cloning this repository into a project is not installation consent. Treat a clone-only request as source acquisition: verify the requested destination, origin and revision, then stop at that requested result. Do not automatically onboard the project, download the profile ZIP, run install/update/restore/bootstrap, register hooks, or copy Skills into user directories.

Use already installed and available Skills/plugins directly when relevant to the authorized task. Check availability before relying on them. Downloading, installing, reinstalling or updating Skills/plugins requires an explicit user request covering that action; cloning, reading instructions and an ordinary project task do not supply it. If a needed tool is missing, use an available suitable tool or report the specific missing capability; do not silently install a replacement.

Before implementation, derive observable acceptance criteria from the request. Verify the final state, not just commands or intentions: reread written files; inspect destination and source after moves; confirm absence after deletion; check relevant consumers and links after reorganization. For UI work verify the actual rendered result when applicable. A plan, successful exit code or subagent report is not proof of completion.

Maintain requirement-to-evidence coverage without creating unnecessary reports. Correct failures within the authorized scope and rerun affected checks before returning the result. Do not make the user rediscover omissions through repeated requests. Report only observed changes as completed; distinguish PASS, PARTIAL, FAIL, BLOCKED and NOT TESTED. If a required criterion is unverified, do not call the whole task done. Never promise a flawless first attempt or fabricate progress.

This repository is the source for a personal Windows Codex Kit. Preserve the imported source and project isolation. Never include credentials, personal memory files, or project-specific facts in global templates.

Use supported file tools for authorized edits; VS Code and desktop UI are optional. Reuse approval already given for the current task, including explicitly requested commits, releases and removal of superseded releases. Keep the operation within that authorization. Follow the file-operation and tool-failure contract in `core/personal-agents.md`; a policy denial must not be bypassed.

Keep installation scripts compatible with Windows PowerShell 5.1. Preview must be read-only; applying changes must back up managed targets, verify hashes, detect user edits, and stop on conflicts. Do not trust hooks automatically. Test scripts only against temporary profiles and projects.

The project-facing instructions live in `templates/project/AGENTS.md`; reusable workflows live under `.agents/skills/`; agent definitions live under `.codex/agents/`. Update `CONTEXT.md` and `NOT_DONE.md` from verified state only.

Publishing this repository does not update installed profiles or project-local Kit copies. Do not change those copies, external notes or sites unless they are separately included in the user's request.
