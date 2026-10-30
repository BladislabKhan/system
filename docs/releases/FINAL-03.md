# Codex Kit — Финал 03

Дата проверки: 2026-10-30. Выпуск `profile-20261030-v4`.
Область: исходный Kit, изолированные тестовые цели, архив и публикация. Активный профиль,
рабочие проекты, браузерные сессии и установленные сторонние Skills не изменялись.
Новые программы и плагины в рабочее окружение не устанавливались.

## Повторная проверка прежнего аудита

| Замечание | Состояние | Доказательство | Действие |
|---|---|---|---|
| Неполный список плагинов | До задачи был live CLI; теперь есть сверка config, точные ID, excluded/builtin/account | `test-environment.ps1`; реальный read-only CLI и export | Не считать старые числа нормой; несовпавшие config ID не преобразовывать в aliases |
| Ложное complete | Уже исправлено; целевые корни и фактические файлы проверяются повторно | `test-profile.ps1`: удалённый файл, смена корней, repeat/resume | Сохранено; новый advisory cache не используется как доказательство restore |
| Exit code вместо результата установки | Уже была проверка installed/enabled; встроенные теперь также не force-install | Mock false-success/default regressions; свежий CLI | Разделены installed/enabled, session discovery, service login; последние не выдумываются |
| Потерянные правила | Уже возвращены staged diff, посторонние изменения, dist/deployment и visual-only | `test-portability.ps1`, [карта правил](migration-map.md) | Сохранены; добавлено разделение трёх областей |
| Личные правила не переносились | Уже переносится reviewed `core/personal-agents.md` вместе с router | Managed-block, conflict/backup/rollback tests | Не экспортировать сырые сессии/секреты; сохранять внешний текст, конфликтующие правки не затирать |
| Зависимости Skills | Awesome toolkit/license и Pixel bootstrap уже добавлены; теперь единый probe/перечень | Manifest, prerequisite tests, реальный Python/Pillow probe | [Зависимости](DEPENDENCIES.md); venv не копируется; runtime отдельно разрешается |
| Cursor/чужие пути | Архивные overrides уже исправлены для update-cli-config/create-subagent/web-clone | Чтение overrides, export source equality, headless loader test | Не менять всю установленную коллекцию; неподтверждённые workflows NOT TESTED |
| Hooks/контекст | Нет активной регистрации; есть пример и reminder scripts | 25 assertions: реальные subprocess hooks с synthetic JSON, dedup шаблона | Не выдавать за Codex lifecycle; наличие контекста не равно свежести; QS не постоянный сервис |

Снимок окружения этого компьютера: CLI показывает 31 installed/enabled компонент,
сверка содержит 34 строки. Три config-only ID: `expo@openai-curated`,
`game-studio@openai-curated`, `github@openai-curated`. Это расхождения текущего профиля,
не команды на установку и не доказанные aliases. Readiness plugins = PARTIAL;
core (7 Skills + 5 ролей), Pixel и Awesome = AVAILABLE по проверенным признакам.
Кеш активного профиля при аудите не сохранялся. GitHub plugin реально прочитал приватный
репозиторий в текущей сессии; это не проверка авторизации остальных сервисов.

## Изменения этого выпуска

- Разделены исходный Kit, глобальное окружение и проект в core/router/template,
  релевантных Skills и workflow-role. Поручение обновления Kit не становится постоянным.
- Readiness/preflight: цель, конфликты, зависимости, план, отдельные состояния плагинов.
  Кеш вне репозиториев, привязан к машине/Windows/профилю; targeted refresh и invalidation.
  Повторное использование не требует полной инвентаризации каждого нового проекта.
- Instructions-only: выбор документов; existing skip; reviewed AGENTS merge с expected
  SHA-256, сохранением исходных байтов и backup вне проекта. Защищены Kit/global targets.
- Русский README содержит пять разных сценариев, команды, область записи, авторизацию
  и способ проверить результат. Предыдущий итоговый документ сохранён в backup и удалён
  из актуального комплекта. История исходников не переписывается.

## Семь сценариев приёмки

| Сценарий | Проверка | Граница доказательства |
|---|---|---|
| Clone-only без install/onboarding/commit/push | Статический контракт root/core/template/Skill | Не является тестом поведения всех будущих моделей |
| Только инструкции | Реальные файловые операции в fixture, hashes source/global неизменны | Изолированный проект, не пользовательский сайт |
| Сохранение инструкций при merge | UTF-8/UTF-16, original bytes, backup, expected hash, malformed/different block, repeat | Смысловая совместимость требует прочтения агентом |
| Второй проект без reinstall/повторной inventory | Cache fixture считает вызовы CLI; targeted core не вызывает plugins | Отсутствие повторных вопросов — инструкция, не механическая гарантия |
| Смена профиля/Windows | CODEX_HOME, machine/OS identity и explicit os-reinstall invalidation | Переустановка Windows физически не выполнялась |
| Полное восстановление по поручению | Preview без записей; Apply, repeat, deleted-file, changed-root, conflict, interruption/resume, rollback | CLI/GitHub в тестах подменены; real marketplace install NOT TESTED |
| Различение сценариев README | Независимое чтение команд и сопоставление с scripts/instructions | Текстовое review, не пользовательское usability-исследование |

## Воспроизводимые проверки

Из корня доверенного репозитория, Windows PowerShell 5.1:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/profile/test-profile.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/profile/test-environment.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/test-init-project.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/test-hooks.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/test-portability.ps1
node tests/test-playwright-loader.mjs
```

Результаты до публикации: profile 87, environment 20, project 68, hooks 25 assertions;
portability и headless loader — PASS. Проверки restore включают безопасные ZIP пути,
хеши/размеры, trust mismatch до записи, секреты, конфликты и защиту отката. Тестовые
CLI проверяют ветвления, но не доказывают реальную установку marketplace.

В текущем цикле выявлены реальные ошибки: PS5.1 `File.Replace` отвергал null backup;
исправлено использованием явного backup path, повторно проверено QS. Native quoting
Python probe также дало ошибку; исправлено выражение разделителя, реальный изолированный
probe подтвердил Python 3.12/Pillow 11.3.0. Ошибки не были переименованы в PASS без ретеста.
QS также обнаружил, что пустой config в новой цели давал ложный NOT TESTED preflight:
исправлена нормализация пустого списка, добавлены проверки плана REUSE/INSTALL/LOGIN.

Независимый QS review исходников и указанных тестов: PASS. Итог проверки пакета,
SHA коммита, SHA-256 ZIP, результат
повторного скачивания и очистка фиксируются в release notes после выполнения этих
операций. Этот документ не подменяет последующую проверку опубликованного asset.

## Публикация и восстановимость

Backup вне пакета: `LOCALAPPDATA/CodexKit/backups/before-final03-20261030`.
Сохранены пять старых ZIP, их размеры/хеши/проверенные manifest, tag object и peeled
commit SHA, Git bundle и текущий release JSON. Bundle восстановлен в отдельную копию,
пять tag object и пять commit совпадают. Описания четырёх давно удалённых релизов
недоступны; они не выдуманы. Текущий на старте «Финал 01» сохранён с описанием/asset.

Новый архив должен совпасть с проверенным коммитом, пройти manifest/hash/path и secret
checks, затем быть опубликован и скачан заново. Только после этого удаляются старые
profile-релизы и соответствующие пять тегов, локально и на GitHub. Другие ветки и теги
не входят в очистку. Backup содержит RECOVERY.md; старый ZIP сам по себе не восстанавливает
онлайн-доверие к digest ранее удалённого asset.

## NOT TESTED и риски

Новая Windows, реальная установка всех marketplace-компонентов, вход во все сервисы,
actual Codex hook dispatch/trust, все workflows всей коллекции, model compliance в
будущих задачах. Scripts/fixtures и статические правила не доказывают эти свойства.
Текстовый secret scan и gitleaks не являются гарантией отсутствия секретов в бинарных
ресурсах. Наличие hooks/контекста не доказывает активацию/актуальность. Полные границы:
[NOT_DONE.md](../NOT_DONE.md). Политики инструментов не отключаются и не обходятся.
