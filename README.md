# Codex Kit

Personal Windows Codex configuration. This private repository is the source of truth;
project facts stay with each project. Current release: **[Финал 01](https://github.com/BladislabKhan/codex-kit/releases/tag/profile-20261030-v3)**.

## What it restores

For a clone-only request, acquire and verify the source and stop there. Cloning is not
permission to install plugins/Skills, restore a profile or initialize project context.
Use relevant installed capabilities directly. Downloads, installations and updates
require an explicit request; the restoration procedures below are opt-in only.
If cloning is explicitly combined with implementation or context preparation, complete
that requested work too; this does not implicitly authorize installation.

Completion means verified requested outcomes: reread written files, check moved/deleted
paths and affected links, and test the applicable behavior. Correct omissions before
reporting success. A plan, command exit code or agent report alone is insufficient.

- Seven Kit Skills, five pilot TOML roles and the 16 original Markdown role references.
- Portable personal rules (browser isolation, autonomy, verification and Chisle) plus
  task routing in one managed global AGENTS block. Existing text outside it is preserved.
- User Skills, with reviewed Codex/Windows overrides applied only to archive copies.
- Awesome Design.md references, including their MIT license and source commit.
- Actual installed/enabled plugins from the CLI inventory, including remote/account
  plugins. Default/account entries are verified instead of forcibly installed.
- Allowlisted preferences: memories enabled-state and locale, not raw config.toml.

The ZIP is a portable configuration package, not a full machine backup. Plugin payloads
come from their marketplaces; upstream versions may change. Credentials, sessions,
history, memory contents, non-pilot user TOML roles, hook registrations and separate
user MCP configurations are not copied.

## Work modes and context

Read-only inspection/audit never authorizes context creation or installation.
Implementation/context-preparation can initialize missing context with init-project.
Existing files are preserved; unsupported facts stay UNKNOWN.

For substantive work: QS triage → only relevant specialists → wait for every result →
independent QS review → bounded correction/retest when needed → finish task threads.
Simple tasks stay in the parent. At most two specialists run concurrently and three
task subagents total including QS. Keep facts and next steps in PROJECT, ARCHITECTURE,
DECISIONS, TASKS and relevant DESIGN; read them on subsequent tasks. Roles are instructions,
not extra permissions or a permanent background service.

## File tools and tool policy

Authorized code/configuration edits can use supported file tools such as apply_patch
or direct filesystem writes; VS Code and desktop capture are optional. Existing task
authorization covers routine edits and verified disposable-output cleanup in that
scope. Check exact paths, links, consumers and user data before moving or deleting.
Do not ask for the same permission again merely because the editing tool changes.

A technical UI timeout and a policy denial are different. A timeout permits an
available supported file tool for an otherwise authorized edit. A policy denial stops
that operation: do not evade it through another tool, shell, encoding or profile.
Report the actual reason, or UNKNOWN, and continue independent permitted work. The Kit
does not change platform permissions and cannot guarantee refusal-free execution.

Publishing or downloading this release does not update installed instructions or
project-local Kit copies. Existing local editor-only rules require a separately
authorized update of that copy. No project files or external notes are migrated here.

## Restore after reinstalling Windows

Prerequisites: Git, GitHub CLI, a supported Codex CLI and private repository access.
Sign in yourself when requested. Run restoration from a trusted clone matching the
release tag, never from inside the ZIP.

```powershell
gh auth login
gh repo clone BladislabKhan/codex-kit "$env:LOCALAPPDATA\CodexKit\codex-kit"
Set-Location "$env:LOCALAPPDATA\CodexKit\codex-kit"
git checkout profile-20261030-v3
New-Item -ItemType Directory -Force -Path "$env:LOCALAPPDATA\CodexKit\archives" | Out-Null
gh release download profile-20261030-v3 --repo BladislabKhan/codex-kit --pattern codex-kit-profile.zip --dir "$env:LOCALAPPDATA\CodexKit\archives"
.\scripts\restore-profile.ps1 -ArchivePath "$env:LOCALAPPDATA\CodexKit\archives\codex-kit-profile.zip"
.\scripts\restore-profile.ps1 -ArchivePath "$env:LOCALAPPDATA\CodexKit\archives\codex-kit-profile.zip" -Apply
```

Preview leaves the user profile unchanged; validation uses temporary staging outside
the vault. Apply checks GitHub's release-asset SHA-256 before extraction/writes and
compares packaged Kit sources with the clone. Conflicting existing files stop restore.
Resume after resolving authentication or prerequisites. Old complete records are not
proof: current target paths, files, preferences and installed/enabled plugins are checked.

Pixel Twin requires Python 3.10+ and Pillow >=10,<12. Environments are not copied between
Windows installations. Missing dependencies produce prerequisite-required. Review the
packaged Skill's bootstrap.ps1, preview it, then explicitly run -Apply to create its
local environment from an existing Python. -PythonPath accepts a real Python executable
when PATH has only a Windows Store alias. Kit does not install system Python. Browser
capture additionally needs available Node/Playwright/browser tools.

Hooks are copied but not registered or trusted automatically. Separate MCP servers and
account connections need their own supported setup/login. See [remaining checks](NOT_DONE.md).

## Install, update and rollback

For Kit rules/roles/Skills only, without the personal archive:

```powershell
.\scripts\install.ps1
.\scripts\install.ps1 -Apply
.\scripts\update.ps1
.\scripts\update.ps1 -Apply
.\scripts\rollback.ps1 -BackupId 'yyyyMMdd-HHmmssfff'
.\scripts\rollback.ps1 -BackupId 'yyyyMMdd-HHmmssfff' -Apply
```

Update requires a clean checkout tracking an origin branch. After a detached release
restore, switch to the intended branch only when you want an update. Managed hashes and
backups live outside the vault. Existing global AGENTS text and hooks are preserved.

Profile restore prints its own RollbackId:

```powershell
.\scripts\restore-profile.ps1 -RollbackId 'yyyyMMdd-HHmmssfff'
.\scripts\restore-profile.ps1 -RollbackId 'yyyyMMdd-HHmmssfff' -Apply
```

Rollback removes unchanged files created by that restore and restores managed backups.
Plugins, marketplaces and subsequently installed dependency environments remain. A
different target profile or edited files cause a conflict.

## Export and project setup

```powershell
.\scripts\export-profile.ps1 -OutputPath "$env:LOCALAPPDATA\CodexKit\archives\new-profile.zip" -ReleaseTag 'profile-20261030-v3'
# Add -Apply only to create ZIP; export does not install the profile.
.\scripts\init-project.ps1 -ProjectPath 'C:\path\to\project'
.\scripts\init-project.ps1 -ProjectPath 'C:\path\to\project' -PreparedContentDirectory "$env:LOCALAPPDATA\CodexKit\staging\unique-drafts" -Apply
```

Use a new versioned tag for a future release. Never overwrite an archive or release tag.
-IncludeDesign adds DESIGN.md. Without prepared drafts, explicit manual setup creates
blank templates. Keep archives outside Obsidian.

Export uses live inventory as the plugin source; config supplies only allowlisted
preferences. Unknown sources or policies stop export. Cloudflare's local marketplace is included
in the clone; remote marketplaces are not fabricated as Git URLs.

## Validation and safety

See [audit resolutions](docs/audit-resolution.md) and [verified state](CONTEXT.md).
Tests use temporary fixtures and mocked CLIs, never real plugin installation:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\profile\test-profile.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-init-project.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-portability.ps1
node .\tests\test-playwright-loader.mjs
```

ZIP limits: 10,000 entries, 512 MiB uncompressed total, 64 MiB per entry. Paths, sizes,
hashes, reparse points and destination conflicts are checked. Export scans readable
text and redacts sensitive query values; binary assets cannot be guaranteed secret-free
by text scanning. GitHub digest is account/release trust, not an offline signature.
Complete means verified restore conditions, not that every plugin action, hook or
Skill workflow has been exercised.

Previous GitHub releases are superseded by Финал 01 and removed only after its asset is
verified. Git history/tags remain. An old local ZIP loses its online digest authority
when its release is removed; use the current verified release for restoration.
