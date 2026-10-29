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
- On 2026-10-29, `update.ps1 -Apply` installed the new QS profile and global routing block with backup `20261029-202818233`. All five installed Kit TOML roles match their source files, the existing global AGENTS text outside the marked Kit block is unchanged, and `hooks.json` SHA-256 is unchanged.
- The existing global `~/.codex/AGENTS.md` and `~/.codex/hooks.json` were preserved. The installer added one marked Kit block, retained existing hook registrations, and did not trust hooks.
- Hook scripts passed direct isolated checks for complete and incomplete project context. Execution by real Codex SessionStart/Stop events remains NOT TESTED.
- Local Codex Memories remain enabled in the existing `~/.codex/config.toml`; Kit did not change it.
- An isolated clone of the private GitHub remote fast-forwarded from `559af3d` to `08afbf6` through `update.ps1 -Apply`, then reconciled 16 managed entries; the existing user AGENTS content and hooks.json remained intact.

## Current task implementation

- Substantive task routing requires Quality Supervisor triage first; simple one-step work stays in the parent session. The parent waits for every selected specialist, gives QS the diff and evidence for review, routes bounded corrections and retests on failure, and closes task threads after review while preserving the installed TOML roles. The wireframe route uses prototyping; frontend and QA roles are conditional.
- init-project automatically onboards projects missing core context: inspect available evidence, prepare drafts, mark gaps UNKNOWN, create only missing files, and preserve existing files. Isolated Windows PowerShell tests cover preview/apply/repeat, interface DESIGN.md, existing-file preservation, and incomplete-draft rejection. Model-generated end-to-end onboarding remains PARTIAL.
- scripts/export-profile.ps1 and scripts/restore-profile.ps1 package a portable ZIP with the Kit, Skills that contain SKILL.md, five Kit agents, enabled plugin IDs, GitHub marketplace sources, and allowlisted preferences. Credentials, raw config.toml, memories, history, hook registrations, user agents, and machine-specific paths are excluded.
- The archive manifest hashes every member and enforces path, entry-count, and size limits. Restore runs from the private Git clone; Apply checks the ZIP against the exact GitHub Release asset digest before extraction or writes, then compares packaged Kit files with the clone. There is no offline signature; trust rests on the private GitHub account and release metadata.
- Profile restore tests pass 65 assertions using isolated temporary profiles and mock CLIs, covering preview, allowlists, legacy and versioned release tags, digest mismatch, auth requests, missing marketplace, resume, conflicts, atomic writes, idempotency, byte-exact config rollback, and rollback conflict handling.
- The exporter and restore accept legacy `profile-YYYYMMDD` tags and versioned `profile-YYYYMMDD-vN` tags; malformed version suffixes are rejected. The exporter keeps the date-only default, so a same-day follow-up release must pass the next `-vN` explicitly.
- After the local update, `codex debug prompt-input` contains the new QS/wait-all/cleanup rules and Skill references. The diagnostic does not enumerate the agent roster; discovery in a newly started desktop session remains PARTIAL.
- Published archive `profile-20261029-v2` points to commit `edc8584`; its canonical asset digest matches the local ZIP. Isolated real-digest Apply/rollback restored and removed 2,775 profile files; 5 marketplace and 21 plugin commands went through a mock Codex CLI. The legacy `profile-20261029` release remains unchanged; real plugins were not installed.
- Gitleaks 8.30.1 scanned current source and the v2 ZIP through archive depth 3: PASS, 0 findings. Binary payloads remain outside text-secret guarantees.
- Current NOT_DONE.md records task routing and agent lifecycle in a new desktop session as PARTIAL, hooks runtime as NOT TESTED, model onboarding as PARTIAL, live plugin installation as NOT TESTED, and offline archive authenticity as unavailable.
- Profnavigator was not changed.

## Migration principles

- Preserve imported source and decisions; the Git baseline and external SHA-256 backup remain recovery points.
- Never put project-specific facts or memory files in global templates.
- Preview before writing; stop on conflicting user edits, removed sources, or reparse-point paths.
- Keep existing hooks registrations unchanged and never auto-trust hooks.
- TOML role instructions inherit the parent session's permissions; they are not a sandbox.
