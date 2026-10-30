# Codex Kit repository guidance

This repository is the source for a personal Windows Codex Kit. Preserve the imported source and project isolation. Never include credentials, personal memory files, or project-specific facts in global templates.

Use supported file tools for authorized edits; VS Code and desktop UI are optional. Reuse approval already given for the current task, including explicitly requested commits, releases and removal of superseded releases. Keep the operation within that authorization. Follow the file-operation and tool-failure contract in `core/personal-agents.md`; a policy denial must not be bypassed.

Keep installation scripts compatible with Windows PowerShell 5.1. Preview must be read-only; applying changes must back up managed targets, verify hashes, detect user edits, and stop on conflicts. Do not trust hooks automatically. Test scripts only against temporary profiles and projects.

The project-facing instructions live in `templates/project/AGENTS.md`; reusable workflows live under `.agents/skills/`; agent definitions live under `.codex/agents/`. Update `CONTEXT.md` and `NOT_DONE.md` from verified state only.

Publishing this repository does not update installed profiles or project-local Kit copies. Do not change those copies, external notes or sites unless they are separately included in the user's request.
