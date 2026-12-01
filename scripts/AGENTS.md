# Host scripts (`scripts/`)

Скрипты работают **вне Docker** на Linux-хосте с доступом к микрофону, ALSA, браузеру.

## Голос

Голос целиком в Hermes (wake/STT/TTS) — host-скриптов голосового контура больше нет.
`silero_tts.py` остаётся как fallback TTS для таймеров.

Документация: `docs/hermes-voice-npu.md`, `docs/wake-word.md`, `docs/hermes-speaker-personalization.md`

## Media executor

| Файл | Роль |
|------|------|
| `media_executor_example.py` | HTTP :8091, open_url в браузер |
| `media_executor_kiosk.py` | Chromium kiosk + Kodi JSON-RPC |

Нужен `MEDIA_EXECUTOR_URL=http://host.docker.internal:8091` в `.env`.

## Таймеры

- `timer_worker.py` — polling Redis, TTS при срабатывании
- `systemd/timer-worker.service` — unit для systemd

API создаёт таймеры в Redis; без worker на хосте уведомления не прозвучат.

## Backup

- `backup.sh` + `systemd/homelab-backup.{service,timer}`
- Документация: `docs/backup.md`

## Правила

- Не хардкодить пути и секреты — использовать env-файлы
- systemd units в `scripts/systemd/` — копировать на хост вручную
- Bash-скрипты: `set -euo pipefail` где уместно
