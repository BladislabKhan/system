# Codex Kit

Personal Windows Codex configuration kit. The private GitHub repository is the canonical source; the Obsidian vault keeps one pointer note at `Настройки/CODEX.md`.

## Contents

- `.agents/skills/` — six repeatable workflow Skills and the `init-project` Skill.
- `.codex/agents/` — five pilot TOML agents; `agents/profiles/` retains the 16 original Markdown role profiles.
- `.codex/hooks/` — source scripts for the already-registered global SessionStart and Stop hooks.
- `templates/project/` — reusable project context templates.
- `scripts/` — preview-first install, update, rollback, and project initialization commands.
- `core/` — the small managed block added to the existing global `AGENTS.md`.

## Commands

From PowerShell in this clone, run without `-Apply` to preview. Add `-Apply` only when ready to change the user-level Codex setup:

```powershell
.\scripts\install.ps1
.\scripts\install.ps1 -Apply
.\scripts\update.ps1
.\scripts\update.ps1 -Apply
```

Project initialization requires an explicit target path. `-IncludeDesign` adds `DESIGN.md` when the project has an interface:

```powershell
.\scripts\init-project.ps1 -ProjectPath 'C:\path\to\project'
.\scripts\init-project.ps1 -ProjectPath 'C:\path\to\project' -IncludeDesign -Apply
```

Use `rollback.ps1` with a backup ID shown by the installer to restore managed settings. The scripts must refuse to overwrite files changed outside the kit's last recorded hash.

## Safety and scope

- The project-specific context stays with each project; shared templates contain no project-specific facts.
- Memories remain enabled in the existing Codex configuration and remain supplemental to project instructions.
- Existing global hooks are retained and not duplicated. The installer does not trust hooks automatically.
- `hooks/hooks.json` is the preserved original reference, not an installer input; it is not merged into global hook registrations.
- TOML role instructions inherit the parent session's permissions; they are not a sandbox.
- Plugin packaging, ZIP releases, CI, and deployment are outside v1.
