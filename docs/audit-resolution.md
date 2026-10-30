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

## Fresh validation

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

## Limits

Mock tests establish control flow and file protection, not actual marketplace/account
behavior. Dependency installation and browser capture are not performed. Hooks are not
registered or trusted; separate MCP connections require their own supported setup.
See NOT_DONE.md for remaining checks.
