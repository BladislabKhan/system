# Архитектура

Статус: UNKNOWN

Последняя проверка: UNKNOWN

## Стек

- Язык: UNKNOWN
- Фреймворк: UNKNOWN
- Runtime: UNKNOWN
- Менеджер пакетов: UNKNOWN
- База данных: UNKNOWN
- Hosting или deployment: UNKNOWN

## Структура репозитория

| Область | Путь | Назначение | Доказательство |
| --- | --- | --- | --- |
| Точка входа | UNKNOWN | UNKNOWN | UNKNOWN |
| Исходный код | UNKNOWN | UNKNOWN | UNKNOWN |
| Тесты | UNKNOWN | UNKNOWN | UNKNOWN |
| Assets | UNKNOWN | UNKNOWN | UNKNOWN |
| Конфигурация | UNKNOWN | UNKNOWN | UNKNOWN |

## Структура приложения

Frontend: UNKNOWN

Backend: UNKNOWN

Управление состоянием: UNKNOWN

Маршрутизация: UNKNOWN

Поток данных: UNKNOWN

## Модульная архитектура

Заполняй по фактической структуре проекта. Модуль определяется самостоятельной
ответственностью и границами изменений, а не обязательной парой CSS и JavaScript.

### Модули проекта

| Модуль | Ответственность | Путь | Публичный интерфейс | Зависимости | Доказательство |
| --- | --- | --- | --- | --- | --- |
| UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN | UNKNOWN |

### Правила зависимостей

- Верхний слой собирает функции из модулей, но не обращается к их внутренним деталям.
- Связь проходит через props, события, функции, интерфейсы или API.
- Общий код выносится только после подтверждения устойчивой общей ответственности.
- UI не содержит несвязанную бизнес-логику.
- API и интеграции не размазываются по UI-компонентам.
- `shared` не импортирует конкретные feature-модули.
- Циклические зависимости запрещены.
- Исключения фиксируются в `DECISIONS.md`.

### Общие модули

- UI: UNKNOWN
- стили и токены: UNKNOWN
- API: UNKNOWN
- состояние: UNKNOWN
- утилиты: UNKNOWN
- модели и валидация: UNKNOWN
- тестовые helpers: UNKNOWN

### Shopify, если применимо

- Sections: UNKNOWN
- Snippets: UNKNOWN
- Templates: UNKNOWN
- Assets: UNKNOWN
- Schema и настройки секций: UNKNOWN
- Lifecycle редактора: UNKNOWN
- Правила подключения общих ресурсов: UNKNOWN

Не создавай отдельный CSS или JavaScript только ради симметрии. Фиксируй в карте
только реально существующие модули и подтверждённые зависимости.

## Метаданные и SEO

Заполняй этот раздел только для проектов с публичными страницами и только по фактам.

### Источник данных

- Общие настройки сайта: UNKNOWN
- Production-домен: UNKNOWN
- Язык сайта: UNKNOWN
- Механизм формирования metadata: UNKNOWN
- Источник title и description: UNKNOWN
- Источник canonical: UNKNOWN
- Источник robots: UNKNOWN
- Источник Open Graph: UNKNOWN
- Источник Twitter Cards: UNKNOWN
- Источник JSON-LD: UNKNOWN

### Политика страниц

- Уникальный title для каждой публичной страницы: UNKNOWN
- Уникальный description для каждой публичной страницы: UNKNOWN
- Canonical формируется для текущей страницы: UNKNOWN
- Staging закрыт от индексации: UNKNOWN
- Приватные и административные страницы закрыты: UNKNOWN
- Мультиязычность и hreflang: UNKNOWN

### Structured data

- Используемые Schema.org-типы: UNKNOWN
- Видимый контент соответствует JSON-LD: UNKNOWN
- Production-данные подтверждены: UNKNOWN
- Проверка через Rich Results Test: UNKNOWN
- Проверка через Schema Markup Validator: UNKNOWN

### HTTP-заголовки

- Content-Security-Policy: UNKNOWN
- Permissions-Policy: UNKNOWN
- Referrer-Policy: UNKNOWN
- X-Robots-Tag: UNKNOWN
- HSTS: UNKNOWN

### Проверка

- Проверка исходного HTML: UNKNOWN
- Проверка итогового DOM: UNKNOWN
- Проверка HTTP-заголовков: UNKNOWN
- Проверка социальных превью: UNKNOWN
- Проверка JSON-LD: UNKNOWN

Не записывай сюда демонстрационные URL, вымышленные данные или результаты проверки,
которая фактически не выполнялась. CSP и Permissions Policy относятся к HTTP-заголовкам,
а JSON-LD — к structured data, а не к обычным meta-тегам.

## Git и публикация

Заполняй постоянные сведения по фактам проекта. Текущее состояние рабочей папки,
ветки и незакоммиченных изменений проверяй отдельно перед каждой задачей.

- Git-репозиторий: UNKNOWN
- Основная ветка: UNKNOWN
- Удалённый репозиторий: UNKNOWN
- Правило ветвления: UNKNOWN
- Команда проверки: UNKNOWN
- Процесс merge: UNKNOWN
- Процесс deployment: UNKNOWN
- Где хранятся пользовательские данные: UNKNOWN
- Где хранятся секреты: UNKNOWN
- Backup-процесс: UNKNOWN
- Правила хранения больших файлов: UNKNOWN
- Политика `.gitignore`: UNKNOWN

Git-коммит, push, merge, GitHub и deployment являются разными операциями. Не считай
отправку коммита на GitHub публикацией сайта. Не считай Git резервной копией базы,
пользовательских загрузок или внешних данных без отдельного backup-процесса.

## API и интеграции

- API: UNKNOWN
- Внешние сервисы: UNKNOWN
- Авторизация: UNKNOWN
- Работа с файлами и хранилищем: UNKNOWN

## Команды

Установка зависимостей: UNKNOWN

Разработка: UNKNOWN

Сборка: UNKNOWN

Тестирование: UNKNOWN

Lint или typecheck: UNKNOWN

## Производительность

Заполняй только по фактам текущего проекта. Не переноси сюда значения и решения
из соседних проектов.

### Критический путь

- Способ формирования HTML: UNKNOWN
- SSR / SSG / CSR: UNKNOWN
- Критические CSS и JavaScript: UNKNOWN
- Главный контент первого экрана: UNKNOWN

### Ресурсы

- Изображения: UNKNOWN
- Шрифты: UNKNOWN
- Видео: UNKNOWN
- Сторонние скрипты: UNKNOWN
- Правила lazy loading: UNKNOWN

### Архитектура загрузки

- Route-based code splitting: UNKNOWN
- Динамические импорты: UNKNOWN
- Кеширование: UNKNOWN
- API-запросы: UNKNOWN
- Тяжёлые компоненты: UNKNOWN

### Проверка

- Production-команда: UNKNOWN
- Локальный preview: UNKNOWN
- Браузерные сценарии: UNKNOWN
- Lighthouse / trace: UNKNOWN
- Bundle-анализ: UNKNOWN
- Ограничения и известные проблемы: UNKNOWN

Заполняй этот раздел после проверки реальных файлов, команд, браузерного runtime или
утверждённого решения. Не объявляй производительность подтверждённой по одному
статическому анализу.

## Границы

- Доступ к production: UNKNOWN
- Процесс deployment: UNKNOWN
- Ответственный за инфраструктуру: UNKNOWN
- Запрещённые изменения: UNKNOWN

## Известные пробелы

- UNKNOWN

## Доказательства

- UNKNOWN

## Правила обновления

Обновляй этот файл только при подтверждённом изменении архитектуры. Не заполняй неизвестные разделы по памяти или типовым предположениям.

