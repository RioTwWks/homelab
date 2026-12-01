# system_api

FastAPI-сервис системного слоя homelab: переключение режимов (AI / Gaming / Media)
и health-пробы для дашборда. Чат/голос — в Hermes.

## Стек и конвенции

- Python 3.12, FastAPI, Pydantic v2, uvicorn, httpx, redis.
- Type hints обязательны; логирование `logging.getLogger(__name__)`, не `print()`.

## Структура

```
app/
  main.py           # routes
  homelab_mode.py   # переключение режимов (state + форвард на executor)
  redis_cache.py    # JSON cache
tests/
```

## Запуск локально

```bash
cd system_api
pip install -r requirements.txt
uvicorn app.main:app --reload --port 8080
curl http://localhost:8080/healthz
```

В Docker: порт **18080** (маппинг на 8080).

## API

| Method | Path | Описание |
|--------|------|----------|
| GET | `/healthz` | Health check |
| GET | `/v1/system/status` | Пробы redis / media-api / HA / ollama |
| POST | `/v1/system/services` | Пробы произвольных URL из docker-сети |
| GET | `/v1/system/homelab-mode` | Текущий режим (`runtime/homelab-mode/state.json`) |
| POST | `/v1/system/homelab-mode` | Переключить режим (форвард на executor `:8092`) |

## Зависимости от внешних сервисов

| Сервис | Env | Где |
|--------|-----|-----|
| Redis | `REDIS_URL` | docker |
| media-api | `MEDIA_API_BASE_URL` | docker |
| Home Assistant | `HOME_ASSISTANT_URL`, `HOME_ASSISTANT_TOKEN` | optional |
| Ollama | `OLLAMA_BASE_URL` | host |
| Mode executor | `HOMELAB_MODE_EXECUTOR_URL` | host `:8092` |

## Тесты

```bash
pip install -r requirements.txt -r requirements-dev.txt
python -m pytest tests/ -v
```

- `TestClient` для sync endpoints; `@patch` для Redis (`redis_cache`) и httpx.
- Не требовать живой Redis/Ollama в unit-тестах.

Документация: `docs/homelab-modes.md`, `docs/architecture.md`.
