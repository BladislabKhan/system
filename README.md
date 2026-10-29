# Codex Kit

Personal Windows Codex configuration kit. The private GitHub repository is the canonical source; the Obsidian vault keeps one pointer note at `Настройки/CODEX.md`.

## Contents

- `.agents/skills/` — six repeatable workflow Skills and the `init-project` Skill.
- `.codex/agents/` — five pilot TOML agents; `agents/profiles/` retains the 16 original Markdown role profiles.
- `.codex/hooks/` — source scripts for the already-registered global SessionStart and Stop hooks.
- `templates/project/` — reusable project context templates.
- `scripts/` — preview-first install, update, rollback, project initialization, and portable profile export/restore commands.
- `core/` — the small managed block added to the existing global `AGENTS.md`.

## Commands

From PowerShell in this clone, run without `-Apply` to preview. Add `-Apply` only when ready to change the user-level Codex setup:

```powershell
.\scripts\install.ps1
.\scripts\install.ps1 -Apply
.\scripts\update.ps1
.\scripts\update.ps1 -Apply
```

For the first substantive task in a project with missing context, the router runs the onboarding Skill automatically. It inspects the project and creates only missing files from verified evidence. `-PreparedContentDirectory` supplies complete drafts; without it the script keeps its blank-template mode for explicit manual setup. `-IncludeDesign` adds `DESIGN.md` for interface projects:

```powershell
.\scripts\init-project.ps1 -ProjectPath 'C:\path\to\project'
.\scripts\init-project.ps1 -ProjectPath 'C:\path\to\project' -IncludeDesign -Apply
.\scripts\init-project.ps1 -ProjectPath 'C:\path\to\project' -PreparedContentDirectory "$env:LOCALAPPDATA\CodexKit\staging\project-context-unique"
.\scripts\init-project.ps1 -ProjectPath 'C:\path\to\project' -PreparedContentDirectory "$env:LOCALAPPDATA\CodexKit\staging\project-context-unique" -Apply
```

Use `rollback.ps1` with a backup ID shown by the installer to restore managed settings. The scripts must refuse to overwrite files changed outside the kit's last recorded hash.

## Task and subagent lifecycle

- Simple one-step work stays in the parent session. For substantive work, QS triages first and remains the quality gate through the final review; only the relevant Skills and specialists are used.
- The parent waits for all selected specialists, then gives QS the diff and their evidence. QS returns `PASS`, `FAIL`, or `PARTIAL`; failed work gets a bounded correction and a focused recheck before QS reviews again.
- Keep at most two specialists active and three task subagents total, including QS. Close task-specific agent threads after review and evidence collection; installed TOML roles remain available for future tasks.
- Do not present the final task result before QS's verdict and cleanup. Report any remaining active thread or `NOT TESTED` check.

## Windows profile archive

Export the current user-managed Skills, five Kit agents, enabled plugins, and portable allowlisted preferences to one ZIP. The exporter omits the raw `config.toml`, auth/session data, memories, history, local caches, and machine-specific paths. It previews first:

```powershell
.\scripts\export-profile.ps1 -OutputPath "$env:LOCALAPPDATA\CodexKit\archives\codex-kit-profile.zip" -ReleaseTag 'profile-20261029-v2'
.\scripts\export-profile.ps1 -OutputPath "$env:LOCALAPPDATA\CodexKit\archives\codex-kit-profile.zip" -ReleaseTag 'profile-20261029-v2' -Apply
```

For each release, export with that release's tag, then upload the asset as `codex-kit-profile.zip`. Current private asset: [profile-20261029-v2 ZIP](https://github.com/BladislabKhan/codex-kit/releases/download/profile-20261029-v2/codex-kit-profile.zip). Legacy `profile-YYYYMMDD` tags remain valid; follow-up releases use `profile-YYYYMMDD-vN`. The exporter keeps the legacy date-only default; when that date already has a release, pass the next `-vN` explicitly. The Obsidian pointer note records the verified SHA-256.

After reinstalling Windows, install Git, Codex CLI, and GitHub CLI. Sign in with access to the private repository, clone the Kit, and check out the Git tag matching the profile release. Run the restore script from that clone. Preview does not change the profile; Apply checks the archive SHA-256 against the exact GitHub Release asset before extraction or writes, then confirms every packaged Kit file matches the trusted clone. Plugins are installed from their configured marketplaces; if Codex asks for authentication, sign in and rerun restore.

```powershell
gh auth login
gh repo clone BladislabKhan/codex-kit "$env:LOCALAPPDATA\CodexKit\codex-kit"
Set-Location "$env:LOCALAPPDATA\CodexKit\codex-kit"
git checkout profile-20261029-v2
New-Item -ItemType Directory -Force -Path "$env:LOCALAPPDATA\CodexKit\archives" | Out-Null
gh release download profile-20261029-v2 --repo BladislabKhan/codex-kit --pattern codex-kit-profile.zip --dir "$env:LOCALAPPDATA\CodexKit\archives"
.\scripts\restore-profile.ps1 -ArchivePath "$env:LOCALAPPDATA\CodexKit\archives\codex-kit-profile.zip"
.\scripts\restore-profile.ps1 -ArchivePath "$env:LOCALAPPDATA\CodexKit\archives\codex-kit-profile.zip" -Apply
```

Do not run a restore script from inside the downloaded ZIP. Use the script from the cloned repository; the archive is treated as data until its trusted GitHub digest is verified.

The restore process preserves differing existing files and stops on conflicts. Keep the ZIP outside the Obsidian vault. The returned `RollbackId` can remove only unchanged files created by that restore and restore the Kit-managed backup; installed plugins and marketplaces remain for manual removal.

```powershell
.\scripts\restore-profile.ps1 -RollbackId 'yyyyMMdd-HHmmssfff'
.\scripts\restore-profile.ps1 -RollbackId 'yyyyMMdd-HHmmssfff' -Apply
```

## Safety and scope

- The project-specific context stays with each project; shared templates contain no project-specific facts.
- Memories remain enabled in the existing Codex configuration and remain supplemental to project instructions.
- Existing global hooks are retained and not duplicated. The installer does not trust hooks automatically.
- `hooks/hooks.json` is the preserved original reference, not an installer input; it is not merged into global hook registrations.
- The ZIP is a portability snapshot, not a full Windows or Codex profile backup. It includes Kit sources, Skills that contain `SKILL.md`, the five Kit roles, enabled plugin IDs, GitHub marketplace URLs, and allowlisted preferences. It excludes the raw `config.toml`, user global `AGENTS.md`, hook registrations, user TOML agents, auth/session data, memory contents, and history.
- The ZIP manifest verifies file sizes and hashes. Before applying, restore compares the whole archive against GitHub's SHA-256 digest for the exact private release asset named in the manifest. This trusts the private GitHub repository and locally signed-in GitHub account; it is not an offline digital signature.
- Marketplace restore accepts HTTPS GitHub owner/repository sources only. Preview lists plugin IDs and marketplace hosts before applying.
- Export scans readable text for high-confidence secret patterns and removes sensitive URL query values. Binary Skill assets remain intact and cannot be proven secret-free by text scanning; review the final private release before sharing it.
- Restore caps ZIPs at 10,000 entries, 512 MiB uncompressed total, and 64 MiB per entry. Profile files use staged hash checks and atomic replacement; config preimages stay in `%LOCALAPPDATA%\CodexKit\profile-restores` outside the vault.
- TOML role instructions inherit the parent session's permissions; they are not a sandbox.
- Plugin payloads are fetched from their original marketplaces; the profile ZIP stores a safe install manifest, not authentication state.
