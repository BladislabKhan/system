# Codex Kit system context

Status: IMPLEMENTED WITH VALIDATION LIMITS

Last reviewed: 2026-10-29

## Purpose

Codex Kit packages the personal Codex workflow for Windows. The private GitHub repository is the canonical source. Obsidian keeps one pointer note. Verified project facts remain with each project.

## Verified state

- Private remote: `https://github.com/BladislabKhan/codex-kit`; original baseline commit `1e61728`; packaged implementation commit `559af3d`.
- Local clone: `C:\Users\zxcursad\codex-kit`.
- Obsidian `Настройки` now contains only `CODEX.md`. The external backup at `%LOCALAPPDATA%\CodexKit\backups\20261029-171836\Настройки` contains all 35 original files; every SHA-256 matches its manifest. Installer backups are stored alongside it outside the vault.
- Six original routine Skills plus `init-project` are installed under `~/.agents/skills`. Isolated `codex debug prompt-input` discovered all seven Skills and five TOML agents.
- Sixteen original Markdown role profiles remain in `agents/profiles`; five pilot TOML agents are installed under `~/.codex/agents` and parse successfully.
- Project templates live in `templates/project`. Isolated Windows PowerShell tests covered regular and interface setup, existing-file preservation, repeat runs, and reparse-point rejection.
- Install, update, rollback, and initialization scripts passed isolated Windows PowerShell 5.1 checks. Origin validation requires the exact private HTTPS repository; removed sources and reparse-point paths stop before writes.
- The existing global `~/.codex/AGENTS.md` and `~/.codex/hooks.json` were preserved. The installer added one marked Kit block, retained existing hook registrations, and did not trust hooks.
- Hook scripts passed direct isolated checks for complete and incomplete project context. Execution by real Codex SessionStart/Stop events remains NOT TESTED.
- Local Codex Memories remain enabled in the existing `~/.codex/config.toml`; Kit did not change it.
- An isolated clone of the private GitHub remote fast-forwarded from `559af3d` to `08afbf6` through `update.ps1 -Apply`, then reconciled 16 managed entries; the existing user AGENTS content and hooks.json remained intact.

## Migration principles

- Preserve imported source and decisions; the Git baseline and external SHA-256 backup remain recovery points.
- Never put project-specific facts or memory files in global templates.
- Preview before writing; stop on conflicting user edits, removed sources, or reparse-point paths.
- Keep existing hooks registrations unchanged and never auto-trust hooks.
- TOML role instructions inherit the parent session's permissions; they are not a sandbox.
