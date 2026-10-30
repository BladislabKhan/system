# Библиотека ролей Codex

Эти файлы описывают специализации субагентов. Они не запускают агентов автоматически и не заменяют AGENTS.md. Главный агент выбирает профиль по типу задачи, читает его и передаёт субагенту только нужные skills и ограничения.

## Общие правила для всех ролей

- Сначала прочитать применимые AGENTS.md, PROJECT.md, ARCHITECTURE.md, DECISIONS.md и TASKS.md.
- Если существует DESIGN.md или задача касается UX, UI и прототипирования, прочитать DESIGN.md.
- Работать только в текущем проекте и в назначенной области файлов.
- Не менять production, инфраструктуру, секреты и утверждённую архитектуру без отдельного разрешения.
- Не загружать весь каталог skills. Использовать только назначенные профилем skills.
- Если skill, MCP или команда недоступны, сообщить NOT AVAILABLE или NOT TESTED.
- Не выдавать предположение за проверенный результат.
- После работы вернуть: что проверено, какие skills реально использованы, какие файлы изменены, какие проверки выполнены и остаточные риски.

## Категории

- Анализ и архитектура: project-analyst
- UX и прототипирование: project-analyst, ui-designer, figma-specialist
- Интерфейс: ui-designer, composition-inspector
- Реализация: frontend-engineer, backend-engineer, native-desktop-engineer
- Motion и 3D: motion-3d-engineer, game-engineer
- Дизайн-передача: figma-specialist
- Проверка: qa-engineer, quality-supervisor, security-reviewer, web-performance-engineer
- Артефакты и контент: docs-specialist, content-seo-specialist
- Настройка AI-системы: workflow-engineer

