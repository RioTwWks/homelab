# Hermes Agent (host)

Оркестратор голосового ассистента: skills + CLI + инструменты + hooks. Работает **на хосте**, не в Docker
(`hermes gateway` + OpenAI-совместимый API-сервер `:8642`).

## Структура

| Путь | Назначение |
|------|------------|
| `homelab_tools/` | Логика инструментов: `cache`, `home_assistant`, `media_control`, `news`, `timers`, `versions`, `weather`, `web_search` |
| `tools/` | CLI-обёртки над инструментами (`_cli.py`, `_runtime.py` + модуль на каждый tool) |
| `hooks/` | Jev-хуки: `jev_pre_tool_call`, `jev_post_response`, `guard_offline`; конфиг `guard_config.homelab.json` |
| `skills/` | Hermes-скиллы (`homelab-*`) |
| `personalities/` | Персональности: `adult`, `child`, `student` |
| `config/config.yaml.example` | Шаблон конфига (context ≥ 64K) |
| `tests/` | pytest |

## Конвенции

- Python 3.12; type hints обязательны; логирование `logging.getLogger(__name__)`, не `print()`.
- Новый tool: модуль в `homelab_tools/` + CLI-обёртка в `tools/` + тест в `tests/`.
- Пользовательские фразы и intent detection — на русском.

## Тесты

```bash
cd hermes
pip install -r requirements.txt -r requirements-dev.txt
python -m pytest tests/ -v
```

## Документация

`docs/hermes-phase1-runbook.md` (установка, config ≥64K, skills), `docs/jev-hooks.md` (PreToolUse gate),
`docs/hermes-speaker-personalization.md` (personalities). Mapping: `MIGRATION.md`.
