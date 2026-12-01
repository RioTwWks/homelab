# `.agents/` — конфигурация для AI-агентов

Эта папка помогает Cloud Agents быстрее понимать репозиторий.

## Содержимое

| Путь | Назначение |
|------|------------|
| `environment.json` | Bootstrap Cloud Agent (install, Dockerfile) |
| `environment/Dockerfile` | Базовый образ для Cloud Agent |
| `plans/` | Архитектурные планы (контекст, не источник правды) |

## Правила для OpenCode

Project rules мигрировали из `.agents/rules/*.mdc` (Cursor) в нативные механики OpenCode V2:

- **Вложенные `AGENTS.md`** — `system_api/`, `media_api/`, `homelab_app/`, `hermes/`, `ansible/`, `k8s/`, `scripts/`.
- **Скиллы** — `.opencode/skills/` (например, `docker-compose/SKILL.md`), подгружаются по задаче.
- **Проектный конфиг** — `opencode.jsonc` в корне (права shell, watcher).

## Связанные файлы вне `.agents/`

- `AGENTS.md` — главная инструкция для агентов (карта репо, команды, pitfalls)
- `opencode.jsonc` — проектные права/валидация OpenCode
- `docs/opencode.md` — установка и конфигурация OpenCode + Ollama
