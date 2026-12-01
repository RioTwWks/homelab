# Архитектура homelab

Домашний голосовой хаб: ассистент с локальной LLM, умный дом, медиа на HDMI и серверные сервисы на одной машине. Целевая платформа — mini PC **AMD Ryzen AI 9 HX 370**, **Radeon 890M**, **32 GB RAM**; подробнее о выборе ОС и железа — [platform.md](./platform.md).

## Три роли одной машины

Одно устройство закрывает три задачи, которые обычно разносят по разным коробкам:

| Роль | Примеры |
|------|---------|
| Умная станция | голосовой диалог, wake word, ответы на русском |
| Медиацентр | Kodi, Stremio, браузер на HDMI → ТВ |
| Homelab-сервер | Docker-сервисы, API, хранилища, CI |

Репозиторий `homelab` — **верхний уровень управления**: `k8s/` (чарты, values, манифесты K3s + Helm), `docker-compose.yml` (legacy-откат), конфиги, скрипты хоста, документация. Ubuntu занимается железом и desktop, K3s/Docker — сервисами.

## Слои на хосте

```text
┌──────────────────────────────────────────────┐
│           Ubuntu 26.04 LTS Desktop           │
│                                              │
│  ┌──────────────┐    ┌──────────────────┐   │
│  │ Steam/Proton │    │ Docker Compose   │   │
│  │ Kodi/Stremio │    │ system-api, HA, │   │
│  │ браузер/TV UI│    │ Redis, media-api │   │
│  └──────────────┘    │ Nextcloud, …     │   │
│                      └──────────────────┘   │
│  Ollama (Qwen3) · Whisper · TTS · executor  │
│                      ↓                       │
│              Radeon 890M (shared RAM)        │
└──────────────────────────────────────────────┘
                        │
                   HDMI → ТВ
```

Три логических контура поверх одной ОС:

```text
         ┌─────────────────┐
         │ Ubuntu Desktop  │
         └────────┬────────┘
                  │
    ┌─────────────┼─────────────┐
    ↓             ↓             ↓
 Gaming        Homelab          AI
 Steam/Proton  Docker Compose   Ollama
 Kodi/Stremio  system-api      Whisper
 браузер       HA, Redis, …     TTS
    │             │             │
    └─────────────┴─────────────┘
                  ↓
           TV / LAN / Internet
```

## Docker vs host

**Принцип:** в Docker — stateless HTTP/WebSocket-сервисы без прямого доступа к аудио, GPU и HDMI. На хосте — всё, что требует низкой задержки и железа.

| На хосте (вне Docker) | В Docker |
|----------------------|----------|
| Hermes (агент: wake/STT/TTS + OpenAI API `:8642`) | `system-api` — режимы/статусы, health-пробы |
| Ollama (`qwen3:4b`, `qwen3:8b`) | Redis, Qdrant, MQTT |
| Media executor (браузер, Kodi, MPRIS) | `media-api` |
| Kodi, Stremio, Chromium на HDMI | Home Assistant (профиль `ha`) |
| | Nextcloud, Immich, GitLab, SearxNG, qBittorrent (профили) |
| | `web-ui` |

Ollama **не** заворачивают в Docker на desktop/Linux: на iGPU с shared RAM выигрывает нативный доступ к CPU и памяти.

Связь между слоями — HTTP/WebSocket/MQTT:

- STT → Hermes (агент на хосте, OpenAI API `:8642`)
- Hermes → Ollama (`http://127.0.0.1:11434`)
- Hermes → Home Assistant, `media-api`, внешние API погоды/новостей (через skills/tools)
- `system-api` (`:18080`) → режимы homelab, health-пробы дашборда
- `media-api` → executor на хосте (`MEDIA_EXECUTOR_URL`)

## Kubernetes (K3s + Helm)

Контейнерная часть мигрирует с Docker Compose на **K3s + Helm** (план: [k8s-helm-plan.md](./k8s-helm-plan.md)). Цель — self-healing, декларативность и community-чарты; вся конфигурация в Git.

### В кластере (K3s + Helm)

| Сервис | Чарт | Namespace |
|---|---|---|
| Redis, Qdrant, MQTT | собственный `charts/homelab` | `homelab` |
| media-api (:8090) | собственный `charts/homelab` | `homelab` |
| system-api (:18080) | собственный `charts/homelab` | `homelab` |
| web-ui (:18079) | собственный `charts/homelab` | `homelab` |
| Home Assistant, Nextcloud, Immich, qBittorrent, SearxNG, GitLab | community | `home`/`storage`/`photos`/`media`/`search`/`gitlab` |
| Prometheus, Grafana, alertmanager | `kube-prometheus-stack` | `monitoring` |
| ingress, cert-manager, Sealed Secrets | официальные | `infra`/`kube-system` |

### На хосте (вне K8s)

Hermes (:8642), Ollama (:11434), STT/TTS/wake word, media executor (:8091),
mode executor (:8092), Kodi/Stremio/браузер, timer_worker, all-smi (:19095) —
нужны GPU (Radeon 890M), NPU (XDNA), аудиоустройства и прямой доступ к HDMI/сессии.

### Связность

- кластер → хост: `host.k3s.internal` (Ollama :11434, executors :8091/:8092, Hermes :8642, all-smi :19095);
- хост → кластер: NodePort/ingress (:18080, :8090).

Compose-манифесты остаются legacy-откатом до стабилизации кластера (фаза 5).

## Голосовой контур

```mermaid
flowchart LR
  Mic[Микрофон] --> Wake[Wake word]
  Wake --> STT[Whisper STT]
  STT --> API[Hermes]
  API --> LLM[Ollama Qwen3]
  API --> Tools[HA / media / weather / news]
  LLM --> API
  Tools --> API
  API --> TTS[TTS]
  TTS --> Speaker[Динамики / HDMI]
  API --> UI[web-ui / TV]
```

1. **Wake word / STT / TTS** — встроено в Hermes ([hermes-voice-npu.md](./hermes-voice-npu.md), [wake-word.md](./wake-word.md)).
2. **Hermes** — агент-оркестратор: intent routing, вызов tools (погода/новости/медиа/HA/таймеры), диалог через Ollama (`qwen3:4b`/`qwen3:8b`).
3. **Актуальные данные** — погода, новости, web-search подставляются как fact context перед генерацией; см. [web-search.md](./web-search.md), переменные в `.env`.
6. **Медиа** — голос → `media-api` → executor открывает URL в браузере или управляет Kodi/Stremio; см. [media-control.md](./media-control.md), [torrents.md](./torrents.md).

## Порядок загрузки

Сервисы Docker стартуют через systemd **независимо** от входа в графическую сессию:

```text
BIOS → Ubuntu → systemd → docker.service → docker compose up
                                              ↓
                                    system-api, Redis, …
```

Пользователь может позже открыть Steam, Kodi или браузер — homelab уже работает.

Рекомендуется включить автозапуск compose (unit или `@reboot` в cron) и host-сервисов (`timer-worker`, `homelab-mode-executor` и т.д.) — см. `scripts/systemd/`.

## Режимы использования ресурсов

На **32 GB shared RAM** LLM, Docker, desktop и игры делят одну память. iGPU Radeon 890M тоже использует системную RAM — VM и GPU passthrough для LLM не применяются.

Управление без отдельных физических разделов:

| Режим | LLM | Docker | Desktop / GPU |
|-------|-----|--------|----------------|
| **AI** | активен, `qwen3:8b` по необходимости | базовые сервисы | минимум |
| **Gaming** | выгрузить модель (`ollama stop`) или только `4b` | лимиты памяти контейнеров | Steam/Proton, приоритет GPU |
| **Media** | `4b` или пауза inference | базовые контейнеры | Kodi/Stremio/браузер на HDMI |

Практические приёмы:

- `docker update --memory` для тяжёлых профилей (`gitlab`, `photos`) перед игрой.
- `OLLAMA_MODEL_FAST` / `OLLAMA_MODEL_CHAT` в `.env` — роутинг 4B vs 8B.
- `ollama stop` / выгрузить модель при нехватке RAM в Gaming/Media режиме.
- Не резервировать половину RAM под LLM статически — держать модели загруженными только когда нужны.

## Почему не Proxmox и не VM для LLM

Для сценария «игровой ПК + медиастанция + AI + сервер» на одном mini PC с iGPU:

- **Proxmox / гипервизор** добавляет overhead и усложняет passthrough iGPU (нестабильно на AMD iGPU).
- **Отдельная VM под LLM** ухудшает доступ к shared memory и bandwidth — критично для inference.
- **Bare-metal Ubuntu Desktop** даёт прямой доступ: `amdgpu`/Mesa, Vulkan, Wayland/X11, Steam, HDMI.

Proxmox уместен для чистого homelab без игр и без LLM на том же железе; для этой конфигурации — избыточен.

## Медиа: Kodi и Stremio

В проекте медиа строится на **хосте**, не в Docker:

- **Kodi** — локальная библиотека, IPTV, источник из папки загрузок qBittorrent.
- **Stremio** — стриминги и торрент-контент через addons; голосом через `media-api` и executor.
- **Браузер (Chromium)** — YouTube, VK, Netflix и другие сервисы с DRM.

Подробности: [media-control.md](./media-control.md), [torrents.md](./torrents.md).

## Профили Docker Compose

Базовый стек (`docker compose up -d`): Redis, Qdrant, MQTT, `system-api`, `media-api`, `web-ui`.

Опциональные профили (включаются по необходимости):

| Профиль | Сервисы | Документация |
|---------|---------|--------------|
| `ha` | Home Assistant | [home-assistant.md](./home-assistant.md) |
| `storage` | Nextcloud | [file-storage.md](./file-storage.md) |
| `photos` | Immich | [photos-storage.md](./photos-storage.md) |
| `gitlab` | GitLab + Runner | [gitlab-migration.md](./gitlab-migration.md) |
| `torrents` | qBittorrent | [torrents.md](./torrents.md) |
| `search` | SearxNG | [web-search.md](./web-search.md) |

## Надёжность и хранение

- Данные на RAID / внешних дисках — [storage-raid.md](./storage-raid.md), `docker-compose.raid.example.yml`.
- Резервное копирование — [backup.md](./backup.md), `scripts/backup.sh`, `scripts/systemd/homelab-backup.timer`.

## Связанные документы

- [platform.md](./platform.md) — выбор Ubuntu 26.04 Desktop, железо, установка.
- [k8s-helm-plan.md](./k8s-helm-plan.md) — миграция на K3s + Helm, поэтапный план.
- [voice-mvp.md](./voice-mvp.md) — голосовой MVP на хосте.
- [../README.md](../README.md) — быстрый старт и curl-примеры.
- [../context.md](../context.md) — исходный контекст проекта и обсуждение с ChatGPT.
