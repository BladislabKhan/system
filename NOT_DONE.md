# Remaining validation

Reviewed: 2026-10-30. Keep this file while the following checks remain open.

## NOT TESTED in this release

- Enforcement of clone-only and truthful-completion instructions by every future
  model/session. Static contract checks cannot guarantee flawless first-attempt behavior.

- Installing all plugins through real marketplaces on a fresh Windows account.
  Tests use mock CLIs; source inventory is read from the real CLI.
- Real Codex SessionStart/Stop events and a complete new-desktop-session lifecycle
  including failed implementation, correction, retest and cleanup.
- Model-driven onboarding on a real new project. Script tests cover prepared drafts,
  missing files, preservation and repeat runs.
- Fresh-machine Pixel Twin dependency downloads/installation and optional browser
  capture dependencies. Preview and rejection before writes have regression tests.
- Every action in every packaged Skill/plugin and permissions of external services.
- Model behavior in a new session using the revised file-operation instructions.
  Instruction regression checks do not prove that an external tool will allow an action.

## Explicit boundaries

- File tools are authorized by task scope, without a mandatory VS Code dependency.
  Kit instructions cannot remove a tool policy denial; refusal-free execution is not
  a supported guarantee. Do not work around a denied operation with another mechanism.
- This release does not update project-local instructions, installed profiles or
  external notes. An existing editor-only rule stays active in its own copy until an
  authorized update; a note linking a removed release may need its link updated.

- Portable personal rules now live in core/personal-agents.md and are installed with
  routing. Future changes to other global text are not silently exported: review and
  update this canonical portable source when personal rules change.
- Raw config, credentials, sessions, history, memory contents and non-pilot user TOML
  roles are excluded. Separate MCP server registrations need a reviewed setup.
- Hook registrations and trust are not added automatically. Hook scripts remind about
  context files; they do not prove context freshness or completed agent work.
- Python/Node/system tools remain prerequisites. Pixel Twin's bootstrap installs Pillow
  into a Skill-local environment only with explicit -Apply and an existing Python.
- Plugin versions come from current sources. Default/account plugins must appear
  installed and enabled after login; restore does not force-install missing defaults.
- Rollback preserves installed plugins, marketplaces and dependency environments.
- No offline signature; binary assets are outside text-only secret guarantees.

Audit fixes are tracked in docs/audit-resolution.md. Keep PASS for observed checks,
FAIL for reproduced defects and PARTIAL/NOT TESTED for remaining behavior. The release
title “Финал 01” does not override these limits.
