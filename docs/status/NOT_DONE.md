# System — remaining validation

Reviewed: 2026-10-30. Keep this file while the following checks remain open.

## NOT TESTED in this release

- Enforcement of clone-only and truthful-completion instructions by every future
  model/session. Static contract checks cannot guarantee flawless first-attempt behavior.

- Installing all plugins through real marketplaces on a fresh Windows account.
  Tests use mock CLIs; source inventory is read from the real CLI.
- Real Codex SessionStart/Stop dispatch and trust in a new desktop session.
  Script subprocesses with synthetic JSON events are tested separately. The current
  task's QS correction/retest is evidence for this task, not future-session behavior.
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

- Portable shared and personal rules live in core/shared-agents.md and core/personal-agents.md and are installed with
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

Historical audit fixes are tracked in docs/releases/FINAL-03.md; current reorganization evidence is in docs/releases/SYSTEM-01.md. Keep PASS for observed checks,
FAIL for reproduced defects and PARTIAL/NOT TESTED for remaining behavior. A release title does not override these limits.

- Full application of the real legacy profile archive with all external plugins is NOT TESTED. Its release and tag were removed at the owner's request on 2026-10-31; the backup no longer has an online release for provenance verification. Do not bypass provenance checks. The legacy installed Kit upgrade/rollback fixture uses a pinned historical commit and remains available. Cross-version archive application through a different trusted checkout is intentionally rejected. Legacy v4 preview left empty state directories; current restore preview fixes this with a regression check.

- Readiness is advisory: file/directory metadata detects some changes, not every
  upstream/account change. Explicit component changes/errors require refresh; session
  tool availability and service login must be checked when used. No cache can establish
  a completed restore. A Windows reinstall statement is not installation consent.
- Instructions constrain agent behavior but are not an operating-system permission
  boundary. Clone-only and source-read-only rules cannot guarantee every future model.
