# Codex Kit system context

Status: IMPLEMENTED WITH VALIDATION LIMITS

Last reviewed: 2026-10-29

## Purpose

Codex Kit packages the existing personal Codex workflow for Windows. The private GitHub repository is the canonical source. Obsidian holds one pointer note. Project facts and decisions remain inside each project.

## Verified state

- Private remote: `https://github.com/BladislabKhan/codex-kit`; baseline commit `1e61728` contains the 35 original files before restructuring.
- Local clone: `C:\Users\zxcursad\codex-kit`.
- Original source backup: `%LOCALAPPDATA%\CodexKit\backups\20261029-171836`; all 35 file hashes matched the source. A second install backup is `%LOCALAPPDATA%\CodexKit\backups\20261029-173501850`.
- Six original routine Skills are preserved under `.agents/skills`; the `init-project` Skill adds a guarded one-time initializer. All seven are installed under `~/.agents/skills` and source hashes match.
- Sixteen original Markdown role profiles remain under `agents/profiles`; five TOML pilot agents are installed under `~/.codex/agents` and parse successfully.
- Reusable context templates are under `templates/project`. `init-project.ps1` was exercised on isolated temporary projects, including existing-file conflict, repeat-run, and interface-template cases.
- The existing global `~/.codex/AGENTS.md` was preserved with one marked Kit block. Existing `~/.codex/hooks.json` registrations were retained; the installer does not add registrations or trust hooks.
- Hook scripts passed isolated full/incomplete-context checks. Real Codex SessionStart/Stop event execution remains NOT TESTED.
- Local Codex Memories remain enabled in the existing `~/.codex/config.toml`; Kit does not change that configuration.

## Installation and validation state

The installer completed and its managed file hashes match the repository. Preview mode made no changes. Install, update, rollback, and project initialization scripts passed isolated Windows PowerShell checks. The remote update path and Codex's discovery in a fresh live session remain NOT TESTED until separately verified.

## Migration principles

- Preserve imported source and decisions; Git baseline and the external backup remain rollback points.
- Never put project-specific facts or memory files in global templates.
- Preview before writing; stop on conflicting user edits.
- Keep existing hooks registrations unchanged and never auto-trust hooks.
- TOML role instructions inherit the parent session's permissions; they are not a sandbox.
