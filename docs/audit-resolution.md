# Audit resolutions — 2026-10-30

Scope: fix the audited sources and publish the portable profile. No active-profile
update or real plugin installation. Installed third-party Skills remain untouched;
reviewed corrections apply to archive copies.

| Finding | Resolution | Acceptance evidence |
|---|---|---|
| Config had 21 entries vs live 31 plugins | Live installed/enabled inventory is the plugin source; config supplies allowlisted preferences | Fixture regression and real export/manifest comparison |
| Lost Git and visual-only rules | Restore staged diff, unrelated changes, dist and mockup boundaries; read-only mode | Portability test and instruction review |
| Old complete bypassed current checks | Target-bound state; verify files, Kit, preferences and plugins again | Removed-file and changed-root regressions |
| Plugin exit0 treated as installation proof | Verify installed/enabled inventory; account defaults not force-installed | False-success and missing-default regressions |
| External Skill resources missing | Bundle Awesome library/license; explicit Pixel prerequisite and bootstrap | Toolkit/rollback and prerequisite tests |
| Wrong Codex/Windows instructions | Reviewed config/subagent/web-clone/Pixel overrides; headless-only launcher | Packaged overrides and launcher test |
| Personal rules not portable | Include reviewed personal rules in managed global block | Managed-block and existing-text checks |

Cloudflare uses a reviewed local marketplace pointing to the public OpenAI plugin
source. It is not treated as built-in. Account authentication remains with the user.

## Original profile validation (profile-20261030-v1)

- Windows PowerShell 5.1 profile regression: 86 assertions PASS, with isolated fixtures
  and mocked Codex/GitHub commands.
- Project initialization: four scenarios PASS; personal rules/bootstrap preview and
  headless-only launcher checks PASS. All PowerShell sources parse successfully.
- Real export preview: 31 installed/enabled plugins from nine marketplaces, including
  five account/default entries. Source secret scan: no findings.
- Final archive integrity, independent review and publication evidence are recorded
  in the release notes, together with the asset SHA-256.

The release process verifies every archive member, live plugin inventory and the GitHub
asset digest before deleting previous releases. Git history and tags are retained.

## File-operation follow-up (profile-20261030-v2, Финал 00)

- Supported file tools can edit code/configuration within the authorized task. VS Code
  is optional; a technical editor timeout does not itself block file editing.
- Reuse existing authorization, including explicitly requested commit/publication and
  superseded-release removal. Scoped cleanup still verifies absolute paths, links,
  consumers and user data; a cache/build/dist name alone does not authorize deletion.
- Distinguish automatic policy rejection from technical failure. A denied operation
  must not be retried through another tool, shell, encoding, credential or profile to
  evade the denial. Continue independent work and report the reason actually supplied.
- Align root/core/template guidance, clean-code/finish-task and workflow/frontend role
  pairs. The portable contract is checked by tests/test-portability.ps1.
- Canonical Kit did not contain an editor-only rule. Such a rule in a project-local
  copy is outside this repository-only change and is not silently overwritten.

Fresh test results, independent QS verdict and final archive/download digests are
recorded in this release's notes. No platform-permission change or live policy-denial
reproduction is claimed. Publishing does not update external notes or installed copies.

## Limits

Финал 01 (profile-20261030-v3) makes clone-only acquisition explicit: no automatic
onboarding, profile downloads or installation; relevant installed tools can be used.
Root, global, project and workflow instructions require final-state evidence for
each requested outcome, correction/retest and honest partial/unverified status.
Fresh validation and archive provenance are recorded in the release notes.

Mock tests establish control flow and file protection, not actual marketplace/account
behavior. Dependency installation and browser capture are not performed. Hooks are not
registered or trusted; separate MCP connections require their own supported setup.
See NOT_DONE.md for remaining checks.
