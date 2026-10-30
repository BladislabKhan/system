# Migration map: original project rules to the compact kit

This map preserves the responsibilities of the imported `context/AGENTS.md` before reducing the project router. The untouched baseline remains in Git commit `1e61728`; all source files also have an external SHA-256-verified backup.

- Project root, context reading, evidence, unknowns, context updates: `templates/project/AGENTS.md` and `.agents/skills/context-sync/SKILL.md`.
- Code quality, boundaries, safe refactoring, findings, and evidence-based completion: `.agents/skills/clean-code/SKILL.md` and `.agents/skills/finish-task/SKILL.md`.
- Performance routes, measurements, and regression checks: `.agents/skills/site-performance/SKILL.md`.
- Modular development: `.agents/skills/modular-development/SKILL.md`.
- UX, prototype levels, handoff, responsive and accessibility checks: `.agents/skills/prototyping/SKILL.md`, plus the relevant UI/accessibility skills and role profiles.
- Approved-design implementation and `$ponytail`: `templates/project/AGENTS.md` routes to the available frontend/design skills and preserves the minimum-complete-diff rule.
- SEO/metadata routes: `templates/project/AGENTS.md` retains the route to `seo` and `fixing-metadata`; apply them only when available and relevant.
- Git, project isolation, Quality Supervisor first-pass triage, conditional specialist selection, and reporting: `templates/project/AGENTS.md` and `core/global-agents-block.md`.
- First-project onboarding: `.agents/skills/init-project/SKILL.md` and `references/START_PROJECT.md` guide evidence-based drafts; `scripts/init-project.ps1` previews and creates only missing targets from prepared content.

No project-specific facts are added to the reusable templates.

## Финал 03: разделение областей и проверяемый результат

- Исходный Kit, глобальное окружение и проект: `AGENTS.md`, `core/personal-agents.md`,
  `core/global-agents-block.md`, `templates/project/AGENTS.md`, обе версии workflow-engineer.
- Клонирование без установки/onboarding: те же инструкции и Skill `init-project`.
- Только выбранные документы, сохранение пользовательских решений: Skill `init-project`
  и `scripts/init-project.ps1`; совместимое объединение AGENTS требует прочитанного
  дополнения и текущего SHA-256, остальные существующие документы сохраняются.
- Повторное использование окружения, адресная проверка и инвалидирование кеша:
  действующие инструкции выше и `scripts/check-environment.ps1`. Кеш вне репозиториев;
  проверка реального восстановления остаётся в `restore-profile.ps1`.
- Решения, проверки и вопросы после задачи: Skill `finish-task`, проектные контекстные
  документы. Наличие файла не подтверждает актуальность; QS работает в назначенной задаче.
- Текущее разрешение на публикацию/удаление старых выпусков не переносится в будущие
  задачи. Использование Kit в проекте не разрешает менять источник или глобальный профиль.

## 2026-10-30 audit corrections

- Restored staged-diff review, exclusion of unrelated commit changes and the check of
  deployment before ignoring dist in templates/project/AGENTS.md.
- Restored visual-mockup-only boundaries in the template and prototyping Skill.
- Read-only audit/inspection explicitly skips onboarding writes and installation.
- Reviewed personal global rules, including browser isolation and Chisle, live in
  core/personal-agents.md and compose the managed block at installation.
- START_PROJECT now points to the init-project Skill reference; resolve its command
  from a trusted clone instead of assuming it is on PATH.

## File operations in Финал 00

- core/personal-agents.md carries the portable file-tool, existing-authorization,
  scoped-cleanup and policy-denial contract. Routing and project guidance retain it.
- Relevant Skills and workflow/frontend role pairs follow that contract; original
  imported profiles remain recoverable from the baseline Git history.
- Updating the canonical repository does not rewrite project-local Kit copies,
  installed instructions, external notes or platform permissions.

## System: canonical sources and standalone outputs

| Responsibility | Canonical source | Consumer / verification |
|---|---|---|
| Three scopes, clone-only, selective transfer, explicit install authority, readiness invalidation, observable completion | `core/shared-agents.md` | Root AGENTS references it; installer composes it into the global block; project template embeds its generated section |
| Autonomy, browser/project isolation, file operations and policy-denial protection | `core/personal-agents.md` | Installer composes these standalone rules; project template retains the necessary project-specific safety contract |
| Context routing, QS-first selection and bounded review/rework | `core/global-agents-block.md` | Global managed block; project template carries its independently usable project workflow |
| Staged diff, unrelated changes, deployment before dist ignore, mockup-only boundaries | `templates/project/AGENTS.md` | Selectively transferable standalone template; portability test checks explicit obligations |
| Active role behavior | `.codex/agents/*.toml` | Five installed roles; `docs/roles/profiles/` is reference material, not automatic registration |
| Kit component composition | `kit.manifest.json` | Installer/exporter; distinct from each ZIP integrity manifest |

`templates/project/AGENTS.md` is intentionally standalone. Its region between
`SYSTEM-SHARED` markers is generated from `core/shared-agents.md`; edit the canonical
source and run `scripts/sync-instructions.ps1 -Apply`, then `-Check`. This is necessary
output duplication, not a second source. CI checks equality. No installed instructions
or copied project guidance require access to the original working copy.

The router no longer repeats the shared scope/completion paragraphs; it is installed
with shared and personal rules. Root AGENTS reads those canonical sources in this
repository. Skills retain their narrow safety reminders because they can be invoked
independently; blindly deleting those reminders would weaken their contract.

Moved reference roles to `docs/roles/`, the historical release report to `docs/releases/`,
and current context/limits to `docs/status/`. Historical report contents and Git history
retain the old name. `CODEX-KIT` managed markers, `CodexKit` state/backup directories,
profile tags, and the canonical local folder remain stable for compatibility.
